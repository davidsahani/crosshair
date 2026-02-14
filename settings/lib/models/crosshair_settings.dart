import 'package:flutter/material.dart';

class CrosshairSettings {
  final int posX;
  final int posY;
  final double size;
  final Color color;
  final String path;

  const CrosshairSettings({
    this.posX = -1,
    this.posY = -1,
    this.size = 30.0,
    this.color = invalidColor,
    this.path = '',
  });

  static const Color invalidColor = Color(0x00000000);

  CrosshairSettings copyWith({
    int? posX,
    int? posY,
    double? size,
    Color? color,
    String? path,
  }) {
    return CrosshairSettings(
      path: path ?? this.path,
      size: size ?? this.size,
      color: color ?? this.color,
      posX: posX ?? this.posX,
      posY: posY ?? this.posY,
    );
  }
}
