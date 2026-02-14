#include "Application.hpp"
#include <cassert>
#include <filesystem>
#include <sstream>
#include <iomanip>
#include <algorithm>
#include <cctype>

#include <iniparser.hpp>
#include "utils/NtUtils.hpp"
#include "utils/Log.hpp"

#pragma comment(lib, "Gdiplus.lib")

#define WM_USER_SET_POSITION (WM_APP + 100)
#define WM_USER_SET_SIZE (WM_APP + 101)
#define WM_USER_SET_COLOR (WM_APP + 102)
#define WM_USER_SUSPEND (WM_APP + 200)

static constexpr LPCWSTR kWindowClassName = L"CrosshairWindowClass";
static constexpr LPCWSTR kWindowName = L"CrosshairWindow";

Application *Application::s_instance = nullptr;

Application::Application() {
    s_instance = this;
}

Application::~Application() {
	if (m_crosshairImage) {
		delete m_crosshairImage;
		m_crosshairImage = nullptr;
	}
	shutdownGDIPlus();
	::DestroyWindow(m_hWnd);
}

int Application::run(int argc, char *argv[]) {
	// Single instance check
	HANDLE mutex = ::CreateMutexW(nullptr, TRUE, L"CrosshairAppMutex");

	if (::GetLastError() == ERROR_ALREADY_EXISTS) {
		// Try to launch settings.exe, otherwise close the running app.
		auto exePath = GetModuleFilepath();
		if (!exePath.empty()) {
			auto dir = std::filesystem::path(exePath).parent_path();
			auto settingsPath = dir / L"settings.exe";
			if (std::filesystem::exists(settingsPath)) {
				::ShellExecuteW(nullptr, L"open", settingsPath.c_str(), nullptr, dir.c_str(), SW_SHOWNORMAL);
				return 0;
			}
		}

		// settings.exe not found — close the running instance.
		HWND hwnd = ::FindWindowW(kWindowClassName, kWindowName);
		DWORD pid = 0;
		::GetWindowThreadProcessId(hwnd, &pid);
		auto result = NtUtils::ResumeProcess(pid);
		if (!result) Log::Error("{}", result.error().str());
		if (hwnd) ::PostMessageW(hwnd, WM_CLOSE, 0, 0);
		return 0;
	}

	// Initialize GDI+ before anything that needs rendering
	initGDIPlus();

	if (!createWindow(kWindowClassName, kWindowName)) {
		ShowMessageBox("Crosshair Error", "Failed to initialize window.");
		return 1;
	}

	// Initialize
	loadConfiguration();

	// Apply config to window
	applyConfig(m_entries);

	::PostMessageW(m_hWnd, WM_USER_SUSPEND, 0, 0);

	// Message Loop
	MSG msg = {};
	while (::GetMessage(&msg, nullptr, 0, 0)) {
		::TranslateMessage(&msg);
		::DispatchMessage(&msg);
	}

	::ReleaseMutex(mutex);
	::CloseHandle(mutex);
	return 0;
}

void Application::loadConfiguration() {
	constexpr const char iniFilename[] = "settings.ini";
	INIParser ini(iniFilename);
	bool success = ini.LoadFile();
	m_entries = ConfigParser::GetConfigEntries(&ini);
	if (!success) Log::Error("{}", ini.GetLastError());
}

int Application::ShowMessageBox(LPCSTR lpCaption, LPCSTR lpText) {
	return ::MessageBoxA(NULL, lpText, lpCaption, MB_OK | MB_ICONERROR);
}

std::wstring Application::GetModuleFilepath() {
	wchar_t exeFilepath[MAX_PATH];
	DWORD length = ::GetModuleFileNameW(nullptr, exeFilepath, MAX_PATH);
	if (length == 0 || length == MAX_PATH) return L"";
	return std::wstring(exeFilepath);
}

// --- GDI+ ---

void Application::initGDIPlus() {
	Gdiplus::GdiplusStartupInput gdiplusStartupInput;
	Gdiplus::GdiplusStartup(&m_gdiplusToken, &gdiplusStartupInput, NULL);
}

void Application::shutdownGDIPlus() {
	if (m_gdiplusToken) {
		Gdiplus::GdiplusShutdown(m_gdiplusToken);
		m_gdiplusToken = 0;
	}
}

// --- Crosshair operations ---

void Application::applyConfig(const ConfigEntries &config) {
	m_entries = config;

	if (!m_hWnd) return;

	// Load Image
	if (m_crosshairImage) {
		delete m_crosshairImage;
		m_crosshairImage = nullptr;
	}

	if (m_entries.path.empty()) {
		ShowMessageBox("Crosshair Error", "No crosshair image path specified.");
		::PostQuitMessage(0);
		return;
	}

	std::wstring widestr = std::wstring(m_entries.path.begin(), m_entries.path.end());
	m_crosshairImage = Gdiplus::Image::FromFile(widestr.c_str());

	updateCrosshair();

	// Show window if not visible
	::ShowWindow(m_hWnd, SW_SHOWNA);
}

