import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../providers/app_provider.dart';
import '../services/gemini_service.dart';
import 'camera_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  bool ready = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _prepareVoiceCamera());
  }

  Future<void> _prepareVoiceCamera() async {
    final app = context.read<AppProvider>();
    if (!app.settings.privacyAcknowledged && mounted) {
      await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
                title: const Text('Privacy and safety'),
                content: const Text(
                    'While the camera screen is open, Eyes4Me listens for the wake word Yuji. For accurate visual analysis, temporary camera images are sent securely to Google Gemini using mobile internet and are deleted from this phone after processing. Wake word, text recognition, tracking, and speech run on this phone. Eyes4Me can miss hazards; continue using your mobility aid.'),
                actions: [
                  FilledButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      child: const Text('I understand'))
                ],
              ));
      await app
          .updateSettings(app.settings.copyWith(privacyAcknowledged: true));
    }
    // Build the camera before opening the cloud setup dialog. Keeping the
    // underlying widget tree stable prevents inherited widgets from being
    // unmounted while Android switches to/from Google AI Studio.
    if (mounted) setState(() => ready = true);
    await Future<void>.delayed(Duration.zero);
    if (!await GeminiService().isConfigured && mounted) {
      await _configureGemini();
    }
  }

  Future<void> _configureGemini() async {
    final controller = TextEditingController();
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Enable independent AI'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text(
                'Eyes4Me needs a Gemini API key to analyze images using phone internet without a PC. Tap Get key, create one in Google AI Studio, then paste it below.'),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Gemini API key',
                helperText: 'Saved in Android encrypted storage.',
              ),
            ),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => launchUrl(
              Uri.parse('https://aistudio.google.com/apikey'),
              mode: LaunchMode.externalApplication,
            ),
            child: const Text('Get key'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Later'),
          ),
          FilledButton(
            onPressed: () async {
              if (controller.text.trim().isEmpty) return;
              await GeminiService().saveApiKey(controller.text);
              if (dialogContext.mounted) Navigator.pop(dialogContext);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!ready) {
      return const Scaffold(
          body: Center(
              child: CircularProgressIndicator(
                  semanticsLabel: 'Starting Eyes4Me')));
    }
    return const CameraScreen(voiceFirst: true);
  }
}
