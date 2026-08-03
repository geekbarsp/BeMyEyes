import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:visionaid/providers/app_provider.dart';
import 'package:visionaid/screens/home_screen.dart';
import 'package:visionaid/services/storage_service.dart';
import 'package:visionaid/services/tts_service.dart';

void main() {
  testWidgets('home exposes primary accessible actions', (tester) async {
    final provider = AppProvider(StorageService(), TtsService());
    await tester.pumpWidget(ChangeNotifierProvider.value(
        value: provider,
        child: MaterialApp(home: HomeScreen(onOpenTab: (_) {}))));
    expect(find.text('Describe Surroundings'), findsOneWidget);
    expect(find.text('Read Text'), findsOneWidget);
    expect(find.text('Detect Objects'), findsOneWidget);
    expect(find.text('Ask AI'), findsOneWidget);
    expect(find.bySemanticsLabel('Voice Command'), findsAtLeastNWidgets(1));
  });
}
