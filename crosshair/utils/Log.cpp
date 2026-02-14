#include "Log.hpp"
#include <ctime>
#include <iostream>
#include <sstream>
#include <fstream>
#include <filesystem>
#include <mutex>
#include <codecvt>

std::string g_logFilepath = "log.txt";
std::mutex g_logMutex; // for thread-safety

void Log::SetLogFile(const std::string &filepath) {
    std::lock_guard<std::mutex> lock(g_logMutex);
    g_logFilepath = filepath;
}

void Log::Msg(Level level, const std::string &message) {
    std::string levelStr = GetLevelString(level);
    // Lock mutex before IO to avoid race conditions
	std::lock_guard<std::mutex> lock(g_logMutex);

#ifndef NDEBUG
    std::ostream &outStream = (level == Level::Error || level == Level::Fatal) ? std::cerr : std::cout;
    std::ostringstream oss;
    oss << "[" << levelStr << "] " << message;
    outStream << oss.str() << '\n'; // write to console
#else
    std::string timestamp = GetTimestamp();
    std::ofstream logFile(g_logFilepath, std::ios::app);

    std::string msg; // token
    std::string spacing = "";
    bool timestampAdded = false;
    std::istringstream iss(message);

    while (std::getline(iss, msg, '\n')) {
        if (msg.empty()) continue;

        if (!timestampAdded) {
            logFile << '[' << timestamp << ']'
                    << '[' << levelStr << "] "
                    << msg << '\n';
            timestampAdded = true;
            continue;
        }
        if (spacing.empty()) {
            // 3 => 2 for brackets + 1 for space
            spacing = std::string(timestamp.size() + 3, ' ');
        }
        logFile << spacing << msg << '\n';
    }
#endif
}

std::string Log::GetLevelString(Level level) {
    switch (level) {
    case Level::Debug:
        return "DEBUG";
    case Level::Info:
        return "INFO";
    case Level::Warning:
        return "WARNING";
    case Level::Error:
        return "ERROR";
    case Level::Fatal:
        return "FATAL";
    default:
        return "UNKNOWN";
    }
}

std::string Log::GetTimestamp() {
	std::time_t now = std::time(nullptr);
	std::tm localTime{};

#if defined(_WIN32) || defined(_WIN64)
	// Windows: secure version
	localtime_s(&localTime, &now);
#else
	// POSIX: thread-safe version
	localtime_r(&now, &localTime);
#endif

	std::ostringstream oss;
	oss << std::put_time(&localTime, "%d-%m-%Y %H:%M:%S");
	return oss.str();
}

void Log::detail::LogWithContextImpl(
    const char *file, int line, const char *func,
    Level level, const std::string &message
) {
    std::filesystem::path p(file);
    std::string filename = p.filename().string();
    std::ostringstream oss;

    // [test.cpp:line][func] message
    oss << '[' << filename << ':' << line << ']'
        << '[' << func << "] " << message;
    Msg(level, oss.str());
}

std::string Log::WstrToUtf8(const std::wstring &wstr) {
	std::string utf8Str = {};

	// NOTE: deprecated in C++17 but still available
	if (!wstr.empty()) {
		std::wstring_convert<std::codecvt_utf8<wchar_t>> conv;
		utf8Str = conv.to_bytes(wstr);
	}

	return utf8Str;
}
