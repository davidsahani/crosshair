import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/crosshair_settings.dart';
import '../services/ipc_service.dart';
import '../services/ini_service.dart';

final ipcServiceProvider = Provider<IpcService>((ref) {
  final service = IpcService();
  ref.onDispose(service.dispose);
  return service;
});

final settingsIniServiceProvider = Provider<IniService>((ref) {
  return IniService();
});

final processRunningProvider = NotifierProvider<ProcessRunningNotifier, bool>(
  ProcessRunningNotifier.new,
);

final processSuspendedProvider =
    NotifierProvider<ProcessSuspendedNotifier, bool>(
      ProcessSuspendedNotifier.new,
    );

class ProcessSuspendedNotifier extends Notifier<bool> {
  @override
  bool build() {
    final ipc = ref.watch(ipcServiceProvider);

    final subscription = ipc.suspendedState.listen((suspended) {
      state = suspended;
    });
    ref.onDispose(subscription.cancel);

    return ipc.isSuspended;
  }
}

class ProcessRunningNotifier extends Notifier<bool> {
  @override
  bool build() {
    final ipc = ref.watch(ipcServiceProvider);

    final subscription = ipc.processState.listen((running) {
      state = running;
    });
    ref.onDispose(subscription.cancel);

    return ipc.isProcessRunning;
  }

  void update(bool value) {
    state = value;
  }

  Future<void> toggle() async {
    final ipc = ref.read(ipcServiceProvider);
    if (ipc.isProcessRunning) {
      ipc.stopProcess();
      // State updated via stream
    } else {
      await ipc.startProcess();
      // State updated via stream
    }
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, CrosshairSettings>(
  SettingsNotifier.new,
);

class SettingsNotifier extends Notifier<CrosshairSettings> {
  late IpcService _ipcService;
  late IniService _iniService;

  @override
  CrosshairSettings build() {
    _ipcService = ref.watch(ipcServiceProvider);
    _iniService = ref.watch(settingsIniServiceProvider);
    return _iniService.load();
  }

  void updatePosition(int x, int y) {
    _ipcService.sendPosition(x, y);
    state = state.copyWith(posX: x, posY: y);
    _iniService.save(state);
  }

  void updateSize(double size) {
    _ipcService.sendSize(size.toInt());
    state = state.copyWith(size: size);
    _iniService.save(state);
  }

  void updateColor(Color color) {
    _ipcService.sendColor(color.toARGB32());
    state = state.copyWith(color: color);
    _iniService.save(state);
  }

  void updateCrosshair(String path) {
    _ipcService.sendCrosshairPath(path);
    state = state.copyWith(path: path);
    _iniService.save(state);
  }
}
