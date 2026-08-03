import 'dart:convert';
import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

class GeminiService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static const _keyName = 'eyes4me_gemini_api_key';
  static const accurateModel = 'gemini-3.5-flash';
  static const fastModel = 'gemini-3.1-flash-lite';

  Future<bool> get isConfigured async =>
      (await _storage.read(key: _keyName))?.trim().isNotEmpty == true;

  Future<void> saveApiKey(String value) async {
    final key = value.trim();
    if (key.isEmpty) {
      await _storage.delete(key: _keyName);
    } else {
      await _storage.write(key: _keyName, value: key);
    }
  }

  Future<String> analyze({
    required String imagePath,
    required String prompt,
    int maxOutputTokens = 180,
    bool jsonOutput = false,
    String modelName = accurateModel,
    String thinkingLevel = 'low',
  }) async {
    final key = (await _storage.read(key: _keyName))?.trim() ?? '';
    if (key.isEmpty) {
      throw Exception('Gemini is not configured. Add its key in Settings.');
    }
    final image = await File(imagePath).readAsBytes();
    final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$modelName:generateContent');
    final response = await http
        .post(uri,
            headers: {
              'Content-Type': 'application/json',
              'x-goog-api-key': key,
            },
            body: jsonEncode({
              'contents': [
                {
                  'role': 'user',
                  'parts': [
                    {
                      'inline_data': {
                        'mime_type': 'image/jpeg',
                        'data': base64Encode(image),
                      }
                    },
                    {'text': prompt}
                  ]
                }
              ],
              'generationConfig': {
                'temperature': 0.1,
                'maxOutputTokens': maxOutputTokens,
                'thinkingConfig': {'thinkingLevel': thinkingLevel},
                if (jsonOutput) 'responseMimeType': 'application/json',
              }
            }))
        .timeout(const Duration(seconds: 35));
    Map<String, dynamic> decoded;
    try {
      decoded = jsonDecode(response.body) as Map<String, dynamic>;
    } catch (_) {
      throw Exception('Gemini returned an unreadable response.');
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final error = decoded['error'] as Map?;
      final message = error?['message']?.toString();
      if (response.statusCode == 429) {
        throw Exception('Gemini quota is temporarily unavailable.');
      }
      throw Exception(message ?? 'Gemini request failed.');
    }
    final candidates = decoded['candidates'] as List?;
    final content = candidates?.isNotEmpty == true
        ? (candidates!.first as Map)['content'] as Map?
        : null;
    final parts = content?['parts'] as List?;
    final answer = parts
        ?.map((part) => (part as Map)['text']?.toString() ?? '')
        .join(' ')
        .trim();
    if (answer == null || answer.isEmpty) {
      throw Exception('Gemini could not identify the image.');
    }
    return answer;
  }

  Future<String?> identifyProduct(
      {required String imagePath, String visibleText = ''}) async {
    if (!await isConfigured) return null;
    final answer = await analyze(
      imagePath: imagePath,
      maxOutputTokens: 60,
      prompt: '''Identify the single clearest retail product in this image.
Read its visible brand and product type carefully. Return only a short exact label such as "Nivea Men deodorant", "wet wipes", or "Colgate toothpaste". Do not call packaging a book, cup, remote, or phone. If the evidence is insufficient, return exactly: unknown.
Phone OCR text, which may contain errors: ${visibleText.trim()}''',
    );
    final cleaned = answer
        .replaceAll(RegExp(r'^["\s]+|[".\s]+$'), '')
        .trim();
    return cleaned.toLowerCase() == 'unknown' ? null : cleaned;
  }

  Future<List<Map<String, dynamic>>> detectObjects({
    required String imagePath,
    String visibleText = '',
  }) async {
    final answer = await analyze(
      imagePath: imagePath,
      maxOutputTokens: 260,
      jsonOutput: true,
      modelName: fastModel,
      thinkingLevel: 'minimal',
      prompt: '''Detect up to 4 prominent physical objects in this image for a blind user. Read labels and give exact branded product names when visible. Include obstacles, people, furniture, appliances, and tabletop objects. Do not guess from packaging shape.
Return only valid JSON in this exact form:
{"objects":[{"label":"Nivea deodorant","confidence":0.92,"box":[100,200,800,600]}]}
Each box is [ymin,xmin,ymax,xmax] using coordinates from 0 to 1000. Use accurate tight boxes. Omit uncertain objects. Phone OCR text may contain errors: ${visibleText.trim()}''',
    );
    final jsonText = answer
        .replaceFirst(RegExp(r'^```(?:json)?\s*', caseSensitive: false), '')
        .replaceFirst(RegExp(r'\s*```$'), '')
        .trim();
    final decoded = jsonDecode(jsonText) as Map<String, dynamic>;
    final rawObjects = decoded['objects'] as List? ?? const [];
    final output = <Map<String, dynamic>>[];
    for (final raw in rawObjects.take(4)) {
      if (raw is! Map) continue;
      final label = raw['label']?.toString().trim() ?? '';
      final values = (raw['box'] as List?)
          ?.whereType<num>()
          .map((value) => value.toDouble())
          .toList();
      if (label.isEmpty || values == null || values.length != 4) continue;
      final y1 = (values[0] / 1000).clamp(0.0, 1.0);
      final x1 = (values[1] / 1000).clamp(0.0, 1.0);
      final y2 = (values[2] / 1000).clamp(y1, 1.0);
      final x2 = (values[3] / 1000).clamp(x1, 1.0);
      if (x2 - x1 < .015 || y2 - y1 < .015) continue;
      final center = (x1 + x2) / 2;
      output.add({
        'label': label,
        'confidence': (raw['confidence'] as num?)?.toDouble() ?? .75,
        'direction': center < 1 / 3
            ? 'left'
            : center > 2 / 3
                ? 'right'
                : 'center',
        'box': [x1, y1, x2 - x1, y2 - y1],
      });
    }
    return output;
  }
}
