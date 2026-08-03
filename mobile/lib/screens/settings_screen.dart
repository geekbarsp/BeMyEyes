import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../services/gemini_service.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  Future<void> _geminiDialog(BuildContext context) async {
    final controller = TextEditingController();
    final gemini = GeminiService();
    await showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
              title: const Text('Gemini cloud vision'),
              content: TextField(
                controller: controller,
                obscureText: true,
                enableSuggestions: false,
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Gemini API key',
                  helperText: 'Stored privately on this phone.',
                ),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Cancel')),
                TextButton(
                    onPressed: () async {
                      await gemini.saveApiKey('');
                      if (dialogContext.mounted) Navigator.pop(dialogContext);
                    },
                    child: const Text('Remove key')),
                FilledButton(
                    onPressed: () async {
                      await gemini.saveApiKey(controller.text);
                      if (dialogContext.mounted) Navigator.pop(dialogContext);
                    },
                    child: const Text('Save')),
              ],
            ));
    controller.dispose();
  }
  Future<void> _contactDialog(BuildContext context, AppProvider app) async {
    final name = TextEditingController(text: app.settings.emergencyName);
    final phone = TextEditingController(text: app.settings.emergencyPhone);
    final message = TextEditingController(text: app.settings.emergencyMessage);
    await showDialog(
        context: context,
        builder: (dialogContext) => AlertDialog(
              title: const Text('Trusted contact'),
              content: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                TextField(
                    controller: name,
                    decoration:
                        const InputDecoration(labelText: 'Contact name')),
                TextField(
                    controller: phone,
                    keyboardType: TextInputType.phone,
                    decoration:
                        const InputDecoration(labelText: 'Phone number')),
                TextField(
                    controller: message,
                    decoration:
                        const InputDecoration(labelText: 'Emergency message')),
              ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () async {
                      await app.updateSettings(app.settings.copyWith(
                          emergencyName: name.text.trim(),
                          emergencyPhone: phone.text.trim(),
                          emergencyMessage: message.text.trim()));
                      if (dialogContext.mounted) Navigator.pop(dialogContext);
                    },
                    child: const Text('Save'))
              ],
            ));
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    final s = app.settings;
    return Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: ListView(padding: const EdgeInsets.all(12), children: [
          Text('Speech', style: Theme.of(context).textTheme.titleLarge),
          ListTile(
              title: const Text('Speech speed'),
              subtitle: Slider(
                  value: s.speechRate,
                  min: .2,
                  max: .8,
                  divisions: 12,
                  semanticFormatterCallback: (v) =>
                      '${(v * 100).round()} percent',
                  onChanged: (v) =>
                      app.updateSettings(s.copyWith(speechRate: v)))),
          ListTile(
              title: const Text('Speech pitch'),
              subtitle: Slider(
                  value: s.pitch,
                  min: .5,
                  max: 1.5,
                  divisions: 10,
                  onChanged: (v) => app.updateSettings(s.copyWith(pitch: v)))),
          DropdownButtonFormField<String>(
              initialValue: s.language,
              decoration: const InputDecoration(labelText: 'Language'),
              items: const [
                DropdownMenuItem(value: 'en-US', child: Text('English (US)')),
                DropdownMenuItem(value: 'fil-PH', child: Text('Filipino')),
                DropdownMenuItem(value: 'es-ES', child: Text('Spanish'))
              ],
              onChanged: (v) {
                if (v != null) app.updateSettings(s.copyWith(language: v));
              }),
          const Divider(),
          Text('Accessibility', style: Theme.of(context).textTheme.titleLarge),
          SwitchListTile(
              title: const Text('Vibration feedback'),
              value: s.vibration,
              onChanged: (v) => app.updateSettings(s.copyWith(vibration: v))),
          SwitchListTile(
              title: const Text('High contrast'),
              value: s.highContrast,
              onChanged: (v) =>
                  app.updateSettings(s.copyWith(highContrast: v))),
          SwitchListTile(
              title: const Text('Dark theme'),
              value: s.darkTheme,
              onChanged: (v) => app.updateSettings(s.copyWith(darkTheme: v))),
          ListTile(
              title: const Text('Text size'),
              subtitle: Slider(
                  value: s.textScale,
                  min: 1,
                  max: 1.6,
                  divisions: 6,
                  onChanged: (v) =>
                      app.updateSettings(s.copyWith(textScale: v)))),
          const Divider(),
          Text('Camera and privacy',
              style: Theme.of(context).textTheme.titleLarge),
          SwitchListTile(
              title: const Text('Describe automatically when camera opens'),
              value: s.automaticDescription,
              onChanged: (v) =>
                  app.updateSettings(s.copyWith(automaticDescription: v))),
          SwitchListTile(
              title: const Text('Continuous detection by default'),
              value: s.continuousDetection,
              onChanged: (v) =>
                  app.updateSettings(s.copyWith(continuousDetection: v))),
          ListTile(
              title: Text(
                  'Object announcement cooldown: ${s.cooldownSeconds} seconds'),
              subtitle: Slider(
                  value: s.cooldownSeconds.toDouble(),
                  min: 4,
                  max: 30,
                  divisions: 13,
                  onChanged: (v) => app
                      .updateSettings(s.copyWith(cooldownSeconds: v.round())))),
          SwitchListTile(
              title: const Text('Data-saving image compression'),
              value: s.dataSaving,
              onChanged: (v) => app.updateSettings(s.copyWith(dataSaving: v))),
          SwitchListTile(
              title: const Text('Save conversation history'),
              value: s.saveHistory,
              onChanged: (v) => app.updateSettings(s.copyWith(saveHistory: v))),
          SwitchListTile(
              title: const Text('Save camera images'),
              subtitle: const Text(
                  'Off by default. Images otherwise remain temporary.'),
              value: s.saveImages,
              onChanged: (v) => app.updateSettings(s.copyWith(saveImages: v))),
          FutureBuilder<bool>(
              future: GeminiService().isConfigured,
              builder: (context, snapshot) => ListTile(
                    leading: const Icon(Icons.cloud),
                    title: const Text('Gemini cloud vision'),
                    subtitle: Text(snapshot.data == true
                        ? 'Configured. Works through phone internet.'
                        : 'Key required for independent accurate analysis.'),
                    trailing: const Icon(Icons.edit),
                    onTap: () => _geminiDialog(context),
                  )),
          const Divider(),
          Text('Emergency', style: Theme.of(context).textTheme.titleLarge),
          ListTile(
              title: Text(s.emergencyName.isEmpty
                  ? 'Set trusted contact'
                  : s.emergencyName),
              subtitle: Text(s.emergencyPhone.isEmpty
                  ? 'No phone number configured'
                  : s.emergencyPhone),
              trailing: const Icon(Icons.edit),
              onTap: () => _contactDialog(context, app)),
          SwitchListTile(
              title: const Text('Offer GPS location after confirmation'),
              value: s.includeLocation,
              onChanged: (v) =>
                  app.updateSettings(s.copyWith(includeLocation: v))),
        ]));
  }
}
