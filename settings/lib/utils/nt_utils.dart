import 'dart:ffi';
import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';

// Native bindings for process suspension
typedef NtSuspendProcessNative = Int32 Function(IntPtr processHandle);
typedef NtSuspendProcessDart = int Function(int processHandle);

typedef NtResumeProcessNative = Int32 Function(IntPtr processHandle);
typedef NtResumeProcessDart = int Function(int processHandle);

// NtQuerySystemInformation definitions
const int SystemProcessInformation = 5;
// Sign-extended from Int32 on 64-bit Dart
const int STATUS_INFO_LENGTH_MISMATCH = -1073741820; // 0xC0000004 as signed
const int STATUS_SUCCESS = 0x00000000;
const int StateWaiting = 5;
const int ReasonSuspended = 5;

final class UNICODE_STRING extends Struct {
  @Uint16()
  external int Length;
  @Uint16()
  external int MaximumLength;
  external Pointer<Uint16> Buffer;
}

final class SYSTEM_THREAD_INFORMATION extends Struct {
  @Int64()
  external int KernelTime;
  @Int64()
  external int UserTime;
  @Int64()
  external int CreateTime;

  @Uint32()
  external int WaitTime;

  external Pointer<Void> StartAddress;

  // ClientId
  @UintPtr() // ClientId.UniqueProcess
  external int UniqueProcess;
  @UintPtr() // ClientId.UniqueThread
  external int UniqueThread;

  @Int32()
  external int Priority;
  @Int32()
  external int BasePriority;
  @Uint32()
  external int ContextSwitches;
  @Uint32()
  external int ThreadState;
  @Uint32()
  external int WaitReason;
}

// Partial definition of SYSTEM_PROCESS_INFORMATION to access offsets
final class SYSTEM_PROCESS_INFORMATION_HEADER extends Struct {
  @Uint32()
  external int NextEntryOffset;
  @Uint32()
  external int NumberOfThreads;
  @Array(48)
  external Array<Uint8> Reserved1;
  external UNICODE_STRING ImageName;
  @Int32()
  external int BasePriority;
  @UintPtr()
  external int UniqueProcessId;
  external Pointer<Void> Reserved2;
  @Uint32()
  external int HandleCount;
  @Uint32()
  external int SessionId;
  @UintPtr()
  external int PageDirectoryBase;
  @UintPtr()
  external int PeakVirtualSize;
  @UintPtr()
  external int VirtualSize;
  @Uint32()
  external int Reserved4;
  @UintPtr()
  external int PeakWorkingSetSize;
  @UintPtr()
  external int WorkingSetSize;
  @UintPtr()
  external int QuotaPeakPagedPoolUsage;
  @UintPtr()
  external int QuotaPagedPoolUsage;
  @UintPtr()
  external int QuotaPeakNonPagedPoolUsage;
  @UintPtr()
  external int QuotaNonPagedPoolUsage;
  @UintPtr()
  external int PagefileUsage;
  @UintPtr()
  external int PeakPagefileUsage;
  @UintPtr()
  external int PrivatePageCount;
  @Int64()
  external int ReadOperationCount;
  @Int64()
  external int WriteOperationCount;
  @Int64()
  external int OtherOperationCount;
  @Int64()
  external int ReadTransferCount;
  @Int64()
  external int WriteTransferCount;
  @Int64()
  external int OtherTransferCount;
}

typedef NtQuerySystemInformationNative =
    Int32 Function(
      Uint32 SystemInformationClass,
      Pointer<Void> SystemInformation,
      Uint32 SystemInformationLength,
      Pointer<Uint32> ReturnLength,
    );
typedef NtQuerySystemInformationDart =
    int Function(
      int SystemInformationClass,
      Pointer<Void> SystemInformation,
      int SystemInformationLength,
      Pointer<Uint32> ReturnLength,
    );

class NtUtils {
  static final ntdll = DynamicLibrary.open('ntdll.dll');
  static final kernel32 = DynamicLibrary.open('kernel32.dll');

  static final NtSuspendProcess = ntdll
      .lookupFunction<NtSuspendProcessNative, NtSuspendProcessDart>(
        'NtSuspendProcess',
      );
  static final NtResumeProcess = ntdll
      .lookupFunction<NtResumeProcessNative, NtResumeProcessDart>(
        'NtResumeProcess',
      );

  static final NtQuerySystemInformation = ntdll
      .lookupFunction<
        NtQuerySystemInformationNative,
        NtQuerySystemInformationDart
      >('NtQuerySystemInformation');

  static bool suspendProcess(int pid) {
    if (pid == 0) return false;

    final processHandle = OpenProcess(PROCESS_SUSPEND_RESUME, FALSE, pid);

    bool success = false;
    if (processHandle != 0) {
      NtSuspendProcess(processHandle);
      CloseHandle(processHandle);
      success = true;
    }
    return success;
  }

  static bool resumeProcess(int pid) {
    if (pid == 0) return false;

    final processHandle = OpenProcess(PROCESS_SUSPEND_RESUME, FALSE, pid);

    bool success = false;
    if (processHandle != 0) {
      NtResumeProcess(processHandle);
      CloseHandle(processHandle);
      success = true;
    }
    return success;
  }

  static bool isProcessSuspended(int pid) {
    int bufferSize = 1024 * 1024; // Start with 1MB
    var buffer = calloc<Uint8>(bufferSize);

    try {
      final returnLength = calloc<Uint32>();
      int status = NtQuerySystemInformation(
        SystemProcessInformation,
        buffer.cast(),
        bufferSize,
        returnLength,
      );

      if (status == STATUS_INFO_LENGTH_MISMATCH) {
        bufferSize = returnLength.value;
        free(returnLength);
        free(buffer);
        buffer = calloc<Uint8>(bufferSize);
        final returnLengthRetry = calloc<Uint32>();

        status = NtQuerySystemInformation(
          SystemProcessInformation,
          buffer.cast(),
          bufferSize,
          returnLengthRetry,
        );
        free(returnLengthRetry);
      } else {
        free(returnLength);
      }

      if (status != STATUS_SUCCESS) {
        return false;
      }

      int offset = 0;
      final startAddress = buffer.address;

      while (true) {
        final procInfo = Pointer<SYSTEM_PROCESS_INFORMATION_HEADER>.fromAddress(
          startAddress + offset,
        );

        if (procInfo.ref.UniqueProcessId == pid) {
          // Found our process. Check threads.
          final threadsPtr = Pointer<SYSTEM_THREAD_INFORMATION>.fromAddress(
            startAddress + offset + sizeOf<SYSTEM_PROCESS_INFORMATION_HEADER>(),
          );

          final threadCount = procInfo.ref.NumberOfThreads;
          if (threadCount == 0) return false;

          bool allSuspended = true;
          for (int i = 0; i < threadCount; i++) {
            final thread = threadsPtr[i];
            if (thread.ThreadState != StateWaiting ||
                thread.WaitReason != ReasonSuspended) {
              allSuspended = false;
              break;
            }
          }
          return allSuspended;
        }

        if (procInfo.ref.NextEntryOffset == 0) break;
        offset += procInfo.ref.NextEntryOffset;
      }
    } finally {
      free(buffer);
    }

    return false;
  }
}
