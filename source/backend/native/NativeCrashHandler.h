#pragma once

#include <cstdio>
#include <cstring>

#if defined(_WIN32)
#include <windows.h>
#include <dbghelp.h>

static wchar_t plus_crash_directory[32768] = L".";
static wchar_t plus_crash_path[32768];
static wchar_t plus_dump_path[32768];
static wchar_t plus_crash_message[32768];
static bool plus_crash_silent = false;
static LONG plus_crash_handling = 0;
typedef BOOL (WINAPI *PlusWriteDump)(HANDLE, DWORD, HANDLE, MINIDUMP_TYPE, PMINIDUMP_EXCEPTION_INFORMATION, PMINIDUMP_USER_STREAM_INFORMATION, PMINIDUMP_CALLBACK_INFORMATION);
static PlusWriteDump plus_write_dump = nullptr;

static LONG WINAPI plus_native_exception(EXCEPTION_POINTERS* info)
{
	if (InterlockedExchange(&plus_crash_handling, 1) != 0) return EXCEPTION_CONTINUE_SEARCH;
	SYSTEMTIME now;
	GetLocalTime(&now);
	wchar_t* path = plus_crash_path;
	_snwprintf_s(path, _countof(plus_crash_path), _TRUNCATE, L"%s\\native-crash-%04u%02u%02u-%02u%02u%02u-%lu.txt",
		plus_crash_directory, now.wYear, now.wMonth, now.wDay, now.wHour, now.wMinute, now.wSecond, GetCurrentProcessId());
	HANDLE file = CreateFileW(path, GENERIC_WRITE, FILE_SHARE_READ, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
	if (file != INVALID_HANDLE_VALUE)
	{
		char buffer[512];
		unsigned long code = info && info->ExceptionRecord ? info->ExceptionRecord->ExceptionCode : 0;
		void* address = info && info->ExceptionRecord ? info->ExceptionRecord->ExceptionAddress : nullptr;
		int size = _snprintf_s(buffer, sizeof(buffer), _TRUNCATE,
			"Plus Engine native crash\r\nException: 0x%08lX\r\nAddress: %p\r\nThread: %lu\r\n", code, address, GetCurrentThreadId());
		DWORD written = 0;
		if (size > 0) WriteFile(file, buffer, static_cast<DWORD>(size), &written, nullptr);
		CloseHandle(file);
	}
	if (plus_write_dump && info)
	{
		wchar_t* dumpPath = plus_dump_path;
		wcsncpy_s(dumpPath, _countof(plus_dump_path), path, _TRUNCATE);
		wchar_t* ext = wcsrchr(dumpPath, L'.');
		if (ext) wcscpy_s(ext, _countof(plus_dump_path) - (ext - dumpPath), L".dmp");
		HANDLE dump = CreateFileW(dumpPath, GENERIC_WRITE, FILE_SHARE_READ, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
		if (dump != INVALID_HANDLE_VALUE)
		{
			MINIDUMP_EXCEPTION_INFORMATION details = {GetCurrentThreadId(), info, FALSE};
			plus_write_dump(GetCurrentProcess(), GetCurrentProcessId(), dump, MiniDumpNormal, &details, nullptr, nullptr);
			CloseHandle(dump);
		}
	}
	if (!plus_crash_silent)
	{
		wchar_t* message = plus_crash_message;
		unsigned long code = info && info->ExceptionRecord ? info->ExceptionRecord->ExceptionCode : 0;
		void* address = info && info->ExceptionRecord ? info->ExceptionRecord->ExceptionAddress : nullptr;
		_snwprintf_s(message, _countof(plus_crash_message), _TRUNCATE,
			L"Native exception 0x%08lX at %p.\n\nCrash log:\n%s", code, address, path);
		MessageBoxW(nullptr, message, L"Plus Engine - native crash", MB_OK | MB_ICONERROR | MB_TASKMODAL);
	}
	return EXCEPTION_EXECUTE_HANDLER;
}

static void plus_install_native_crash(const char* directory)
{
	MultiByteToWideChar(CP_UTF8, 0, directory, -1, plus_crash_directory, _countof(plus_crash_directory));
	plus_crash_silent = GetEnvironmentVariableW(L"PLUS_NATIVE_CRASH_SILENT", nullptr, 0) != 0;
	ULONG guarantee = 64 * 1024;
	SetThreadStackGuarantee(&guarantee);
	HMODULE library = LoadLibraryW(L"dbghelp.dll");
	if (library) plus_write_dump = reinterpret_cast<PlusWriteDump>(GetProcAddress(library, "MiniDumpWriteDump"));
	SetUnhandledExceptionFilter(plus_native_exception);
}

#elif defined(__unix__) || defined(__APPLE__)
#include <signal.h>
#include <fcntl.h>
#include <unistd.h>
#include <sys/types.h>
#include <cstdint>

static char plus_crash_path_posix[4096];
static unsigned char plus_signal_stack[64 * 1024];
static void plus_native_signal(int signalNumber, siginfo_t* info, void*)
{
	const char message[] = "Plus Engine native crash; signal: ";
	char number[16];
	unsigned int n = signalNumber < 0 ? 0 : static_cast<unsigned int>(signalNumber);
	int count = 0;
	do { number[count++] = static_cast<char>('0' + n % 10); n /= 10; } while (n && count < 15);
	int crashFd = open(plus_crash_path_posix, O_CREAT | O_WRONLY | O_APPEND, 0600);
	if (crashFd >= 0)
	{
		write(crashFd, message, sizeof(message) - 1);
		while (count) write(crashFd, &number[--count], 1);
		const char addressText[] = "\nAddress: 0x";
		write(crashFd, addressText, sizeof(addressText) - 1);
		uintptr_t address = info ? reinterpret_cast<uintptr_t>(info->si_addr) : 0;
		char hex[sizeof(uintptr_t) * 2];
		const char digits[] = "0123456789ABCDEF";
		for (int i = static_cast<int>(sizeof(hex)) - 1; i >= 0; --i) { hex[i] = digits[address & 15]; address >>= 4; }
		write(crashFd, hex, sizeof(hex));
		write(crashFd, "\n", 1);
		close(crashFd);
	}
	kill(getpid(), signalNumber);
}

static void plus_install_native_crash(const char* directory)
{
	snprintf(plus_crash_path_posix, sizeof(plus_crash_path_posix), "%s/native-crash-%ld.txt", directory, static_cast<long>(getpid()));
	stack_t alternate = {};
	alternate.ss_sp = plus_signal_stack;
	alternate.ss_size = sizeof(plus_signal_stack);
	sigaltstack(&alternate, nullptr);
	struct sigaction action = {};
	action.sa_sigaction = plus_native_signal;
	sigemptyset(&action.sa_mask);
	action.sa_flags = SA_SIGINFO | SA_RESETHAND | SA_ONSTACK;
	const int signals[] = {SIGSEGV, SIGABRT, SIGILL, SIGFPE, SIGBUS};
	for (int signalNumber : signals) sigaction(signalNumber, &action, nullptr);
}
#else
static void plus_install_native_crash(const char*) {}
#endif
