import 'dart:ui';

class VisualDetection {
  final String label;
  final double confidence;
  final String direction;
  final Rect normalizedBox;
  final int? trackingId;

  const VisualDetection({
    required this.label,
    required this.confidence,
    required this.direction,
    required this.normalizedBox,
    this.trackingId,
  });

  factory VisualDetection.fromJson(Map<String, dynamic> json) {
    final values = (json['box'] as List?)
            ?.map((value) => (value as num).toDouble())
            .toList() ??
        const <double>[];
    final box = values.length == 4
        ? Rect.fromLTWH(values[0], values[1], values[2], values[3])
        : Rect.zero;
    return VisualDetection(
      label: (json['label'] ?? 'object').toString(),
      confidence: (json['confidence'] as num?)?.toDouble() ?? 0,
      direction: (json['direction'] ?? 'center').toString(),
      normalizedBox: box,
      trackingId: json['tracking_id'] as int?,
    );
  }
}
