enum CameraMode { describe, readText, detectObjects, askAi }

extension CameraModeLabel on CameraMode {
  String get label => switch (this) {
        CameraMode.describe => 'Describe surroundings',
        CameraMode.readText => 'Read text',
        CameraMode.detectObjects => 'Detect objects',
        CameraMode.askAi => 'Ask AI',
      };
}
