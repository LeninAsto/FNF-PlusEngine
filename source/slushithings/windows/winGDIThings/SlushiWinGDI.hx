package slushithings.windows.winGDIThings;

import flixel.util.FlxColor;

/**
 * Main class of the Windows GDI effects, it has the C++ code of the effects, 
 * and there are functions to prepare, start and remove an added effect
 * (some of the GDI effect code is taken from the MENZ malware source code)
 * Based on Slushi Engine implementation
 * 
 * Author: Slushi
 */
#if windows
@:cppFileCode('
#include <Windows.h>
#include <windowsx.h>
#include <cstdio>
#include <iostream>
#include <tchar.h>
#include <dwmapi.h>
#include <winuser.h>
#include <winternl.h>
#include <Shlobj.h>
#include <commctrl.h>
#include <string>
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

#include <locale>
#include <codecvt>

#include <math.h>
#include <cmath>

#define UNICODE

#pragma comment(lib, "Dwmapi")
#pragma comment(lib, "ntdll.lib")
#pragma comment(lib, "User32.lib")
#pragma comment(lib, "Shell32.lib")
#pragma comment(lib, "gdi32.lib")

/////////////////////////////////////////////////////////////////////////////

static float gdiElapsedTime = 0;

static LRESULT CALLBACK gdiOverlayProc(HWND hwnd, UINT message, WPARAM wparam, LPARAM lparam) {
	if (message == WM_ERASEBKGND) return 1;
	return DefWindowProcW(hwnd, message, wparam, lparam);
}

static HWND gdiOverlay = NULL;
static DWORD gdiOverlayOwner = 0;
static unsigned int gdiOverlayGeneration = 0;
static unsigned int tunnelGeneration = 0;
static HDC tunnelSnapshot = NULL;
static HBITMAP tunnelBitmap = NULL;
static HGDIOBJ tunnelPreviousBitmap = NULL;

static void clearPrimaryGDIOverlay() {
	if (gdiOverlay && gdiOverlayOwner == GetCurrentThreadId()) {
		if (tunnelSnapshot && tunnelPreviousBitmap) SelectObject(tunnelSnapshot, tunnelPreviousBitmap);
		if (tunnelBitmap) DeleteObject(tunnelBitmap);
		if (tunnelSnapshot) DeleteDC(tunnelSnapshot);
		tunnelSnapshot = NULL;
		tunnelBitmap = NULL;
		tunnelPreviousBitmap = NULL;
		tunnelGeneration = 0;
		DestroyWindow(gdiOverlay);
		gdiOverlay = NULL;
		gdiOverlayOwner = 0;
	}
}

static bool getPrimaryDrawingContext(HWND& overlay, HDC& hdc, HDC& source, RECT& rekt) {
	POINT origin = {0, 0};
	HMONITOR monitor = MonitorFromPoint(origin, MONITOR_DEFAULTTOPRIMARY);
	MONITORINFO info = {};
	info.cbSize = sizeof(info);
	if (!monitor || !GetMonitorInfoW(monitor, &info)) return false;

	static const wchar_t* className = L"PlusEngineGDIOverlay";
	static bool registered = false;
	if (!registered) {
		WNDCLASSW cls = {};
		cls.lpfnWndProc = gdiOverlayProc;
		cls.hInstance = GetModuleHandleW(NULL);
		cls.lpszClassName = className;
		if (!RegisterClassW(&cls) && GetLastError() != ERROR_CLASS_ALREADY_EXISTS) return false;
		registered = true;
	}

	rekt.left = 0;
	rekt.top = 0;
	rekt.right = info.rcMonitor.right - info.rcMonitor.left;
	rekt.bottom = info.rcMonitor.bottom - info.rcMonitor.top;
	if (gdiOverlay && gdiOverlayOwner != GetCurrentThreadId()) return false;
	if (gdiOverlay) {
		RECT current;
		if (!IsWindow(gdiOverlay) || !GetWindowRect(gdiOverlay, &current)
			|| current.left != info.rcMonitor.left || current.top != info.rcMonitor.top
			|| current.right != info.rcMonitor.right || current.bottom != info.rcMonitor.bottom)
			clearPrimaryGDIOverlay();
	}

	bool created = false;
	if (!gdiOverlay) {
		gdiOverlay = CreateWindowExW(WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW,
			className, L"", WS_POPUP, info.rcMonitor.left, info.rcMonitor.top, rekt.right, rekt.bottom,
			NULL, NULL, GetModuleHandleW(NULL), NULL);
		if (!gdiOverlay) return false;
		gdiOverlayOwner = GetCurrentThreadId();
		++gdiOverlayGeneration;
		if (!SetLayeredWindowAttributes(gdiOverlay, RGB(1, 2, 3), 255, LWA_COLORKEY)) {
			clearPrimaryGDIOverlay();
			return false;
		}
		HWND gameWindow = GetForegroundWindow();
		DWORD gameProcessId = 0;
		if (gameWindow) GetWindowThreadProcessId(gameWindow, &gameProcessId);
		if (!gameWindow || gameProcessId != GetCurrentProcessId()
			|| !SetWindowPos(gdiOverlay, gameWindow, 0, 0, 0, 0,
				SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_SHOWWINDOW)) {
			clearPrimaryGDIOverlay();
			return false;
		}
		UpdateWindow(gdiOverlay);
		created = true;
	}

	overlay = gdiOverlay;
	hdc = GetDC(overlay);
	source = GetDC(NULL);
	if (!hdc || !source) {
		if (hdc) ReleaseDC(overlay, hdc);
		if (source) ReleaseDC(NULL, source);
		clearPrimaryGDIOverlay();
		return false;
	}
	if (created) {
		HBRUSH brush = CreateSolidBrush(RGB(1, 2, 3));
		if (!brush) {
			ReleaseDC(overlay, hdc);
			ReleaseDC(NULL, source);
			clearPrimaryGDIOverlay();
			return false;
		}
		FillRect(hdc, &rekt, brush);
		DeleteObject(brush);
	}
	IntersectClipRect(hdc, 0, 0, rekt.right, rekt.bottom);
	return true;
}

static void releasePrimaryDrawingContext(HWND overlay, HDC hdc, HDC source) {
	GdiFlush();
	ReleaseDC(overlay, hdc);
	ReleaseDC(NULL, source);
}

static int safeRand(int limit) {
	return limit > 0 ? rand() % limit : 0;
}

int payloadDrawErrors() {
	int ix = GetSystemMetrics(SM_CXICON) / 2;
	int iy = GetSystemMetrics(SM_CYICON) / 2;
	HWND overlay = NULL;
	HDC hdc = NULL;
	HDC source = NULL;
	RECT rekt;
	if (!getPrimaryDrawingContext(overlay, hdc, source, rekt)) return 16;

	POINT cursor;
	if (GetCursorPos(&cursor) && PtInRect(&rekt, cursor))
		DrawIcon(hdc, cursor.x - ix, cursor.y - iy, LoadIcon(NULL, IDI_ERROR));

	if (rand() % (int)(10/(gdiElapsedTime/500.0+1)+1) == 0) {
		DrawIcon(hdc, rekt.left + safeRand(rekt.right - rekt.left),
			rekt.top + safeRand(rekt.bottom - rekt.top), LoadIcon(NULL, IDI_WARNING));
	}

	releasePrimaryDrawingContext(overlay, hdc, source);
	return 2;
}

int payloadBlink() {
	HWND overlay = NULL;
	HDC hdc = NULL;
	HDC source = NULL;
	RECT rekt;
	if (!getPrimaryDrawingContext(overlay, hdc, source, rekt)) return 100;

	BitBlt(hdc, rekt.left, rekt.top, rekt.right - rekt.left, rekt.bottom - rekt.top, source, rekt.left, rekt.top, NOTSRCCOPY);
	releasePrimaryDrawingContext(overlay, hdc, source);

	out: return 100;
}

int payloadGlitchs() {
	HWND overlay = NULL;
	HDC hdc = NULL;
	HDC source = NULL;
	RECT rekt;
	if (!getPrimaryDrawingContext(overlay, hdc, source, rekt)) return 40;

	int maxX = rekt.right - rekt.left - 100;
	int maxY = rekt.bottom - rekt.top - 100;
	if (maxX < 1) maxX = 1;
	if (maxY < 1) maxY = 1;
	int x1 = safeRand(maxX);
	int y1 = safeRand(maxY);
	int x2 = safeRand(maxX);
	int y2 = safeRand(maxY);
	int widthLimit = maxX < 600 ? maxX : 600;
	int heightLimit = maxY < 600 ? maxY : 600;
	int width = safeRand(widthLimit);
	int height = safeRand(heightLimit);

	BitBlt(hdc, rekt.left + x1, rekt.top + y1, width, height, source, rekt.left + x2, rekt.top + y2, SRCCOPY);
	releasePrimaryDrawingContext(overlay, hdc, source);

	out: return 200.0 / (gdiElapsedTime / 5.0 + 1) + 3;
}

int payloadTunnel() {
	HWND overlay = NULL;
	HDC hdc = NULL;
	HDC source = NULL;
	RECT rekt;
	if (!getPrimaryDrawingContext(overlay, hdc, source, rekt)) return 40;

	int width = rekt.right - rekt.left;
	int height = rekt.bottom - rekt.top;
	if (width > 100 && height > 100) {
		if (tunnelGeneration != gdiOverlayGeneration) {
			BitBlt(hdc, 0, 0, width, height, source, 0, 0, SRCCOPY);
			tunnelGeneration = gdiOverlayGeneration;
		}
		if (!tunnelSnapshot) {
			tunnelSnapshot = CreateCompatibleDC(hdc);
			tunnelBitmap = tunnelSnapshot ? CreateCompatibleBitmap(hdc, width, height) : NULL;
			if (tunnelSnapshot && tunnelBitmap)
				tunnelPreviousBitmap = SelectObject(tunnelSnapshot, tunnelBitmap);
			else {
				if (tunnelBitmap) DeleteObject(tunnelBitmap);
				if (tunnelSnapshot) DeleteDC(tunnelSnapshot);
				tunnelSnapshot = NULL;
				tunnelBitmap = NULL;
			}
		}
		if (tunnelSnapshot && tunnelBitmap) {
			BitBlt(tunnelSnapshot, 0, 0, width, height, hdc, 0, 0, SRCCOPY);
			StretchBlt(hdc, 50, 50, width - 100, height - 100, tunnelSnapshot, 0, 0, width, height, SRCCOPY);
		}
	}

	releasePrimaryDrawingContext(overlay, hdc, source);

	out: return 200.0 / (gdiElapsedTime / 5.0 + 1) + 4;
}

int payloadScreenShake() {
	HWND overlay = NULL;
	HDC hdc = NULL;
	HDC source = NULL;
	RECT rekt;
	if (!getPrimaryDrawingContext(overlay, hdc, source, rekt)) return 16;

	int width = rekt.right - rekt.left;
	int height = rekt.bottom - rekt.top;
	if (width > 1 && height > 1)
		BitBlt(hdc, rekt.left + safeRand(2), rekt.top + safeRand(2), width - 1, height - 1,
			source, rekt.left + safeRand(2), rekt.top + safeRand(2), SRCCOPY);
	releasePrimaryDrawingContext(overlay, hdc, source);
	return 0;
}

/////////////////////////////////////////////////////////////////////////////

BOOL CALLBACK EnumChildProc(HWND hwnd, LPARAM lParam) {

    LPWSTR newText = (LPWSTR)lParam;

    SendMessageTimeoutW(hwnd, WM_SETTEXT, NULL, (LPARAM)newText, SMTO_ABORTIFHUNG, 0, NULL);

    return 1;
}

')
#end
class SlushiWinGDI
{
	#if windows
	@:functionCode('
        gdiElapsedTime = elapsed;
    ')
	public static function setElapsedTime(elapsed:Float)
	{
	}

	@:functionCode('
        clearPrimaryGDIOverlay();
    ')
	public static function _clearOverlay()
	{
	}

	@:functionCode('
        payloadDrawErrors();
    ')
	public static function _drawIcons()
	{
	}

	@:functionCode('
        payloadBlink();
    ')
	public static function _screenBlink()
	{
	}

	@:functionCode('
        payloadGlitchs();
    ')
	public static function _screenGlitches()
	{
	}

	@:functionCode('
        payloadTunnel();
    ')
	public static function _screenTunnel()
	{
	}

	@:functionCode('
        payloadScreenShake();
    ')
	public static function _screenShake()
	{
	}

	@:functionCode('
        std::string s = text;
        std::wstring_convert<std::codecvt_utf8_utf16<wchar_t>> converter;
        std::wstring wide = converter.from_bytes(s);

        LPCWSTR result = wide.c_str();

        HWND hwnd = GetForegroundWindow();
        if (hwnd) SetWindowTextW(hwnd, result);
    ')
	public static function _setCustomTitleTextToWindows(text:String = "...")
	{
	}
	#end

	/////////////////////////////////////////////////////////////////////////////
	public static function prepareGDIEffect(effect:String, wait:Float = 0)
	{
		#if windows
		var effectClass = Type.resolveClass('slushithings.windows.winGDIThings.SLWinEffect_' + effect);
		if (effectClass != null)
		{
			var initEffect = Type.createInstance(effectClass, []);
			WinGDIThread.effectsMutex.acquire();
			WinGDIThread.gdiEffects.set(effect, new SlushiWinGDIEffectData(initEffect, Math.max(0, wait), false));
			WinGDIThread.effectsMutex.release();
			trace('[SlushiWinGDI]: Created [${effect}] GDI effect from class [SLWinEffect_${effect}]');
		}
		else
		{
			trace('[SlushiWinGDI ERROR]: [SLWinEffect_${effect}] not found!');
		}
		#end
	}

	public static function setGDIEffectWaitTime(effect:String, wait:Float)
	{
		#if windows
		WinGDIThread.effectsMutex.acquire();
		var gdi = WinGDIThread.gdiEffects.get(effect);
		if (gdi != null)
		{
			gdi.wait = Math.max(0, wait);
			WinGDIThread.effectsMutex.release();
		}
		else
		{
			WinGDIThread.effectsMutex.release();
			trace('[SlushiWinGDI ERROR]: [SLWinEffect_${effect}] not found!');
		}
		#end
	}

	public static function removeGDIEffect(effect:String)
	{
		#if windows
		WinGDIThread.effectsMutex.acquire();
		var gdi = WinGDIThread.gdiEffects.get(effect);
		if (gdi != null)
		{
			WinGDIThread.gdiEffects.remove(effect);
			WinGDIThread.effectsMutex.release();
			trace('[SlushiWinGDI]: Removed [${effect}] GDI effect');
		}
		else
		{
			WinGDIThread.effectsMutex.release();
			trace('[SlushiWinGDI ERROR]: [SLWinEffect_${effect}] not found!');
		}
		#end
	}

	public static function enableGDIEffect(effect:String, enabled:Bool = true)
	{
		#if windows
		WinGDIThread.effectsMutex.acquire();
		var gdi = WinGDIThread.gdiEffects.get(effect);
		if (gdi != null)
		{
			gdi.enabled = enabled;
			WinGDIThread.effectsMutex.release();
			trace('[SlushiWinGDI]: ${enabled ? "Enabled" : "Disabled"} [${effect}] GDI effect');
		}
		else
		{
			WinGDIThread.effectsMutex.release();
			trace('[SlushiWinGDI ERROR]: [SLWinEffect_${effect}] not found!');
		}
		#end
	}
}

class SlushiWinGDIEffect
{
	#if windows
	public function update()
	{
	}
	#end
}

#if windows
class SLWinEffect_DrawIcons extends SlushiWinGDIEffect
{
	override public function update()
	{
		SlushiWinGDI._drawIcons();
	}
}

class SLWinEffect_ScreenBlink extends SlushiWinGDIEffect
{
	override public function update()
	{
		SlushiWinGDI._screenBlink();
	}
}

class SLWinEffect_ScreenGlitches extends SlushiWinGDIEffect
{
	override public function update()
	{
		SlushiWinGDI._screenGlitches();
	}
}

class SLWinEffect_ScreenShake extends SlushiWinGDIEffect
{
	override public function update()
	{
		SlushiWinGDI._screenShake();
	}
}

class SLWinEffect_ScreenTunnel extends SlushiWinGDIEffect
{
	override public function update()
	{
		SlushiWinGDI._screenTunnel();
	}
}

class SLWinEffect_SetTitleTextToWindows extends SlushiWinGDIEffect
{
	public var text:String = "";

	override public function update()
	{
		SlushiWinGDI._setCustomTitleTextToWindows(text);
	}
}
#end

