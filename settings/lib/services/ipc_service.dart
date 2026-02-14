import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'package:ffi/ffi.dart';
import 'package:win32/win32.dart';
import '../utils/nt_utils.dart';

// Message constants — must match crosshair C++ app
const int WM_USER_SET_POSITION = WM_APP + 100;
const int WM_USER_SET_SIZE = WM_APP + 101;
const int WM_USER_SET_COLOR = WM_APP + 102;

// WM_COPYDATA identifier for crosshair path
const int kCopyDataCrosshairPath = 1;

// WM_COPYDATA is 0x004A
const int wmCopyData = 0x004A;

// Native COPYDATASTRUCT layout
final class COPYDATASTRUCT extends Struct {
  @UintPtr()
  external int dwData;

  @Uint32()
  external int cbData;

  external Pointer<Void> lpData;
}

// Native bindings are in utils/nt_utils.dart

final kernel32 = DynamicLibrary.open('kernel32.dll');

class IpcService {
  int _targetHwnd = 0;
  final StreamController<bool> _processStateController =
      StreamController<bool>.broadcast();
  Stream<bool> get processState => _processStateController.stream;

  Timer? _monitorTimer;
  int _processHandle = 0;

  void dispose() {
    _suspendTimer?.cancel();
    _monitorTimer?.cancel();
    if (_processHandle != 0) {
      CloseHandle(_processHandle);
      _processHandle = 0;
    }
    _suspendProcess();
    _processStateController.close();
    _suspendedStateController.close();
  }

  void _startMonitoring(int handle) {
    if (_processHandle != 0) {
      CloseHandle(_processHandle);
    }

    _processHandle = handle;

    _monitorTimer?.cancel();
    _monitorTimer = Timer.periodic(const Duration(milliseconds: 600), (timer) {
      if (_processHandle == 0) {
        timer.cancel();
        return;
      }

      final result = WaitForSingleObject(_processHandle, 0);
      if (result == WAIT_OBJECT_0) {
        // Process has exited
        _processStateController.add(false);
        timer.cancel();
        CloseHandle(_processHandle);
        _processHandle = 0;
      }
    });

    _processStateController.add(true);
  }

  void _attachToProcess(int processId) {
    // SYNCHRONIZE (0x00100000) is required for WaitForSingleObject
    // PROCESS_SUSPEND_RESUME (0x0800) for suspend/resume
    // PROCESS_TERMINATE (0x0001) for termination if needed
    const int SYNCHRONIZE = 0x00100000;
    // PROCESS_SUSPEND_RESUME is defined in package:win32
    final handle = OpenProcess(
      SYNCHRONIZE | PROCESS_SUSPEND_RESUME,
      FALSE,
      processId,
    );

    if (handle != 0) {
      _startMonitoring(handle);
    }

    _isSuspended = NtUtils.isProcessSuspended(processId);
    _suspendedStateController.add(_isSuspended);
  }

  bool findTargetWindow() {
    final className = 'CrosshairWindowClass'.toNativeUtf16();
    final windowName = 'CrosshairWindow'.toNativeUtf16();

    _targetHwnd = FindWindow(className, windowName);
    if (_targetHwnd == 0) {
      _targetHwnd = FindWindow(nullptr, windowName);
    }

    free(className);
    free(windowName);

    if (_targetHwnd != 0) {
      final pid = calloc<Uint32>();
      GetWindowThreadProcessId(_targetHwnd, pid);
      _attachToProcess(pid.value);
      free(pid);
    }

    return _targetHwnd != 0;
  }

  void _ensureWindow() {
    if (_targetHwnd == 0 || IsWindow(_targetHwnd) == 0) {
      findTargetWindow();
    }
  }

  final StreamController<bool> _suspendedStateController =
      StreamController<bool>.broadcast();
  Stream<bool> get suspendedState => _suspendedStateController.stream;

  bool get isSuspended => _isSuspended;

  Timer? _suspendTimer;
  bool _isSuspended = false;

