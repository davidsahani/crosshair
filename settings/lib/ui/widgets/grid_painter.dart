import 'package:flutter/material.dart';

class GridPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white10
      ..strokeWidth = 1.0;

    final axisPaint = Paint()
      ..color = Colors.white24
      ..strokeWidth = 2.0;

    // Draw grid lines
    const int divisions = 8;
    for (int i = 1; i < divisions; i++) {
      double x = size.width * (i / divisions);
      double y = size.height * (i / divisions);

      // Vertical lines
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
      // Horizontal lines
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }

    // Draw axes (center lines)
    canvas.drawLine(
      Offset(size.width / 2, 0),
      Offset(size.width / 2, size.height),
      axisPaint,
    );
    canvas.drawLine(
      Offset(0, size.height / 2),
      Offset(size.width, size.height / 2),
      axisPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
