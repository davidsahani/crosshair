#pragma once
#include <string>
#include <format>

namespace Log {
    enum class Level {
        Debug,
        Info,
        Warning,
        Error,
        Fatal
    };

    void SetLogFile(const std::string &filepath);
    void Msg(Level level, const std::string &message);
    std::string GetLevelString(Level level);
    std::string GetTimestamp(); // Get local time stamp
    std::string WstrToUtf8(const std::wstring &wstr);

    template <typename... Args>
    void Debug(std::format_string<Args...> fmtStr, Args&&... args) {
    #ifndef NDEBUG
        Msg(Level::Debug, std::format(fmtStr, std::forward<Args>(args)...));
    #endif
    }

    template <typename... Args>
    void Info(std::format_string<Args...> fmtStr, Args&&... args) {
        Msg(Level::Info, std::format(fmtStr, std::forward<Args>(args)...));
    }

    template <typename... Args>
    void Warning(std::format_string<Args...> fmtStr, Args&&... args) {
        Msg(Level::Warning, std::format(fmtStr, std::forward<Args>(args)...));
    }

    template <typename... Args>
    void Error(std::format_string<Args...> fmtStr, Args&&... args) {
        Msg(Level::Error, std::format(fmtStr, std::forward<Args>(args)...));
    }

    template <typename... Args>
    void Fatal(std::format_string<Args...> fmtStr, Args&&... args) {
        Msg(Level::Fatal, std::format(fmtStr, std::forward<Args>(args)...));
    }
}

// Formatter for std::wstring
template <>
struct std::formatter<std::wstring, char> {
    constexpr auto parse(std::format_parse_context& ctx) { return ctx.begin(); }

    template <typename FormatContext>
    auto format(const std::wstring& wstr, FormatContext& ctx) const {
        std::string utf8Str = Log::WstrToUtf8(wstr);
        return std::format_to(ctx.out(), "{}", utf8Str);
    }
};

namespace Log::detail {
    void LogWithContextImpl(const char *file, int line, const char *func, Level level, const std::string &message);

    template <typename... Args>
    void LogWithContext(
        const char* file, int line, const char* func,
        Level level, std::format_string<Args...> fmtStr, Args&&... args
    ) {
        LogWithContextImpl(file, line, func, level, std::format(fmtStr, std::forward<Args>(args)...));
    }
} // namespace detail

#ifndef NDEBUG
    #define LOG_DEBUG(...) Log::detail::LogWithContext(__FILE__, __LINE__, __func__, Log::Level::Debug, ##__VA_ARGS__)
#else
    #define LOG_DEBUG(...) ((void)0)
#endif
#define LOG_INFO(...) Log::detail::LogWithContext(__FILE__, __LINE__, __func__, Log::Level::Info, ##__VA_ARGS__)
#define LOG_WARNING(...) Log::detail::LogWithContext(__FILE__, __LINE__, __func__, Log::Level::Warning, ##__VA_ARGS__)
#define LOG_ERROR(...) Log::detail::LogWithContext(__FILE__, __LINE__, __func__, Log::Level::Error, ##__VA_ARGS__)
#define LOG_FATAL(...) Log::detail::LogWithContext(__FILE__, __LINE__, __func__, Log::Level::Fatal, ##__VA_ARGS__)
