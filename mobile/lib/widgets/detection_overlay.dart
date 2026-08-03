import 'package:flutter/material.dart';
import '../domain/visual_detection.dart';

class DetectionOverlay extends StatelessWidget {
  final List<VisualDetection> detections;

  const DetectionOverlay({super.key, required this.detections});

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(
          painter: _DetectionPainter(detections),
          size: Size.infinite,
        ),
      );
}

class _DetectionPainter extends CustomPainter {
  final List<VisualDetection> detections;

  _DetectionPainter(this.detections);

  @override
  void paint(Canvas canvas, Size size) {
    final boxPaint = Paint()
      ..color = const Color(0xFFFFEB3B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    final labelBackground = Paint()..color = const Color(0xE6000000);

    for (final detection in detections) {
      if (detection.normalizedBox.isEmpty) continue;
      final normalized = detection.normalizedBox;
      final rect = Rect.fromLTWH(
        normalized.left * size.width,
        normalized.top * size.height,
        normalized.width * size.width,
        normalized.height * size.height,
      ).intersect(Offset.zero & size);
      if (rect.isEmpty) continue;
      canvas.drawRect(rect, boxPaint);

      final label = detection.label;
      final textPainter = TextPainter(
        text: TextSpan(
          text: label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: size.width - 12);
      final labelWidth = textPainter.width + 16;
      final labelHeight = textPainter.height + 10;
      final left = rect.left.clamp(0.0, size.width - labelWidth);
      var top = rect.bottom + 2;
      if (top + labelHeight > size.height) top = rect.top - labelHeight - 2;
      final labelRect = Rect.fromLTWH(left, top, labelWidth, labelHeight);
      canvas.drawRRect(
        RRect.fromRectAndRadius(labelRect, const Radius.circular(4)),
        labelBackground,
      );
      textPainter.paint(canvas, Offset(left + 8, top + 5));
    }
  }

  @override
  bool shouldRepaint(covariant _DetectionPainter oldDelegate) =>
      oldDelegate.detections != detections;
}
