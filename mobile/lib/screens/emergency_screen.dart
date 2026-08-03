import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:vibration/vibration.dart';
import '../providers/app_provider.dart';

class EmergencyScreen extends StatefulWidget {
  const EmergencyScreen({super.key});
  @override
  State<EmergencyScreen> createState() => _EmergencyScreenState();
}

class _EmergencyScreenState extends State<EmergencyScreen> {
  bool working = false;

  Future<bool> _voiceConfirm(AppProvider app) async {
    await app.speak('Say yes to open emergency options, or no to cancel.');
    final speech = SpeechToText();
    if (!await speech.initialize()) return false;
    String heard = '';
    await speech.listen(
      onResult: (r) => heard = r.recognizedWords.toLowerCase(),
      listenOptions: SpeechListenOptions(listenFor: const Duration(seconds: 5)),
    );
    await Future<void>.delayed(const Duration(seconds: 5));
    await speech.stop();
    return heard.contains('yes') ||
        heard.contains('confirm') ||
        heard.contains('oo');
  }

  Future<void> _activate() async {
    final app = context.read<AppProvider>();
    final s = app.settings;
    if (s.emergencyPhone.isEmpty) {
      await app.speak(
          'No emergency contact is configured. Open settings to add one.');
      return;
    }
    setState(() => working = true);
    if (s.vibration && await Vibration.hasVibrator()) {
      await Vibration.vibrate(pattern: [0, 150, 100, 150]);
    }
    final confirmed = await _voiceConfirm(app);
    if (!mounted) return;
    if (!confirmed) {
      setState(() => working = false);
      await app.speak('Emergency action cancelled.');
      return;
    }
    String message = s.emergencyMessage;
    if (s.includeLocation) {
      try {
        final permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.always ||
            permission == LocationPermission.whileInUse) {
          final position = await Geolocator.getCurrentPosition();
          message +=
              ' Location: https://maps.google.com/?q=${position.latitude},${position.longitude}';
        }
      } catch (_) {
        await app.speak('Location was unavailable.');
      }
    }
    setState(() => working = false);
    if (!mounted) return;
    await showModalBottomSheet(
        context: context,
        builder: (_) => SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('Choose an emergency action',
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 16),
                  ElevatedButton.icon(
                      icon: const Icon(Icons.phone),
                      label: Text('Open dialer for ${s.emergencyName}'),
                      onPressed: () => launchUrl(
                          Uri(scheme: 'tel', path: s.emergencyPhone))),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                      icon: const Icon(Icons.sms),
                      label: const Text('Open emergency message'),
                      onPressed: () => launchUrl(Uri(
                          scheme: 'sms',
                          path: s.emergencyPhone,
                          queryParameters: {'body': message}))),
                  TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Cancel')),
                ]))));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Emergency Assistance')),
        body: Padding(
            padding: const EdgeInsets.all(24),
            child:
                Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const Icon(Icons.sos, size: 96, color: Colors.red),
              const Text(
                  'This feature always asks for confirmation. It never calls or sends silently.',
                  textAlign: TextAlign.center),
              const SizedBox(height: 28),
              Semantics(
                  button: true,
                  label: 'Hold for emergency assistance',
                  hint: 'Long press, then say yes to confirm',
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade700,
                        minimumSize: const Size.fromHeight(100)),
                    onPressed: null,
                    onLongPress: working ? null : _activate,
                    icon: const Icon(Icons.touch_app, size: 36),
                    label: Text(working ? 'Listening...' : 'Hold to Activate'),
                  )),
            ])),
      );
}
