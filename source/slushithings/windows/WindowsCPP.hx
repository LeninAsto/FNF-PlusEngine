package slushithings.windows;

/**
 * Windows API for Screenshot Capture
 * Based on Slushi Engine implementation
 */
@:buildXml('
<compilerflag value="/DelayLoad:ComCtl32.dll"/>

<target id="haxe">
    <lib name="dwmapi.lib" if="windows" />
    <lib name="shell32.lib" if="windows" />
    <lib name="gdi32.lib" if="windows" />
    <lib name="user32.lib" if="windows" />
    <lib name="psapi.lib" if="windows" />
</target>
')
#if windows
@:cppFileCode('
#ifndef SCREENSHOT_CPP_INCLUDED
#define SCREENSHOT_CPP_INCLUDED

#include <Windows.h>
#include <windowsx.h>
#include <cstdio>
#include <iostream>
#include <tchar.h>
#include <wingdi.h>
#include <winuser.h>
#include <dwmapi.h>
#include <wincodec.h>
#include <winternl.h>
#include <Shlobj.h>
#include <shobjidl.h>
#include <commctrl.h>
#include <string>
#include <vector>
#undef TRUE
#undef FALSE
#undef BOOLEAN
#undef ERROR
#undef NO_ERROR
#undef DELETE
#undef OPTIONS
#undef IN
#undef OUT
#undef ALTERNATE
#undef OPTIONAL
#undef DOUBLE_CLICK
#undef DIFFERENCE
#undef POINT
#undef RECT
#undef OVERFLOW
#undef UNDERFLOW
#undef DOMAIN
#undef TRANSPARENT
#undef CONST
#undef CopyFile
#undef COLOR_HIGHLIGHT
#undef __valid

#include <chrono>
#include <thread>
#include <sysinfoapi.h>
#include <psapi.h>

#define UNICODE

#pragma comment(lib, "Dwmapi")
#pragma comment(lib, "ntdll.lib")
#pragma comment(lib, "user32.lib")
#pragma comment(lib, "Shell32.lib")
#pragma comment(lib, "gdi32.lib")
#pragma comment(lib, "psapi.lib")
#pragma comment(lib, "ole32.lib")
#pragma comment(lib, "windowscodecs.lib")

// This is so that all window-related functions ALWAYS apply to the engine window.
static std::string globalWindowTitle = "Friday Night Funkin\': Plus Engine";

struct ModDesktopWindowState { HWND hwnd; DWORD pid; WINDOWPLACEMENT placement; };
static bool modDesktopSnapshotActive = false;
static bool modWallpaperChanged = false;
static const CLSID modDesktopWallpaperClass = {0xC2CF3110, 0x460E, 0x4FC1, {0xB9, 0xD0, 0x8A, 0x1C, 0x0C, 0x9C, 0xC4, 0xBD}};
struct ModMonitorWallpaper { std::wstring monitor; std::wstring wallpaper; };
static std::vector<ModMonitorWallpaper> modMonitorWallpapers;
static std::vector<ModDesktopWindowState> modHiddenWindows;
static std::vector<HWND> modHiddenShellWindows;

static BOOL CALLBACK HideModDesktopWindow(HWND hwnd, LPARAM) {
    if (!IsWindowVisible(hwnd) || GetWindow(hwnd, GW_OWNER) != NULL) return 1;
    DWORD pid = 0; GetWindowThreadProcessId(hwnd, &pid);
    if (!pid || pid == GetCurrentProcessId()) return 1;
    wchar_t name[128] = {0}; GetClassNameW(hwnd, name, 128);
    if (wcscmp(name, L"Shell_TrayWnd") == 0 || wcscmp(name, L"Shell_SecondaryTrayWnd") == 0
        || wcscmp(name, L"Progman") == 0 || wcscmp(name, L"WorkerW") == 0) return 1;
    if (GetWindowLongPtr(hwnd, GWL_EXSTYLE) & WS_EX_TOOLWINDOW) return 1;
    ModDesktopWindowState state; state.hwnd = hwnd; state.pid = pid;
    ZeroMemory(&state.placement, sizeof(state.placement)); state.placement.length = sizeof(state.placement);
    if (!GetWindowPlacement(hwnd, &state.placement)) return 1;
    modHiddenWindows.push_back(state);
    ShowWindow(hwnd, SW_HIDE);
    return 1;
}

static void HideModShellWindow(HWND hwnd) {
    if (hwnd && IsWindowVisible(hwnd)) { modHiddenShellWindows.push_back(hwnd); ShowWindow(hwnd, SW_HIDE); }
}

// Get the active window handle
static HWND GET_WINDOW() {
    return GetForegroundWindow();
}

static HWND cachedEngineWindow = NULL;

static bool IS_OWN_WINDOW(HWND hwnd) {
	DWORD pid = 0;
	if (!hwnd || !IsWindow(hwnd)) return false;
	GetWindowThreadProcessId(hwnd, &pid);
	return pid == GetCurrentProcessId();
}

static BOOL CALLBACK FIND_OWN_WINDOW(HWND hwnd, LPARAM result) {
	if (!IS_OWN_WINDOW(hwnd) || !IsWindowVisible(hwnd) || GetWindow(hwnd, GW_OWNER)) return 1;
	*reinterpret_cast<HWND*>(result) = hwnd;
	return 0;
}

// Keep effects on this process even when another application has focus.
static HWND GET_ENGINE_WINDOW() {
	if (IS_OWN_WINDOW(cachedEngineWindow)) return cachedEngineWindow;
	HWND window = FindWindowA(NULL, globalWindowTitle.c_str());
	if (!IS_OWN_WINDOW(window)) window = GetForegroundWindow();
	if (!IS_OWN_WINDOW(window)) {
		window = NULL;
		EnumWindows(FIND_OWN_WINDOW, reinterpret_cast<LPARAM>(&window));
	}
	cachedEngineWindow = window;
	return cachedEngineWindow;
}

struct EngineWindowSearch { HWND window; std::wstring title; };

static BOOL CALLBACK FIND_ENGINE_WINDOW_BY_TITLE(HWND hwnd, LPARAM result) {
	DWORD pid = 0;
	GetWindowThreadProcessId(hwnd, &pid);
	if (pid != GetCurrentProcessId()) return 1;
	wchar_t title[1024] = {0};
	GetWindowTextW(hwnd, title, 1024);
	EngineWindowSearch* search = reinterpret_cast<EngineWindowSearch*>(result);
	if (search->title != title) return 1;
	search->window = hwnd;
	return 0;
}

static BYTE CLAMP_ALPHA_BYTE(double alpha) {
	if (alpha < 0.0) alpha = 0.0;
	if (alpha > 1.0) alpha = 1.0;
	return (BYTE)(alpha * 255.0);
}

static void SET_LAYERED(HWND hwnd, bool enabled) {
	if (!hwnd) return;
	LONG_PTR exStyle = GetWindowLongPtr(hwnd, GWL_EXSTYLE);
	if (enabled)
		SetWindowLongPtr(hwnd, GWL_EXSTYLE, exStyle | WS_EX_LAYERED);
	else
		SetWindowLongPtr(hwnd, GWL_EXSTYLE, exStyle & ~WS_EX_LAYERED);
}

//////////////////////////////////////////////////////////////////////////////////////////////////////

static BOOL SaveToFile(HBITMAP hBitmap, LPCWSTR filename)
{
	// The previous implementation wrote a BMP header while callers named the
	// file .png. File Explorer accepts that disguise; Discord correctly does not.
	const HRESULT initResult = CoInitializeEx(NULL, COINIT_MULTITHREADED);
	const bool shouldUninitialize = SUCCEEDED(initResult);
	IWICImagingFactory* factory = NULL;
	IWICBitmap* bitmap = NULL;
	IWICStream* stream = NULL;
	IWICBitmapEncoder* encoder = NULL;
	IWICBitmapFrameEncode* frame = NULL;
	BOOL saved = 0;

	HRESULT hr = CoCreateInstance(CLSID_WICImagingFactory, NULL, CLSCTX_INPROC_SERVER,
		__uuidof(IWICImagingFactory), reinterpret_cast<void**>(&factory));
	if (SUCCEEDED(hr)) hr = factory->CreateBitmapFromHBITMAP(hBitmap, NULL, WICBitmapUsePremultipliedAlpha, &bitmap);
	if (SUCCEEDED(hr)) hr = factory->CreateStream(&stream);
	if (SUCCEEDED(hr)) hr = stream->InitializeFromFilename(filename, GENERIC_WRITE);
	if (SUCCEEDED(hr)) hr = factory->CreateEncoder(GUID_ContainerFormatPng, NULL, &encoder);
	if (SUCCEEDED(hr)) hr = encoder->Initialize(stream, WICBitmapEncoderNoCache);
	if (SUCCEEDED(hr)) hr = encoder->CreateNewFrame(&frame, NULL);
	if (SUCCEEDED(hr)) hr = frame->Initialize(NULL);
	if (SUCCEEDED(hr)) hr = frame->WriteSource(bitmap, NULL);
	if (SUCCEEDED(hr)) hr = frame->Commit();
	if (SUCCEEDED(hr)) hr = encoder->Commit();
	if (SUCCEEDED(hr)) saved = 1;

	if (frame) frame->Release();
	if (encoder) encoder->Release();
	if (stream) stream->Release();
	if (bitmap) bitmap->Release();
	if (factory) factory->Release();
	if (shouldUninitialize) CoUninitialize();
	return saved;
}

static int screenCapture(int x, int y, int w, int h, LPCSTR fname)
{
    HDC hdcSource = GetDC(NULL);
    if (!hdcSource) return 0;

    HDC hdcMemory = CreateCompatibleDC(hdcSource);
    if (!hdcMemory) {
        ReleaseDC(NULL, hdcSource);
        return 0;
    }

    int capX = GetDeviceCaps(hdcSource, HORZRES);
    int capY = GetDeviceCaps(hdcSource, VERTRES);

    HBITMAP hBitmap = CreateCompatibleBitmap(hdcSource, w, h);
    if (!hBitmap) {
        ReleaseDC(NULL, hdcSource);
        DeleteDC(hdcMemory);
        return 0;
    }

    HBITMAP hBitmapOld = (HBITMAP)SelectObject(hdcMemory, hBitmap);

    BitBlt(hdcMemory, 0, 0, w, h, hdcSource, x, y, SRCCOPY);
    hBitmap = (HBITMAP)SelectObject(hdcMemory, hBitmapOld);

    ReleaseDC(NULL, hdcSource);
    DeleteDC(hdcMemory);

    HPALETTE hpal = NULL;
	int wideLength = MultiByteToWideChar(CP_UTF8, 0, fname, -1, NULL, 0);
	if (wideLength <= 0) {
		DeleteObject(hBitmap);
		return 0;
	}
	std::wstring widePath(wideLength, 0);
	MultiByteToWideChar(CP_UTF8, 0, fname, -1, &widePath[0], wideLength);
	int saved = SaveToFile(hBitmap, widePath.c_str()) ? 1 : 0;
    DeleteObject(hBitmap);
    return saved;
}

#endif // SCREENSHOT_CPP_INCLUDED
')
#end
class WindowsCPP
{
	#if windows
	@:functionCode('
		EngineWindowSearch search = {NULL, std::wstring(windowTitle.wchar_str())};
		EnumWindows(FIND_ENGINE_WINDOW_BY_TITLE, reinterpret_cast<LPARAM>(&search));
		HWND window = search.window;
		if (!window) return;
		cachedEngineWindow = window;
		HICON icon = static_cast<HICON>(LoadImageW(GetModuleHandleW(NULL), MAKEINTRESOURCEW(1), IMAGE_ICON,
			GetSystemMetrics(SM_CXSMICON), GetSystemMetrics(SM_CYSMICON), LR_SHARED));
		if (icon) SendMessageW(window, WM_SETICON, ICON_SMALL, reinterpret_cast<LPARAM>(icon));
	')
	public static function setDefaultTitlebarIcon(windowTitle:String):Void {}

	@:functionCode('
		std::thread([delayMs, exitCode]() {
			Sleep(delayMs > 0 ? static_cast<DWORD>(delayMs) : 0);
			TerminateProcess(GetCurrentProcess(), static_cast<UINT>(exitCode));
		}).detach();
	')
	public static function ensureProcessExitAfter(delayMs:Int, exitCode:Int):Void {}

	/**
	 * Detects if running under Wine (Linux/Mac emulation)
	 * @return True if running under Wine, false otherwise
	 */
	@:functionCode('
		HMODULE ntdll = GetModuleHandleA("ntdll.dll");
		if (ntdll) {
			void* wine_get_version = GetProcAddress(ntdll, "wine_get_version");
			if (wine_get_version) {
				return true;
			}
		}
		return false;
	')
	public static function detectWine():Bool
	{
		return false;
	}

	/**
	 * Shows a native Windows MessageBox
	 * @param caption Title of the message box
	 * @param message Content of the message box
	 * @param icon Icon type (MSG_ERROR, MSG_WARNING, MSG_INFORMATION, MSG_QUESTION)
	 */
	@:functionCode('
		MessageBoxW(GET_ENGINE_WINDOW(), message.wchar_str(), caption.wchar_str(), icon | MB_SETFOREGROUND);
	')
	public static function showMessageBox(caption:String, message:String, icon:MessageBoxIcon = MSG_WARNING)
	{
	}

	/**
	 * Plays a beep sound through the default audio device
	 * @param freq Frequency in Hz
	 * @param duration Duration in milliseconds
	 */
	@:functionCode('
		Beep(freq, duration);
	')
	public static function beep(freq:Int, duration:Int)
	{
	}

	/**
	 * Redefines the main window title for finding the window
	 * @param windowTitle New window title to track
	 */
	@:functionCode('
		globalWindowTitle = windowTitle;
	')
	public static function reDefineEngineWindowTitle(windowTitle:String)
	{
	}

	/**
	 * Shows or hides the main window
	 * @param show True to show, false to hide
	 */
	@:functionCode('
		HWND hwnd = GET_ENGINE_WINDOW();
		if (!hwnd) return;
		if (show) {
			ShowWindow(hwnd, SW_SHOW);
		} else {
			ShowWindow(hwnd, SW_HIDE);
		}
    ')
	public static function setWindowVisible(show:Bool)
	{
	}

	/**
	 * Checks if the application is running with administrator privileges
	 * @return True if running as admin, false otherwise
	 */
	@:functionCode('
		BOOL isAdmin = 0;
		SID_IDENTIFIER_AUTHORITY ntAuthority = SECURITY_NT_AUTHORITY;
		PSID adminGroup = nullptr;

		if (AllocateAndInitializeSid(&ntAuthority, 2,
			SECURITY_BUILTIN_DOMAIN_RID, DOMAIN_ALIAS_RID_ADMINS,
			0, 0, 0, 0, 0, 0, &adminGroup)) {

			if (!CheckTokenMembership(nullptr, adminGroup, &isAdmin)) {
				isAdmin = 0;
			}

			FreeSid(adminGroup);
		}

		return isAdmin != 0;
	')
	public static function isRunningAsAdmin():Bool
	{
		return false;
	}

	/**
	 * Captures the full screen and saves it to a file
	 * @param path The path where to save the screenshot (must be absolute path)
	 */
	@:functionCode('
		int screenWidth = GetSystemMetrics(SM_CXSCREEN);
		int screenHeight = GetSystemMetrics(SM_CYSCREEN);
		if (screenWidth <= 0 || screenHeight <= 0) return;
		screenCapture(0, 0, screenWidth, screenHeight, path);
	')
	public static function captureFullScreen(path:String):Void
	{
	}

	/**
	 * Captures only the game window and saves it to a file
	 * @param path The path where to save the screenshot (must be absolute path)
	 */
	@:functionCode('
		HWND hwnd = GET_ENGINE_WINDOW();
		if (!hwnd) return false;
		{
			RECT rc;
			GetClientRect(hwnd, &rc);
			int width = rc.right - rc.left;
			int height = rc.bottom - rc.top;
			if (width <= 0 || height <= 0) return false;
			
			POINT pt = {0, 0};
			ClientToScreen(hwnd, &pt);
			
			return screenCapture(pt.x, pt.y, width, height, path) != 0;
		}
		return false;
	')
	public static function captureGameWindow(path:String):Bool
	{
		return false;
	}

	/**
	 * Sets the window as layered to enable transparency effects
	 * Must be called before using setWindowAlpha
	 */
	@:functionCode('
		SET_LAYERED(GET_ENGINE_WINDOW(), true);
	')
	public static function setWindowLayered():Void
	{
	}

	/**
	 * Sets the window opacity/transparency
	 * @param alpha Alpha value from 0.0 (fully transparent) to 1.0 (fully opaque)
	 */
	@:functionCode('
		HWND window = GET_ENGINE_WINDOW();
		if (window) {
			SET_LAYERED(window, true);
			SetLayeredWindowAttributes(window, 0, CLAMP_ALPHA_BYTE(alpha), LWA_ALPHA);
		}
	')
	public static function setWindowAlpha(alpha:Float):Void
	{
	}

	/**
	 * Gets the current window opacity/transparency
	 * @return Alpha value from 0.0 (fully transparent) to 1.0 (fully opaque)
	 */
	@:functionCode('
		HWND hwnd = GET_ENGINE_WINDOW();
		if (!hwnd) return 1.0;
		
		LONG_PTR exStyle = GetWindowLongPtr(hwnd, GWL_EXSTYLE);
		BYTE alpha = 255;
		
		if (exStyle & WS_EX_LAYERED) {
			DWORD flags;
			GetLayeredWindowAttributes(hwnd, NULL, &alpha, &flags);
		}

		float alphaFloat = static_cast<float>(alpha) / 255.0f;

		return alphaFloat;
	')
	public static function getWindowAlpha():Float
	{
		return 1.0;
	}

	/**
	 * Sets the window border color (Windows 11 only)
	 * @param r Red component (0-255)
	 * @param g Green component (0-255)
	 * @param b Blue component (0-255)
	 */
	@:functionCode('
		HWND window = GET_ENGINE_WINDOW();
		if (window) {
			auto color = RGB(r, g, b);
			
			if (S_OK != DwmSetWindowAttribute(window, 35, &color, sizeof(COLORREF))) {
				DwmSetWindowAttribute(window, 35, &color, sizeof(COLORREF));
			}

			if (S_OK != DwmSetWindowAttribute(window, 34, &color, sizeof(COLORREF))) {
				DwmSetWindowAttribute(window, 34, &color, sizeof(COLORREF));
			}

			UpdateWindow(window);
		}
	')
	public static function setWindowBorderColor(r:Int, g:Int, b:Int):Void
	{
	}

	/**
	 * Sets Slushi\'s signature color to the window border (Windows 11 only)
	 */
	@:functionCode('
        HWND window = GET_ENGINE_WINDOW();
		if (!window) return;
		auto color = RGB(214, 243, 222);
		
        if (S_OK != DwmSetWindowAttribute(window, 35, &color, sizeof(COLORREF))) {
            DwmSetWindowAttribute(window, 35, &color, sizeof(COLORREF));
        }

		if (S_OK != DwmSetWindowAttribute(window, 34, &color, sizeof(COLORREF))) {
            DwmSetWindowAttribute(window, 34, &color, sizeof(COLORREF));
        }

        UpdateWindow(window);
    ')
	public static function setSlushiWindowColor()
	{
	}

	// === Desktop and System Control Functions ===

	/** Snapshot must succeed before any managed desktop effects are applied. */
	@:functionCode('
		if (modDesktopSnapshotActive) return false;
		wchar_t wallpaperPath[32768] = {0};
		if (!SystemParametersInfoW(SPI_GETDESKWALLPAPER, 32768, wallpaperPath, 0)) return false;
		modHiddenWindows.clear(); modHiddenShellWindows.clear(); modMonitorWallpapers.clear(); modWallpaperChanged = false;
		modDesktopSnapshotActive = true;
		return true;
	')
	public static function beginModDesktopSnapshot():Bool return false;

	@:functionCode('
		if (!modDesktopSnapshotActive) return false;
		EnumWindows(HideModDesktopWindow, 0);
		return true;
	')
	public static function hideModDesktopWindows():Bool return false;

	@:functionCode('
		if (!modDesktopSnapshotActive) return false;
		if (taskbar) {
			HideModShellWindow(FindWindowW(L"Shell_TrayWnd", NULL));
			HWND next = NULL;
			while ((next = FindWindowExW(NULL, next, L"Shell_SecondaryTrayWnd", NULL)) != NULL) HideModShellWindow(next);
		}
		if (icons) {
			HWND progman = FindWindowW(L"Progman", NULL);
			HWND view = progman ? FindWindowExW(progman, NULL, L"SHELLDLL_DefView", NULL) : NULL;
			HWND worker = NULL;
			while (!view && (worker = FindWindowExW(NULL, worker, L"WorkerW", NULL)) != NULL)
				view = FindWindowExW(worker, NULL, L"SHELLDLL_DefView", NULL);
			HWND list = view ? FindWindowExW(view, NULL, L"SysListView32", L"FolderView") : NULL;
			if (!list && view) list = FindWindowExW(view, NULL, L"SysListView32", NULL);
			if (!list) return false;
			HideModShellWindow(list);
		}
		return true;
	')
	public static function hideModDesktopShell(taskbar:Bool, icons:Bool):Bool return false;

	@:functionCode('
		if (!modDesktopSnapshotActive) return false;
		if (!modMonitorWallpapers.empty()) return true;
		HRESULT initialized = CoInitializeEx(NULL, COINIT_APARTMENTTHREADED);
		IDesktopWallpaper* desktop = NULL;
		HRESULT created = CoCreateInstance(modDesktopWallpaperClass, NULL, CLSCTX_ALL, __uuidof(IDesktopWallpaper), reinterpret_cast<void**>(&desktop));
		UINT monitors = 0; DESKTOP_SLIDESHOW_STATE status = (DESKTOP_SLIDESHOW_STATE)0;
		bool safe = SUCCEEDED(created) && desktop && SUCCEEDED(desktop->GetMonitorDevicePathCount(&monitors)) && monitors > 0
			&& SUCCEEDED(desktop->GetStatus(&status)) && !(status & DSS_SLIDESHOW);
		if (safe) {
			std::vector<ModMonitorWallpaper> snapshot;
			for (UINT i = 0; i < monitors && safe; ++i) {
				LPWSTR id = NULL; LPWSTR wallpaper = NULL;
				HRESULT idResult = desktop->GetMonitorDevicePathAt(i, &id);
				HRESULT wallpaperResult = SUCCEEDED(idResult) && id ? desktop->GetWallpaper(id, &wallpaper) : E_FAIL;
				if (FAILED(idResult) || !id || FAILED(wallpaperResult) || !wallpaper || !*wallpaper) safe = false;
				else snapshot.push_back({id, wallpaper});
				if (wallpaper) CoTaskMemFree(wallpaper);
				if (id) CoTaskMemFree(id);
			}
			if (safe) modMonitorWallpapers.swap(snapshot);
		}
		if (!safe) fprintf(stderr, "[Wallpaper] Snapshot failed: COM init=0x%08lX create=0x%08lX monitors=%u slideshowStatus=%u\\n", (unsigned long)initialized, (unsigned long)created, monitors, (unsigned)status);
		if (desktop) desktop->Release();
		if (SUCCEEDED(initialized)) CoUninitialize();
		return safe;
	')
	public static function prepareModDesktopWallpaper():Bool return false;

	@:functionCode('
		if (!modDesktopSnapshotActive || modMonitorWallpapers.empty()) return false;
		HRESULT initialized = CoInitializeEx(NULL, COINIT_APARTMENTTHREADED);
		IDesktopWallpaper* desktop = NULL;
		HRESULT created = CoCreateInstance(modDesktopWallpaperClass, NULL, CLSCTX_ALL, __uuidof(IDesktopWallpaper), reinterpret_cast<void**>(&desktop));
		UINT monitors = 0; DESKTOP_SLIDESHOW_STATE status = (DESKTOP_SLIDESHOW_STATE)0;
		bool safe = SUCCEEDED(created) && desktop && SUCCEEDED(desktop->GetMonitorDevicePathCount(&monitors)) && monitors > 0
			&& SUCCEEDED(desktop->GetStatus(&status)) && !(status & DSS_SLIDESHOW);
		if (safe && monitors != modMonitorWallpapers.size()) safe = false;
		for (UINT i = 0; safe && i < monitors; ++i) {
			LPWSTR id = NULL;
			if (FAILED(desktop->GetMonitorDevicePathAt(i, &id)) || !id) safe = false;
			else {
				bool found = false;
				for (const auto& monitor : modMonitorWallpapers) if (monitor.monitor == id) { found = true; break; }
				if (!found) safe = false;
			}
			if (id) CoTaskMemFree(id);
		}
		const char* utf8 = path;
		int count = utf8 && *utf8 ? MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8, -1, NULL, 0) : 0;
		std::vector<wchar_t> wide(count > 0 ? count : 0);
		if (!safe || count <= 0 || !MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8, -1, wide.data(), count)) safe = false;
		if (safe) {
			modWallpaperChanged = true;
			if (FAILED(desktop->SetWallpaper(NULL, wide.data()))) safe = false;
		}
		if (!safe && desktop && modWallpaperChanged) {
			bool restored = true;
			for (const auto& monitor : modMonitorWallpapers)
				if (FAILED(desktop->SetWallpaper(monitor.monitor.c_str(), monitor.wallpaper.c_str()))) restored = false;
			if (restored) modWallpaperChanged = false;
		}
		if (desktop) desktop->Release();
		if (SUCCEEDED(initialized)) CoUninitialize();
		return safe;
	')
	public static function setModDesktopWallpaper(path:String):Bool return false;

	@:functionCode('
		if (!modDesktopSnapshotActive) return true;
		bool ok = true;
		if (modWallpaperChanged) {
			HRESULT initialized = CoInitializeEx(NULL, COINIT_APARTMENTTHREADED);
			IDesktopWallpaper* desktop = NULL;
			if (FAILED(CoCreateInstance(modDesktopWallpaperClass, NULL, CLSCTX_ALL, __uuidof(IDesktopWallpaper), reinterpret_cast<void**>(&desktop))) || !desktop) ok = false;
			else {
				for (const auto& monitor : modMonitorWallpapers)
					if (FAILED(desktop->SetWallpaper(monitor.monitor.c_str(), monitor.wallpaper.c_str()))) ok = false;
			desktop->Release();
			}
			if (SUCCEEDED(initialized)) CoUninitialize();
		}
		for (HWND hwnd : modHiddenShellWindows) if (IsWindow(hwnd)) ShowWindow(hwnd, SW_SHOWNA);
		for (const auto& state : modHiddenWindows) {
			DWORD pid = 0;
			if (IsWindow(state.hwnd)) {
				GetWindowThreadProcessId(state.hwnd, &pid);
				if (pid == state.pid) { WINDOWPLACEMENT placement = state.placement; if (!SetWindowPlacement(state.hwnd, &placement)) ok = false; }
			}
		}
		if (ok) { modDesktopSnapshotActive = false; modWallpaperChanged = false; modHiddenWindows.clear(); modHiddenShellWindows.clear(); modMonitorWallpapers.clear(); }
		return ok;
	')
	public static function restoreModDesktopSnapshot():Bool return false;

	/**
	 * Hides or shows the Windows taskbar
	 * @param hide True to hide, false to show
	 */
	@:functionCode('
		bool value = hide;
		HWND hwnd = FindWindowA("Shell_traywnd", nullptr);
		HWND hwnd2 = FindWindowA("Shell_SecondaryTrayWnd", nullptr);
	
		if (value == true) {
			if (hwnd) ShowWindow(hwnd, SW_HIDE);
			if (hwnd2) ShowWindow(hwnd2, SW_HIDE);
		} else {
			if (hwnd) ShowWindow(hwnd, SW_SHOW);
			if (hwnd2) ShowWindow(hwnd2, SW_SHOW);
		}
    ')
	public static function hideTaskbar(hide:Bool)
	{
	}

	/**
	 * Sets the Windows desktop wallpaper
	 * @param path Absolute path to the wallpaper image
	 */
	@:functionCode('
		const char* utf8 = path;
		int count = utf8 && *utf8 ? MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8, -1, NULL, 0) : 0;
		if (count <= 0) return false;
		std::vector<wchar_t> wide(count);
		if (!MultiByteToWideChar(CP_UTF8, MB_ERR_INVALID_CHARS, utf8, -1, wide.data(), count)) return false;
		return SystemParametersInfoW(SPI_SETDESKWALLPAPER, 0, wide.data(), SPIF_UPDATEINIFILE | SPIF_SENDCHANGE) != 0;
    ')
	public static function setWallpaper(path:String):Bool return false;

	/**
	 * Hides or shows desktop icons
	 * @param hide True to hide, false to show
	 */
	@:functionCode('
		bool value = hide;
		HWND hProgman = FindWindowW (L"Progman", L"Program Manager");
		HWND hChild = GetWindow (hProgman, GW_CHILD);
		if (!hChild) return;
		
		if (value == true) {
			ShowWindow (hChild, SW_HIDE);
		} else {
			ShowWindow (hChild, SW_SHOW);
		}
    ')
	public static function hideDesktopIcons(hide:Bool)
	{
	}

	/**
	 * Moves desktop icons horizontally
	 * @param x X position
	 */
	@:functionCode('
		HWND hd;
		hd = FindWindowA("Progman", NULL);
		hd = FindWindowEx(hd, 0, "SHELLDLL_DefView", NULL);
		hd = FindWindowEx(hd, 0, "SysListView32", NULL);
		if (hd) SetWindowPos(hd, NULL, x, 0, 0, 0, SWP_NOSIZE | SWP_NOZORDER);
    ')
	public static function moveDesktopWindowsInX(x:Int)
	{
	}

	/**
	 * Moves desktop icons vertically
	 * @param y Y position
	 */
	@:functionCode('
		HWND hd;
		hd = FindWindowA("Progman", NULL);
		hd = FindWindowEx(hd, 0, "SHELLDLL_DefView", NULL);
		hd = FindWindowEx(hd, 0, "SysListView32", NULL);
		if (hd) SetWindowPos(hd, NULL, 0, y, 0, 0, SWP_NOSIZE | SWP_NOZORDER);
    ')
	public static function moveDesktopWindowsInY(y:Int)
	{
	}

	/**
	 * Moves desktop icons to a specific position
	 * @param x X position
	 * @param y Y position
	 */
	@:functionCode('
		HWND hd;
		hd = FindWindowA("Progman", NULL);
		hd = FindWindowEx(hd, 0, "SHELLDLL_DefView", NULL);
		hd = FindWindowEx(hd, 0, "SysListView32", NULL);
		if (hd) SetWindowPos(hd, NULL, x, y, 0, 0, SWP_NOSIZE | SWP_NOZORDER);
    ')
	public static function moveDesktopWindowsInXY(x:Int, y:Int)
	{
	}

	/**
	 * Gets the X position of desktop icons
	 * @return X position
	 */
	@:functionCode('
		HWND hd;
		hd = FindWindowA("Progman", NULL);
		hd = FindWindowEx(hd, 0, "SHELLDLL_DefView", NULL);
		hd = FindWindowEx(hd, 0, "SysListView32", NULL);
		if (!hd) return 0;
		RECT rect;
		GetWindowRect(hd, &rect);
		int x = rect.left;
		return x;
	')
	public static function getDesktopWindowsXPos():Int
	{
		return 0;
	}

	/**
	 * Gets the Y position of desktop icons
	 * @return Y position
	 */
	@:functionCode('
		HWND hd;
		hd = FindWindowA("Progman", NULL);
		hd = FindWindowEx(hd, 0, "SHELLDLL_DefView", NULL);
		hd = FindWindowEx(hd, 0, "SysListView32", NULL);
		if (!hd) return 0;
		RECT rect;
		GetWindowRect(hd, &rect);
		int y = rect.top;
		return y;
	')
	public static function getDesktopWindowsYPos():Int
	{
		return 0;
	}

	/**
	 * Sets the transparency of desktop icons
	 * @param alpha Alpha value from 0.0 (fully transparent) to 1.0 (fully opaque)
	 */
	@:functionCode('
		HWND hProgman = FindWindowW(L"Progman", L"Program Manager");
		HWND hChild = GetWindow(hProgman, GW_CHILD);
		if (!hChild) return;

		SET_LAYERED(hChild, true);
		SetLayeredWindowAttributes(hChild, 0, CLAMP_ALPHA_BYTE(alpha), LWA_ALPHA);
    ')
	public static function setDesktopWindowsAlpha(alpha:Float)
	{
	}

	/**
	 * Sets the transparency of the taskbar
	 * @param alpha Alpha value from 0.0 (fully transparent) to 1.0 (fully opaque)
	 */
	@:functionCode('
		HWND hwnd = FindWindowA("Shell_traywnd", nullptr);
		HWND hwnd2 = FindWindowA("Shell_SecondaryTrayWnd", nullptr);

		if (hwnd) {
			SET_LAYERED(hwnd, true);
			SetLayeredWindowAttributes(hwnd, 0, CLAMP_ALPHA_BYTE(alpha), LWA_ALPHA);
		}
		if (hwnd2) {
			SET_LAYERED(hwnd2, true);
			SetLayeredWindowAttributes(hwnd2, 0, CLAMP_ALPHA_BYTE(alpha), LWA_ALPHA);
		}
    ')
	public static function setTaskBarAlpha(alpha:Float)
	{
	}

	/**
	 * Sets window layered mode for desktop or taskbar
	 * @param numberMode 0 for desktop, 1 for taskbar
	 */
	@:functionCode('
		HWND window = NULL;
		HWND window2 = NULL;

		switch (numberMode) {
			case 0:
				window = FindWindowW(L"Progman", L"Program Manager");
				if (window) window = GetWindow(window, GW_CHILD);
				break;
			case 1:
				window = FindWindowA("Shell_traywnd", nullptr);
				window2 = FindWindowA("Shell_SecondaryTrayWnd", nullptr);
				break;
		}

		if (numberMode != 1) {
			SET_LAYERED(window, true);
		}
		else {
			SET_LAYERED(window, true);
			SET_LAYERED(window2, true);
		}
	')
	public static function setWindowLayeredMode(numberMode:Int)
	{
	}

	/**
	 * Gets the actual screen width using GetSystemMetrics (DPI-aware and accurate)
	 * @return Screen width in pixels
	 */
	@:functionCode('
		return GetSystemMetrics(SM_CXSCREEN);
	')
	public static function getScreenWidth():Int
	{
		return 0;
	}

	/**
	 * Gets the actual screen height using GetSystemMetrics (DPI-aware and accurate)
	 * @return Screen height in pixels
	 */
	@:functionCode('
		return GetSystemMetrics(SM_CYSCREEN);
	')
	public static function getScreenHeight():Int
	{
		return 0;
	}

	/**
	 * Gets the work area width (screen minus taskbar)
	 * @return Work area width in pixels
	 */
	@:functionCode('
		RECT rect;
		if (!SystemParametersInfo(SPI_GETWORKAREA, 0, &rect, 0)) return 0;
		return rect.right - rect.left;
	')
	public static function getWorkAreaWidth():Int
	{
		return 0;
	}

	/**
	 * Gets the work area height (screen minus taskbar)
	 * @return Work area height in pixels
	 */
	@:functionCode('
		RECT rect;
		if (!SystemParametersInfo(SPI_GETWORKAREA, 0, &rect, 0)) return 0;
		return rect.bottom - rect.top;
	')
	public static function getWorkAreaHeight():Int
	{
		return 0;
	}

	/**
	 * Gets the actual window client area width (excluding borders)
	 * @return Client width in pixels
	 */
	@:functionCode('
		HWND window = GET_ENGINE_WINDOW();
		if (!window) return 0;
		RECT rect;
		if (GetClientRect(window, &rect)) {
			return rect.right - rect.left;
		}
		return 0;
	')
	public static function getWindowClientWidth():Int
	{
		return 0;
	}

	/**
	 * Gets the actual window client area height (excluding borders and title bar)
	 * @return Client height in pixels
	 */
	@:functionCode('
		HWND window = GET_ENGINE_WINDOW();
		if (!window) return 0;
		RECT rect;
		if (GetClientRect(window, &rect)) {
			return rect.bottom - rect.top;
		}
		return 0;
	')
	public static function getWindowClientHeight():Int
	{
		return 0;
	}

	/**
	 * Gets the total window width (including borders and decorations)
	 * @return Window width in pixels
	 */
	@:functionCode('
		HWND window = GET_ENGINE_WINDOW();
		if (!window) return 0;
		RECT rect;
		if (GetWindowRect(window, &rect)) {
			return rect.right - rect.left;
		}
		return 0;
	')
	public static function getWindowWidth():Int
	{
		return 0;
	}

	/**
	 * Gets the total window height (including borders, title bar and decorations)
	 * @return Window height in pixels
	 */
	@:functionCode('
		HWND window = GET_ENGINE_WINDOW();
		if (!window) return 0;
		RECT rect;
		if (GetWindowRect(window, &rect)) {
			return rect.bottom - rect.top;
		}
		return 0;
	')
	public static function getWindowHeight():Int
	{
		return 0;
	}

	/**
	 * Gets the window X position on screen
	 * @return Window X coordinate in pixels
	 */
	@:functionCode('
		HWND window = GET_ENGINE_WINDOW();
		if (!window) return 0;
		RECT rect;
		if (GetWindowRect(window, &rect)) {
			return rect.left;
		}
		return 0;
	')
	public static function getWindowX():Int
	{
		return 0;
	}

	/**
	 * Gets the window Y position on screen
	 * @return Window Y coordinate in pixels
	 */
	@:functionCode('
		HWND window = GET_ENGINE_WINDOW();
		if (!window) return 0;
		RECT rect;
		if (GetWindowRect(window, &rect)) {
			return rect.top;
		}
		return 0;
	')
	public static function getWindowY():Int
	{
		return 0;
	}

	// === Memory Information Functions ===

	/**
	 * Gets the total physical RAM installed in the system (in MB)
	 * NOW USES: GetPhysicallyInstalledSystemMemory for more accurate detection
	 * @return Total RAM in megabytes
	 * @deprecated Use slushithings.cpp.CPPInterface.getRAM() instead
	 */
	public static function getTotalSystemRAM():Int
	{
		#if cpp
		return Std.int(slushithings.cpp.CPPInterface.getRAM());
		#else
		return 0;
		#end
	}

	/**
	 * Gets the available (free) physical RAM (in MB)
	 * @return Available RAM in megabytes
	 */
	@:functionCode('
		MEMORYSTATUSEX memInfo;
		memInfo.dwLength = sizeof(MEMORYSTATUSEX);
		
		if (GlobalMemoryStatusEx(&memInfo)) {
			DWORDLONG availPhysMem = memInfo.ullAvailPhys;
			// Convert bytes to MB
			return (int)(availPhysMem / 1024 / 1024);
		}
		
		return 0;
	')
	public static function getAvailableSystemRAM():Int
	{
		return 0;
	}

	/**
	 * Gets the memory load percentage (0-100)
	 * @return Memory usage percentage
	 */
	@:functionCode('
		MEMORYSTATUSEX memInfo;
		memInfo.dwLength = sizeof(MEMORYSTATUSEX);
		
		if (GlobalMemoryStatusEx(&memInfo)) {
			return (int)memInfo.dwMemoryLoad;
		}
		
		return 0;
	')
	public static function getMemoryLoadPercentage():Int
	{
		return 0;
	}

	/**
	 * Gets the number of CPU cores
	 * @return Number of logical processors
	 */
	@:functionCode('
		SYSTEM_INFO sysInfo;
		GetSystemInfo(&sysInfo);
		return (int)sysInfo.dwNumberOfProcessors;
	')
	public static function getCPUCoreCount():Int
	{
		return 0;
	}

	/**
	 * Gets the current process memory usage (Working Set) in bytes.
	 * This is the "Task Memory" shown in Task Manager.
	 * Same as WinAPI.getProcessMemoryWorkingSetSize() in official Funkin.
	 * @return Process memory usage in bytes as Float
	 */
	@:functionCode('
		PROCESS_MEMORY_COUNTERS_EX pmc;
		pmc.cb = sizeof(PROCESS_MEMORY_COUNTERS_EX);
		
		if (GetProcessMemoryInfo(GetCurrentProcess(), (PROCESS_MEMORY_COUNTERS*)&pmc, sizeof(pmc))) {
			// WorkingSetSize is the current working set (Task Memory)
			SIZE_T workingSetSize = pmc.WorkingSetSize;
			// Return as bytes (double for precision)
			return (double)workingSetSize;
		}
		
		return 0.0;
	')
	public static function getProcessMemoryUsage():Float
	{
		return 0.0;
	}

	@:functionCode('
		PROCESS_MEMORY_COUNTERS_EX pmc = {};
		pmc.cb = sizeof(pmc);
		if (GetProcessMemoryInfo(GetCurrentProcess(), (PROCESS_MEMORY_COUNTERS*)&pmc, sizeof(pmc)))
			return (double)pmc.PrivateUsage;
		return -1.0;
	')
	public static function getProcessPrivateMemory():Float
	{
		return -1.0;
	}

	// === Dynamic Library Loading Functions (for LuaJIT FFI support) ===

	/**
	 * Loads a dynamic library (DLL) into the process address space.
	 * This can be used with LuaJIT FFI to load native libraries.
	 * @param libraryPath Path to the DLL file (absolute or relative)
	 * @return Handle to the loaded library (as Float/double for precision), or 0.0 if failed
	 */
	@:functionCode('
		if (libraryPath == null() || libraryPath.length == 0) return 0.0;
		HMODULE hModule = LoadLibraryA(libraryPath);
		return (double)(uintptr_t)hModule;
	')
	public static function loadLibrary(libraryPath:String):Float
	{
		return 0.0;
	}

	/**
	 * Gets the address of an exported function from a loaded library.
	 * Use with loadLibrary to call native functions.
	 * @param libraryHandle Handle returned by loadLibrary
	 * @param functionName Name of the exported function
	 * @return Address of the function (as Float/double), or 0.0 if not found
	 */
	@:functionCode('
		HMODULE hModule = (HMODULE)(uintptr_t)libraryHandle;
		if (!hModule || functionName == null() || functionName.length == 0) return 0.0;
		FARPROC funcAddr = GetProcAddress(hModule, functionName);
		return (double)(uintptr_t)funcAddr;
	')
	public static function getProcAddress(libraryHandle:Float, functionName:String):Float
	{
		return 0.0;
	}

	/**
	 * Frees a loaded library from memory.
	 * @param libraryHandle Handle returned by loadLibrary
	 * @return True if successfully freed, false otherwise
	 */
	@:functionCode('
		HMODULE hModule = (HMODULE)(uintptr_t)libraryHandle;
		if (!hModule) return false;
		return FreeLibrary(hModule) != 0;
	')
	public static function freeLibrary(libraryHandle:Float):Bool
	{
		return false;
	}

	/**
	 * Gets the handle of an already loaded module by name.
	 * @param moduleName Name of the module (e.g., "kernel32.dll"), or NULL for current executable
	 * @return Handle to the module (as Float/double), or 0.0 if not found
	 */
	@:functionCode('
		const char* name = (moduleName != null() && moduleName.length > 0) ? moduleName : NULL;
		HMODULE hModule = GetModuleHandleA(name);
		return (double)(uintptr_t)hModule;
	')
	public static function getModuleHandle(moduleName:String = null):Float
	{
		return 0.0;
	}

	/**
	 * Gets the full path of a loaded module.
	 * @param moduleHandle Handle of the module (from loadLibrary or getModuleHandle), or 0.0 for current exe
	 * @return Full path to the module file, or empty string if failed
	 */
	@:functionCode('
		HMODULE hModule = (HMODULE)(uintptr_t)moduleHandle;
		char path[MAX_PATH];
		
		if (GetModuleFileNameA(hModule, path, MAX_PATH) > 0) {
			return String(path);
		}
		
		return String("");
	')
	public static function getModulePath(moduleHandle:Float = 0.0):String
	{
		return "";
	}

	/**
	 * Sets the window opacity/alpha
	 * @param alpha Opacity value (0.0 = fully transparent, 1.0 = fully opaque)
	 */
	@:functionCode('
		HWND hwnd = GET_ENGINE_WINDOW();
		if (!hwnd) return;
		
		// Get current window style
		LONG_PTR exStyle = GetWindowLongPtr(hwnd, GWL_EXSTYLE);
		
		// Add WS_EX_LAYERED if not already set
		if (!(exStyle & WS_EX_LAYERED)) {
			SetWindowLongPtr(hwnd, GWL_EXSTYLE, exStyle | WS_EX_LAYERED);
		}
		
		// Set the layered window attributes
		SetLayeredWindowAttributes(hwnd, 0, CLAMP_ALPHA_BYTE(alpha), LWA_ALPHA);
	')
	public static function setWindowOpacity(alpha:Float):Void
	{
	}

	/**
	 * Gets the current window opacity/alpha
	 * @return Current opacity value (0.0 - 1.0)
	 */
	@:functionCode('
		HWND hwnd = GET_ENGINE_WINDOW();
		if (!hwnd) return 1.0;
		
		BYTE alphaValue = 255;
		DWORD flags = 0;
		COLORREF colorKey = 0;
		
		// Try to get the current alpha value
		if (GetLayeredWindowAttributes(hwnd, &colorKey, &alphaValue, &flags)) {
			// Convert byte (0-255) to float (0.0-1.0)
			return (double)alphaValue / 255.0;
		}
		
		// Default to fully opaque if we can\'t get the value
		return 1.0;
	')
	public static function getWindowOpacity():Float
	{
		return 1.0;
	}

	/** Enables or disables color-key transparency while retaining window opacity. */
	@:functionCode('
		HWND hwnd = GET_ENGINE_WINDOW();
		if (!hwnd) return false;
		LONG_PTR style = GetWindowLongPtr(hwnd, GWL_EXSTYLE);
		BYTE alpha = 255; DWORD flags = 0; COLORREF previous = 0;
		if (!(style & WS_EX_LAYERED) || !GetLayeredWindowAttributes(hwnd, &previous, &alpha, &flags) || !(flags & LWA_ALPHA)) alpha = 255;
		if (!(style & WS_EX_LAYERED)) {
			SetLastError(0);
			if (!SetWindowLongPtr(hwnd, GWL_EXSTYLE, style | WS_EX_LAYERED) && GetLastError()) return false;
		}
		COLORREF key = RGB((color >> 16) & 255, (color >> 8) & 255, color & 255);
		return SetLayeredWindowAttributes(hwnd, key, alpha, LWA_ALPHA | (transparent ? LWA_COLORKEY : 0)) != 0;
	')
	public static function setWindowTransparent(transparent:Bool, color:Int = 0):Bool return false;

	#end
}

/**
 * MessageBox icon types for showMessageBox function
 */
enum abstract MessageBoxIcon(Int)
{
	var MSG_ERROR = 0x00000010;
	var MSG_QUESTION = 0x00000020;
	var MSG_WARNING = 0x00000030;
	var MSG_INFORMATION = 0x00000040;
}

