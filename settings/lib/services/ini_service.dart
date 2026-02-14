import 'dart:io';
import 'package:flutter/material.dart';
import 'package:ini/ini.dart';
import 'package:path/path.dart' as p;
import '../models/crosshair_settings.dart';

/// Reads and writes the settings.ini file next to the running executable.
class IniService {
  static const _section = 'crosshair';
  late final String _iniPath;

  IniService() {
    final exeDir = p.dirname(Platform.resolvedExecutable);
    _iniPath = p.join(exeDir, 'settings.ini');
  }

  /// Load settings from settings.ini. Returns defaults if file is missing.
  CrosshairSettings load() {
    final file = File(_iniPath);
    if (!file.existsSync()) return const CrosshairSettings();

    final config = Config.fromStrings(file.readAsLinesSync());

    return const CrosshairSettings().copyWith(
      posX: int.tryParse(config.get(_section, 'pos_x') ?? ''),
      posY: int.tryParse(config.get(_section, 'pos_y') ?? ''),
      size: double.tryParse(config.get(_section, 'size') ?? ''),
      path: config.get(_section, 'path'),
      color: _parseColor(config.get(_section, 'color')),
    );
  }

  Color? _parseColor(String? colorStr) {
    if (colorStr == null) return null;
    if (colorStr.toLowerCase().startsWith('0x')) {
      final parsed = int.tryParse(colorStr.substring(2), radix: 16);
      if (parsed != null) return Color(parsed);
    } else if (colorStr.startsWith('#')) {
      final parsed = int.tryParse(colorStr.substring(1), radix: 16);
      if (parsed != null) return Color(parsed);
    } else {
      final parsed = int.tryParse(colorStr);
      if (parsed != null) return Color(parsed);
    }
    return null;
  }

  /// Save current settings to settings.ini.
  void save(CrosshairSettings settings) {
    final config = Config();
    config.addSection(_section);
    config.set(_section, 'pos_x', settings.posX.toString());
    config.set(_section, 'pos_y', settings.posY.toString());
    config.set(_section, 'size', settings.size.toInt().toString());
    if (settings.color != CrosshairSettings.invalidColor) {
      config.set(
        _section,
        'color',
        '0x${settings.color.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}',
      );
    }
    final exeDir = p.dirname(Platform.resolvedExecutable);
    String pathToSave = settings.path;
    if (pathToSave.isNotEmpty && p.isWithin(exeDir, pathToSave)) {
      pathToSave = p.relative(pathToSave, from: exeDir);
    }
    config.set(_section, 'path', pathToSave);

    File(_iniPath).writeAsStringSync(config.toString());
  }
}
