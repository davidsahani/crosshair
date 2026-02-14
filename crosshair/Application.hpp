#pragma once

#include <string>
#include <Windows.h>
#include <gdiplus.h>

#include "utils/ConfigParser.hpp"

class Application {
public:
	Application();
	~Application();

	int run(int argc, char *argv[]);

	void loadConfiguration();

	// Crosshair operations
	void applyConfig(const ConfigEntries &config);
	void updatePosition(int x, int y);
	void updateSize(int size);
	void setColor(uint32_t argb);
	void updateCrosshairPath(const std::string &path);

private:
	bool createWindow(LPCWSTR lpClassName, LPCWSTR lpWindowName);

	void initGDIPlus();
	void shutdownGDIPlus();
	void updateCrosshair();
	void updateLayeredWindow();

	static std::wstring GetModuleFilepath();
    static int ShowMessageBox(LPCSTR lpCaption, LPCSTR lpText);

	HWND m_hWnd;
	ConfigEntries m_entries;
	ULONG_PTR m_gdiplusToken = 0;
	Gdiplus::Image *m_crosshairImage = nullptr;
	static Application *s_instance;
	static LRESULT WINAPI WndProc(HWND hWnd, UINT msg, WPARAM wParam, LPARAM lParam);
};