  void _startSuspensionTimer() {
    // Cancel existing timer
    _suspendTimer?.cancel();
    // Start new timer
    _suspendTimer = Timer(const Duration(seconds: 1), _suspendProcess);
  }

  /// Resets the suspend timer. Resumes process if currently suspended.
  void _resetSuspendTimer() {
    _ensureWindow();
    if (_targetHwnd == 0) return;

    // Always resume
    _resumeProcess();
    // Start timer
    _startSuspensionTimer();
  }

  void _suspendProcess() {
    if (_targetHwnd == 0 || _isSuspended) return;

    final pid = calloc<Uint32>();
    GetWindowThreadProcessId(_targetHwnd, pid);

    if (NtUtils.suspendProcess(pid.value)) {
      _isSuspended = true;
      _suspendedStateController.add(true);
    }

    free(pid);
  }

  void _resumeProcess() {
    if (_targetHwnd == 0) return;

    final pid = calloc<Uint32>();
    GetWindowThreadProcessId(_targetHwnd, pid);

    if (NtUtils.resumeProcess(pid.value)) {
      _isSuspended = false;
      _suspendedStateController.add(false);
    }

    free(pid);
  }

  /// Send position update via WM_USER_SET_POSITION (wParam=x, lParam=y)
  bool sendPosition(int x, int y) {
    _resetSuspendTimer();
    if (_targetHwnd == 0) return false;
    PostMessage(_targetHwnd, WM_USER_SET_POSITION, x, y);
    return true;
  }

  /// Send size update via WM_USER_SET_SIZE (wParam=size)
  bool sendSize(int size) {
    _resetSuspendTimer();
    if (_targetHwnd == 0) return false;
    PostMessage(_targetHwnd, WM_USER_SET_SIZE, size, 0);
    return true;
  }

  /// Send color update via WM_USER_SET_COLOR (wParam=ARGB packed uint32)
  bool sendColor(int argb) {
    _resetSuspendTimer();
    if (_targetHwnd == 0) return false;
    PostMessage(_targetHwnd, WM_USER_SET_COLOR, argb, 0);
    return true;
  }

  /// Send crosshair path via WM_COPYDATA (synchronous)
  bool sendCrosshairPath(String path) {
    _resetSuspendTimer();
    if (_targetHwnd == 0) return false;

    final pathUtf8 = path.toNativeUtf8();
    final pathLen = utf8.encode(path).length;

    final cds = calloc<COPYDATASTRUCT>();
    cds.ref.dwData = kCopyDataCrosshairPath;
    cds.ref.cbData = pathLen + 1; // include null terminator
    cds.ref.lpData = pathUtf8.cast<Void>();

    SendMessage(_targetHwnd, wmCopyData, 0, cds.address);

    free(cds);
    free(pathUtf8);
    return true;
  }

  bool get isProcessRunning {
    // If we have a monitored handle, check it first
    if (_processHandle != 0) {
      if (WaitForSingleObject(_processHandle, 0) == WAIT_TIMEOUT) {
        return true;
      }
    }
    return findTargetWindow();
  }

  Future<void> startProcess() async {
    if (isProcessRunning) return;
    // Assume crosshair.exe is in the same folder as executable
    final exePath = Platform.resolvedExecutable;
    final dir = File(exePath).parent.path;

    final process = await Process.start(
      '$dir\\crosshair.exe',
      [],
      workingDirectory: dir,
      runInShell: false,
    );

    // Attach to process and start suspension timer
    _attachToProcess(process.pid);
    Future.delayed(const Duration(milliseconds: 1500), () {
      _isSuspended = NtUtils.isProcessSuspended(process.pid);
      _suspendedStateController.add(_isSuspended);
      if (!_isSuspended) _startSuspensionTimer();
    });
  }

  bool stopProcess() {
    _ensureWindow();
    _suspendTimer?.cancel(); // Cancel timer on stop
    _resumeProcess();
    if (_targetHwnd != 0) {
      PostMessage(_targetHwnd, WM_CLOSE, 0, 0);
      _targetHwnd = 0;
      return true;
    }
    return false;
  }
}