void Application::updatePosition(int x, int y) {
	m_entries.posX = x;
	m_entries.posY = y;
	updateCrosshair();
}

void Application::updateSize(int size) {
	m_entries.size = size;
	updateCrosshair();
}

void Application::setColor(uint32_t argb) {
	if (argb == 0) {
		m_entries.color.clear();
	} else {
		std::ostringstream oss;
		oss << "0x" << std::uppercase << std::hex << std::setfill('0') << std::setw(8) << argb;
		m_entries.color = oss.str();
	}
	updateCrosshair();
}

void Application::updateCrosshairPath(const std::string &path) {
	m_entries.path = path;

	if (m_crosshairImage) {
		delete m_crosshairImage;
		m_crosshairImage = nullptr;
	}

	std::wstring widestr(path.begin(), path.end());
	m_crosshairImage = Gdiplus::Image::FromFile(widestr.c_str());

	updateCrosshair();

	if (m_hWnd) ::ShowWindow(m_hWnd, SW_SHOWNA);
}

void Application::updateCrosshair() {
	if (!m_crosshairImage || m_crosshairImage->GetLastStatus() != Gdiplus::Ok) {
		return;
	}

	updateLayeredWindow();
}

void Application::updateLayeredWindow() {
	if (!m_hWnd || !m_crosshairImage) return;

	int imgWidth = m_crosshairImage->GetWidth();
	int imgHeight = m_crosshairImage->GetHeight();

	int targetWidth = imgWidth;
	int targetHeight = imgHeight;

	if (m_entries.size > 0) {
		targetWidth = m_entries.size;
		targetHeight = (int)((float)imgHeight * ((float)m_entries.size / (float)imgWidth));
	}

	// Position
	int x = 0;
	int y = 0;

	if (m_entries.posX == -1 || m_entries.posY == -1) {
		int screenW = ::GetSystemMetrics(SM_CXSCREEN);
		int screenH = ::GetSystemMetrics(SM_CYSCREEN);
		x = (screenW - targetWidth) / 2;
		y = (screenH - targetHeight) / 2;
	}

	if (m_entries.posX != -1) x = m_entries.posX;
	if (m_entries.posY != -1) y = m_entries.posY;

	HDC hdcScreen = ::GetDC(NULL);
	HDC hdcMem = ::CreateCompatibleDC(hdcScreen);
	HBITMAP hBitmap = ::CreateCompatibleBitmap(hdcScreen, targetWidth, targetHeight);
	HBITMAP hOldBitmap = (HBITMAP)::SelectObject(hdcMem, hBitmap);

	// Draw GDI+
	{
		Gdiplus::Graphics graphics(hdcMem);
		graphics.SetSmoothingMode(Gdiplus::SmoothingModeAntiAlias);
		graphics.SetInterpolationMode(Gdiplus::InterpolationModeHighQualityBicubic);
	}
	::SelectObject(hdcMem, hOldBitmap);
	::DeleteObject(hBitmap);
	::DeleteDC(hdcMem);
	::ReleaseDC(NULL, hdcScreen);

	// RE-ATTEMPT with DIB Section which is required for GDI+ to write alpha correctly to be used by UpdateLayeredWindow

	BITMAPINFO bmi = {0};
	bmi.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
	bmi.bmiHeader.biWidth = targetWidth;
	bmi.bmiHeader.biHeight = targetHeight; // Top-down
	bmi.bmiHeader.biPlanes = 1;
	bmi.bmiHeader.biBitCount = 32; // 32-bit for alpha
	bmi.bmiHeader.biCompression = BI_RGB;

	void *pvBits = NULL;
	HDC hdc = ::CreateCompatibleDC(NULL);
	HBITMAP hbm = ::CreateDIBSection(hdc, &bmi, DIB_RGB_COLORS, &pvBits, NULL, 0);
	::SelectObject(hdc, hbm);

	{
		Gdiplus::Graphics graphics(hdc);
		graphics.SetSmoothingMode(Gdiplus::SmoothingModeHighQuality);
		graphics.SetInterpolationMode(Gdiplus::InterpolationModeHighQualityBicubic);

		// Apply color tint if a valid hex color is set
		bool hasColor = false;
		uint32_t argb = 0;
		if (m_entries.color.size() >= 3 && m_entries.color.substr(0, 2) == "0x") {
			auto hex = m_entries.color.substr(2);
			if (!hex.empty() && std::all_of(hex.begin(), hex.end(), ::isxdigit)) {
				argb = std::stoul(hex, nullptr, 16);
				hasColor = true;
			}
		} else if (m_entries.color.size() >= 2 && m_entries.color[0] == '#') {
			auto hex = m_entries.color.substr(1);
			if (!hex.empty() && std::all_of(hex.begin(), hex.end(), ::isxdigit)) {
				argb = std::stoul(hex, nullptr, 16);
				hasColor = true;
			}
		}

		if (hasColor) {
			float a = ((argb >> 24) & 0xFF) / 255.0f;
			float r = ((argb >> 16) & 0xFF) / 255.0f;
			float g = ((argb >> 8) & 0xFF) / 255.0f;
			float b = (argb & 0xFF) / 255.0f;

			// Zero out source RGB, keep source alpha, add target color via translation
			Gdiplus::ColorMatrix colorMatrix = {0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
												0, 0, 0, 0, 0, a, 0, r, g, b, 0, 1};

			Gdiplus::ImageAttributes imgAttr;
			imgAttr.SetColorMatrix(&colorMatrix, Gdiplus::ColorMatrixFlagsDefault, Gdiplus::ColorAdjustTypeBitmap);

			Gdiplus::Rect destRect(0, 0, targetWidth, targetHeight);
			graphics.DrawImage(
				m_crosshairImage,
				destRect,
				0,
				0,
				m_crosshairImage->GetWidth(),
				m_crosshairImage->GetHeight(),
				Gdiplus::UnitPixel,
				&imgAttr
			);
		} else {
			graphics.DrawImage(m_crosshairImage, 0, 0, targetWidth, targetHeight);
		}
	}

	POINT ptSrc = {0, 0};
	SIZE sizeWnd = {targetWidth, targetHeight};
	POINT ptDst = {x, y};

	BLENDFUNCTION blend = {0};
	blend.BlendOp = AC_SRC_OVER;
	blend.BlendFlags = 0;
	blend.SourceConstantAlpha = 255;
	blend.AlphaFormat = AC_SRC_ALPHA; // Use per-pixel alpha

	::UpdateLayeredWindow(m_hWnd, NULL, &ptDst, &sizeWnd, hdc, &ptSrc, 0, &blend, ULW_ALPHA);

	::DeleteObject(hbm);
	::DeleteDC(hdc);
}

