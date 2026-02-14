#pragma once

#include <string>
#include <Windows.h>

#include "Result.hpp"
#include "Error.hpp"

class NtUtils {
public:
    /**
     * @brief Check if the specified process is suspended.
     */
    static Result<bool, Error> IsProcessSuspended(DWORD pid);

    /**
     * @brief Suspend the specified process.
     */
    static Result<bool, Error> SuspendProcess(DWORD pid);

    /**
     * @brief Resume the specified process.
     */
    static Result<bool, Error> ResumeProcess(DWORD pid);

private:
    NtUtils();
    ~NtUtils() = default;
    static NtUtils& Instance();

    HMODULE m_hNtDll; /* Handle to the ntdll.dll module */
};
