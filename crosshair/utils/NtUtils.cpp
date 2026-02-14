#include "NtUtils.hpp"
#include <format>
#include <vector>
#include <memory>

#define WIN32_LEAN_AND_MEAN
#include <Windows.h>
#include <winternl.h>

// Only need these two from ntstatus.h — can't include the full header
// because NtUtils.hpp already pulled in Windows.h (which defines a
// conflicting subset of NTSTATUS codes).
#ifndef STATUS_SUCCESS
#define STATUS_SUCCESS ((NTSTATUS)0x00000000L)
#endif
#ifndef STATUS_INFO_LENGTH_MISMATCH
#define STATUS_INFO_LENGTH_MISMATCH ((NTSTATUS)0xC0000004L)
#endif

#include "WinError.hpp"

NtUtils::NtUtils() {
	m_hNtDll = GetModuleHandleW(L"ntdll.dll");
}

NtUtils &NtUtils::Instance() {
	static NtUtils instance;
	return instance;
}

Result<bool, Error> NtUtils::IsProcessSuspended(DWORD pid) {
	HMODULE hNtDll = Instance().m_hNtDll;

	if (!hNtDll) {
		return Error("Failed to get module handle for ntdll.dll");
	}

	// Resolve NtQuerySystemInformation
	using NtQuerySystemInformationFn = NTSTATUS(NTAPI*)(
		ULONG SystemInformationClass,
		PVOID SystemInformation,
		ULONG SystemInformationLength,
		PULONG ReturnLength
	);

	auto NtQuerySystemInformation = reinterpret_cast<NtQuerySystemInformationFn>(
		GetProcAddress(hNtDll, "NtQuerySystemInformation")
	);

	if (!NtQuerySystemInformation) {
		return Error("Failed to resolve NtQuerySystemInformation");
	}

	constexpr ULONG SystemProcessInformation = 5;
	constexpr ULONG StateWaiting = 5;
	constexpr ULONG ReasonSuspended = 5;

	// Query system process information with dynamic buffer sizing
	ULONG bufferSize = 1024 * 1024; // Start with 1 MB
	auto buffer = std::make_unique<BYTE[]>(bufferSize);

	ULONG returnLength = 0;
	NTSTATUS status = NtQuerySystemInformation(
		SystemProcessInformation, buffer.get(), bufferSize, &returnLength
	);

	if (status == STATUS_INFO_LENGTH_MISMATCH) {
		bufferSize = returnLength;
		buffer = std::make_unique<BYTE[]>(bufferSize);
		status = NtQuerySystemInformation(
			SystemProcessInformation, buffer.get(), bufferSize, &returnLength
		);
	}

	if (status != STATUS_SUCCESS) {
		return Error(std::format(
			"NtQuerySystemInformation failed with status 0x{:08X}", static_cast<unsigned long>(status)
		));
	}

	// Walk the process list to find our target PID
	auto* procInfo = reinterpret_cast<SYSTEM_PROCESS_INFORMATION*>(buffer.get());

	while (true) {
		if (reinterpret_cast<ULONG_PTR>(procInfo->UniqueProcessId) == static_cast<ULONG_PTR>(pid)) {
			ULONG threadCount = procInfo->NumberOfThreads;
			if (threadCount == 0) return false;

			// Thread array follows immediately after the SYSTEM_PROCESS_INFORMATION header
			auto* threads = reinterpret_cast<SYSTEM_THREAD_INFORMATION*>(
				reinterpret_cast<BYTE*>(procInfo) + sizeof(SYSTEM_PROCESS_INFORMATION)
			);

			for (ULONG i = 0; i < threadCount; ++i) {
				if (threads[i].ThreadState != StateWaiting ||
					threads[i].WaitReason != ReasonSuspended) {
					return false;
				}
			}
			return true;
		}

		if (procInfo->NextEntryOffset == 0) break;
		procInfo = reinterpret_cast<SYSTEM_PROCESS_INFORMATION*>(
			reinterpret_cast<BYTE*>(procInfo) + procInfo->NextEntryOffset
		);
	}

	return Error(std::format("Process with PID {} not found", pid));
}

Result<bool, Error> NtUtils::SuspendProcess(DWORD pid) {
	HMODULE hNtDll = Instance().m_hNtDll;
	if (!hNtDll) {
		return Error("Failed to get module handle for ntdll.dll");
	}

	using NtSuspendProcessFn = NTSTATUS(NTAPI*)(HANDLE ProcessHandle);
	auto NtSuspendProcessPtr = reinterpret_cast<NtSuspendProcessFn>(
		GetProcAddress(hNtDll, "NtSuspendProcess")
	);

	if (!NtSuspendProcessPtr) {
		return Error("Failed to resolve NtSuspendProcess");
	}

	HANDLE hProcess = OpenProcess(PROCESS_SUSPEND_RESUME, FALSE, pid);
	if (!hProcess) {
		return WinErr(GetLastError(), std::format("Failed to open process {}", pid));
	}

	NTSTATUS status = NtSuspendProcessPtr(hProcess);
	CloseHandle(hProcess);

	if (status != STATUS_SUCCESS) {
		return Error(std::format(
			"NtSuspendProcess failed with status 0x{:08X}", static_cast<unsigned long>(status)
		));
	}

	return true;
}

Result<bool, Error> NtUtils::ResumeProcess(DWORD pid) {
	HMODULE hNtDll = Instance().m_hNtDll;
	if (!hNtDll) {
		return Error("Failed to get module handle for ntdll.dll");
	}

	using NtResumeProcessFn = NTSTATUS(NTAPI*)(HANDLE ProcessHandle);
	auto NtResumeProcessPtr = reinterpret_cast<NtResumeProcessFn>(
		GetProcAddress(hNtDll, "NtResumeProcess")
	);

	if (!NtResumeProcessPtr) {
		return Error("Failed to resolve NtResumeProcess");
	}

	HANDLE hProcess = OpenProcess(PROCESS_SUSPEND_RESUME, FALSE, pid);
	if (!hProcess) {
		return WinErr(GetLastError(), std::format("Failed to open process {}", pid));
	}

	NTSTATUS status = NtResumeProcessPtr(hProcess);
	CloseHandle(hProcess);

	if (status != STATUS_SUCCESS) {
		return Error(std::format(
			"NtResumeProcess failed with status 0x{:08X}", static_cast<unsigned long>(status)
		));
	}

	return true;
}
