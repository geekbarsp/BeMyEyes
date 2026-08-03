import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../domain/camera_mode.dart';
import '../providers/app_provider.dart';
import '../services/speech_service.dart';
import '../widgets/accessible_action_button.dart';
import 'camera_screen.dart';
import 'emergency_screen.dart';

class HomeScreen extends StatelessWidget {
  final ValueChanged<int> onOpenTab;
  const HomeScreen({super.key, required this.onOpenTab});

  void _open(BuildContext context, CameraMode mode) =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => CameraScreen(initialMode: mode, standalone: true)));

  Future<void> _voiceCommand(BuildContext context) async {
    final app = context.read<AppProvider>();
    await app.speak('Listening for a command.');
    final command =
        (await SpeechService().listen(localeId: app.settings.language))
            ?.toLowerCase();
    if (!context.mounted || command == null) {
      await app.speak('I did not hear a command.');
      return;
    }
    if (command.contains('describe') || command.contains('what is in front')) {
      _open(context, CameraMode.describe);
    } else if (command.contains('read')) {
      _open(context, CameraMode.readText);
    } else if (command.contains('detect') || command.contains('continuous')) {
      _open(context, CameraMode.detectObjects);
    } else if (command.contains('ask')) {
      _open(context, CameraMode.askAi);
    } else if (command.contains('repeat')) {
      await app.tts.repeat();
    } else if (command.contains('stop speaking')) {
      await app.tts.stop();
    } else if (command.contains('setting')) {
      onOpenTab(3);
    } else if (command.contains('emergency') || command.contains('call')) {
      Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => const EmergencyScreen()));
    } else {
      await app.speak(
          'Command not recognized. Try describe, read, detect, ask, repeat, settings, or emergency.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Eyes4Me'), actions: [
        IconButton(
            tooltip: 'Open settings',
            onPressed: () => onOpenTab(3),
            icon: const Icon(Icons.settings))
      ]),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text('How can I help?',
            style: Theme.of(context).textTheme.headlineMedium,
            semanticsLabel: 'Eyes4Me. How can I help?'),
        const SizedBox(height: 16),
        AccessibleActionButton(
            label: 'Describe Surroundings',
            hint: 'Opens the rear camera and describes the scene',
            icon: Icons.visibility,
            onPressed: () => _open(context, CameraMode.describe)),
        const SizedBox(height: 12),
        AccessibleActionButton(
            label: 'Read Text',
            hint: 'Reads printed text using on-device recognition',
            icon: Icons.document_scanner,
            onPressed: () => _open(context, CameraMode.readText)),
        const SizedBox(height: 12),
        AccessibleActionButton(
            label: 'Detect Objects',
            hint: 'Identifies common objects with announcement cooldown',
            icon: Icons.center_focus_strong,
            onPressed: () => _open(context, CameraMode.detectObjects)),
        const SizedBox(height: 12),
        AccessibleActionButton(
            label: 'Ask AI',
            hint: 'Listen for a question and analyze the camera view',
            icon: Icons.question_answer,
            onPressed: () => _open(context, CameraMode.askAi)),
        const SizedBox(height: 12),
        AccessibleActionButton(
            label: 'Voice Command',
            hint: 'Press once to speak a command',
            icon: Icons.mic,
            onPressed: () => _voiceCommand(context)),
        const SizedBox(height: 12),
        AccessibleActionButton(
            label: 'Repeat Last Response',
            hint: 'Speaks the last response again',
            icon: Icons.replay,
            onPressed: app.tts.lastSpoken.isEmpty ? null : app.tts.repeat),
        const SizedBox(height: 12),
        AccessibleActionButton(
            label: 'Emergency Contact',
            hint: 'Long press to begin confirmed emergency assistance',
            icon: Icons.sos,
            color: Colors.red.shade700,
            onLongPress: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const EmergencyScreen()))),
      ]),
    );
  }
}
