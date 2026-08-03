import 'dart:io';
import 'dart:ui' as ui;
import 'package:camera/camera.dart';
import 'package:google_mlkit_object_detection/google_mlkit_object_detection.dart';

class DetectedObjectInfo {
  final String label;
  final double confidence;
  final String direction;
  final ui.Rect normalizedBox;
  final int? trackingId;
  DetectedObjectInfo(
      this.label, this.confidence, this.direction, this.normalizedBox,
      {this.trackingId});
}

class ObjectDetectionService {
  final ObjectDetector _detector = ObjectDetector(
      options: ObjectDetectorOptions(
          mode: DetectionMode.single,
          classifyObjects: true,
          multipleObjects: true));
  final ObjectDetector _streamDetector = ObjectDetector(
      options: ObjectDetectorOptions(
          mode: DetectionMode.stream,
          classifyObjects: false,
          multipleObjects: true));
  final Map<String, DateTime> _announced = {};

  Future<List<DetectedObjectInfo>> detect(
      String path, int cooldownSeconds) async {
    final objects = await _detector.processImage(InputImage.fromFilePath(path));
    final codec =
        await ui.instantiateImageCodec(await File(path).readAsBytes());
    final frame = await codec.getNextFrame();
    final imageWidth = frame.image.width.toDouble();
    final imageHeight = frame.image.height.toDouble();
    frame.image.dispose();
    codec.dispose();
    final now = DateTime.now();
    final output = <DetectedObjectInfo>[];
    for (final object in objects) {
      final label = object.labels.isEmpty
          ? 'object'
          : object.labels.first.text.toLowerCase();
      final confidence =
          object.labels.isEmpty ? 0.0 : object.labels.first.confidence;
      final center = object.boundingBox.center.dx;
      final direction = center < imageWidth / 3
          ? 'left'
          : center > imageWidth * 2 / 3
              ? 'right'
              : 'center';
      final key = '$label:$direction';
      if (_announced[key] == null ||
          now.difference(_announced[key]!).inSeconds >= cooldownSeconds) {
        final bounds = object.boundingBox;
        output.add(DetectedObjectInfo(
          label,
          confidence,
          direction,
          ui.Rect.fromLTWH(
            (bounds.left / imageWidth).clamp(0, 1),
            (bounds.top / imageHeight).clamp(0, 1),
            (bounds.width / imageWidth).clamp(0, 1),
            (bounds.height / imageHeight).clamp(0, 1),
          ),
          trackingId: object.trackingId,
        ));
        _announced[key] = now;
      }
    }
    return output;
  }

  Future<List<DetectedObjectInfo>> detectFrame(
      CameraImage image, int sensorOrientation) async {
    if (image.planes.length != 1) return const [];
    final rotation = InputImageRotationValue.fromRawValue(sensorOrientation);
    final format = InputImageFormatValue.fromRawValue(image.format.raw);
    if (rotation == null || format == null) return const [];
    final input = InputImage.fromBytes(
      bytes: image.planes.first.bytes,
      metadata: InputImageMetadata(
        size: ui.Size(image.width.toDouble(), image.height.toDouble()),
        rotation: rotation,
        format: format,
        bytesPerRow: image.planes.first.bytesPerRow,
      ),
    );
    final objects = await _streamDetector.processImage(input);
    final rotated = rotation == InputImageRotation.rotation90deg ||
        rotation == InputImageRotation.rotation270deg;
    final width = (rotated ? image.height : image.width).toDouble();
    final height = (rotated ? image.width : image.height).toDouble();
    return objects.map((object) {
      final bounds = object.boundingBox;
      final center = bounds.center.dx;
      final direction = center < width / 3
          ? 'left'
          : center > width * 2 / 3
              ? 'right'
              : 'center';
      return DetectedObjectInfo(
        'analyzing',
        0,
        direction,
        ui.Rect.fromLTWH(
          (bounds.left / width).clamp(0, 1),
          (bounds.top / height).clamp(0, 1),
          (bounds.width / width).clamp(0, 1),
          (bounds.height / height).clamp(0, 1),
        ),
        trackingId: object.trackingId,
      );
    }).toList();
  }

  Future<void> dispose() async {
    await _detector.close();
    await _streamDetector.close();
  }
}
