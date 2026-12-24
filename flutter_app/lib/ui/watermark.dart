import 'package:flutter/material.dart';

class WatermarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final fontSize = size.height * 0.11;
    final tp = TextPainter(
      text: TextSpan(
        text: 'Training mode',
        style: TextStyle(
          color: const Color(0x2A50584E),
          fontSize: fontSize,
          fontStyle: FontStyle.italic,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final stepX = tp.width + fontSize * 1.6;
    final stepY = fontSize * 2.8;
    for (var y = fontSize * 0.5; y < size.height; y += stepY) {
      for (var x = -tp.width * 0.4; x < size.width; x += stepX) {
        tp.paint(canvas, Offset(x, y));
      }
    }
  }

  @override
  bool shouldRepaint(WatermarkPainter oldDelegate) => false;
}
