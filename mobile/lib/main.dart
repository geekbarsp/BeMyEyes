import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'core/app_theme.dart';
import 'providers/app_provider.dart';
import 'screens/app_shell.dart';
import 'services/storage_service.dart';
import 'services/tts_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = StorageService();
  await storage.init();
  final provider = AppProvider(storage, TtsService());
  await provider.initialize();
  runApp(ChangeNotifierProvider.value(
      value: provider, child: const VisionAidApp()));
}

class VisionAidApp extends StatelessWidget {
  const VisionAidApp({super.key});
  @override
  Widget build(BuildContext context) {
    final settings = context.watch<AppProvider>().settings;
    return MaterialApp(
      title: 'Eyes4Me',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(
          dark: false,
          highContrast: settings.highContrast,
          scale: settings.textScale),
      darkTheme: AppTheme.build(
          dark: true,
          highContrast: settings.highContrast,
          scale: settings.textScale),
      themeMode: settings.darkTheme ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        final systemScale = mediaQuery.textScaler.scale(16) / 16;
        final combinedScale =
            (systemScale * settings.textScale).clamp(1.0, 2.5);
        return MediaQuery(
          data:
              mediaQuery.copyWith(textScaler: TextScaler.linear(combinedScale)),
          child: child!,
        );
      },
      home: const AppShell(),
    );
  }
}
