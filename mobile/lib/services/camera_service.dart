import 'package:camera/camera.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';

class CameraService {
  CameraController? controller;
  void Function(CameraImage image)? _imageCallback;

  Future<CameraController> initialize() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) throw Exception('No camera is available.');
    final rearCameras =
        cameras.where((c) => c.lensDirection == CameraLensDirection.back);
    final rear = rearCameras.isNotEmpty ? rearCameras.first : cameras.first;
    controller = CameraController(rear, ResolutionPreset.medium,
        enableAudio: false, imageFormatGroup: ImageFormatGroup.nv21);
    await controller!.initialize();
    return controller!;
  }

  Future<String> capture({bool dataSaving = true}) async {
    final active = controller!;
    final wasStreaming = active.value.isStreamingImages;
    if (wasStreaming) await active.stopImageStream();
    try {
      final picture = await active.takePicture();
      final directory = await getTemporaryDirectory();
      final target =
          '${directory.path}/visionaid_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final output = await FlutterImageCompress.compressAndGetFile(
          picture.path, target,
          quality: dataSaving ? 68 : 85, minWidth: 1280);
      return output?.path ?? picture.path;
    } finally {
      final callback = _imageCallback;
      if (wasStreaming && callback != null && active.value.isInitialized) {
        await active.startImageStream(callback);
      }
    }
  }

  Future<void> startImageStream(
      void Function(CameraImage image) callback) async {
    _imageCallback = callback;
    final active = controller;
    if (active?.value.isInitialized == true &&
        active?.value.isStreamingImages != true) {
      await active!.startImageStream(callback);
    }
  }

  Future<void> stopImageStream() async {
    _imageCallback = null;
    final active = controller;
    if (active?.value.isStreamingImages == true) {
      await active!.stopImageStream();
    }
  }

  Future<void> dispose() async {
    _imageCallback = null;
    await controller?.dispose();
    controller = null;
  }
}