bool Application::createWindow(LPCWSTR lpClassName, LPCWSTR lpWindowName) {
	WNDCLASSEXW wc = {
		sizeof(wc),
		CS_CLASSDC,
		WndProc,
		0L,
		0L,
		GetModuleHandle(nullptr),
		nullptr,
		nullptr,
		nullptr,
		nullptr,
		lpClassName,
		nullptr,
	};

	::RegisterClassExW(&wc);

	// Initial style: Layered, Transparent (clickthrough), ToolWindow (hide from taskbar), TopMost
	m_hWnd = ::CreateWindowExW(
		WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOOLWINDOW | WS_EX_TOPMOST,
		wc.lpszClassName,
		lpWindowName,
		WS_POPUP, // Popup window, no borders
		0,
		0,
		100,
		100, // Initial size, will be resized
		nullptr,
		nullptr,
		wc.hInstance,
		this // Pass this pointer for future use if needed
	);

	if (m_hWnd) {
		::SetWindowLongPtrW(m_hWnd, GWLP_USERDATA, reinterpret_cast<LONG_PTR>(this));
	}

	return m_hWnd != nullptr;
}

// --- Message handling ---

LRESULT WINAPI Application::WndProc(HWND hWnd, UINT msg, WPARAM wParam, LPARAM lParam) {
	switch (msg) {
		case WM_USER_SET_POSITION: {
			s_instance->updatePosition(static_cast<int>(wParam), static_cast<int>(lParam));
			return 0;
		}
		case WM_USER_SET_SIZE: {
			s_instance->updateSize(static_cast<int>(wParam));
			return 0;
		}
		case WM_USER_SET_COLOR: {
			s_instance->setColor(static_cast<uint32_t>(wParam));
			return 0;
		}
		case WM_COPYDATA: {
			auto *cds = reinterpret_cast<COPYDATASTRUCT *>(lParam);
			if (cds) {
				std::string path(static_cast<const char *>(cds->lpData), cds->cbData);
				// Remove trailing null terminator if present
				if (!path.empty() && path.back() == '\0') path.pop_back();
				s_instance->updateCrosshairPath(path);
				return 0; // Handled
			}
			break;
		}
		case WM_USER_SUSPEND: {
			auto result = NtUtils::SuspendProcess(GetCurrentProcessId());
			if (!result) Log::Error("{}", result.error().str());
			return 0;
		}
		case WM_DESTROY: {
			::PostQuitMessage(0);
			return 0;
		}
	}

	return ::DefWindowProcW(hWnd, msg, wParam, lParam);
}
