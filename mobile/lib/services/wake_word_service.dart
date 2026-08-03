import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:sherpa_onnx/sherpa_onnx.dart' as sherpa;

/// Quiet, offline wake-word detection for "Yuji".
///
/// This uses Android AudioRecord instead of repeatedly opening the system
/// speech recognizer, so it does not produce a recognition-start sound.
class WakeWordService {
  static const _assetRoot = 'assets/wakeword';
  static const _encoder = 'encoder-epoch-13-avg-2-chunk-8-left-64.int8.onnx';
  static const _decoder = 'decoder-epoch-13-avg-2-chunk-8-left-64.onnx';
  static const _joiner = 'joiner-epoch-13-avg-2-chunk-8-left-64.int8.onnx';
  static const _tokens = 'tokens.txt';
  static const _keywords = 'keywords.txt';

  final AudioRecorder _recorder = AudioRecorder();
  sherpa.KeywordSpotter? _spotter;
  sherpa.OnlineStream? _spotterStream;
  StreamSubscription<Uint8List>? _audioSubscription;
  Completer<bool>? _wakeResult;
  bool _initialized = false;
  bool _stopping = false;

  Future<String> _copyAsset(String name, Directory directory) async {
    final destination = File('${directory.path}/$name');
    final data = await rootBundle.load('$_assetRoot/$name');
    if (!await destination.exists() ||
        await destination.length() != data.lengthInBytes) {
      await destination.writeAsBytes(data.buffer.asUint8List(), flush: true);
    }
    return destination.path;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    final support = await getApplicationSupportDirectory();
    final directory = Directory('${support.path}/yuji_wakeword');
    await directory.create(recursive: true);
    final encoder = await _copyAsset(_encoder, directory);
    final decoder = await _copyAsset(_decoder, directory);
    final joiner = await _copyAsset(_joiner, directory);
    final tokens = await _copyAsset(_tokens, directory);
    final keywords = await _copyAsset(_keywords, directory);

    sherpa.initBindings();
    _spotter = sherpa.KeywordSpotter(
      sherpa.KeywordSpotterConfig(
        feat: const sherpa.FeatureConfig(sampleRate: 16000, featureDim: 80),
        model: sherpa.OnlineModelConfig(
          transducer: sherpa.OnlineTransducerModelConfig(
            encoder: encoder,
            decoder: decoder,
            joiner: joiner,
          ),
          tokens: tokens,
          numThreads: 2,
          debug: false,
          modelType: 'zipformer2',
          modelingUnit: 'cjkchar',
        ),
        keywordsFile: keywords,
        keywordsScore: 3,
        keywordsThreshold: .10,
      ),
    );
    _initialized = true;
  }

  Future<bool> waitForWakeWord() async {
    await stop();
    await initialize();
    if (!await _recorder.hasPermission()) return false;

    _spotterStream = _spotter!.createStream();
    _wakeResult = Completer<bool>();
    final audio = await _recorder.startStream(
      const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
        autoGain: true,
        noiseSuppress: true,
        echoCancel: true,
        streamBufferSize: 2048,
      ),
    );
    _audioSubscription = audio.listen(_processAudio, onError: (_) {
      if (_wakeResult?.isCompleted == false) _wakeResult!.complete(false);
    });
    return _wakeResult!.future;
  }

  void _processAudio(Uint8List bytes) {
    final stream = _spotterStream;
    final spotter = _spotter;
    if (stream == null || spotter == null || bytes.length < 2) return;

    final count = bytes.length ~/ 2;
    final samples = Float32List(count);
    final data = ByteData.sublistView(bytes);
    for (var i = 0; i < count; i++) {
      samples[i] = data.getInt16(i * 2, Endian.little) / 32768.0;
    }
    stream.acceptWaveform(samples: samples, sampleRate: 16000);
    while (spotter.isReady(stream)) {
      spotter.decode(stream);
      final keyword = spotter.getResult(stream).keyword;
      if (keyword.isNotEmpty) {
        spotter.reset(stream);
        if (_wakeResult?.isCompleted == false) _wakeResult!.complete(true);
        unawaited(stop(completeWaiter: false));
        return;
      }
    }
  }

  Future<void> stop({bool completeWaiter = true}) async {
    if (_stopping) return;
    _stopping = true;
    try {
      await _audioSubscription?.cancel();
      _audioSubscription = null;
      if (await _recorder.isRecording()) await _recorder.stop();
      _spotterStream?.free();
      _spotterStream = null;
      if (completeWaiter && _wakeResult?.isCompleted == false) {
        _wakeResult!.complete(false);
      }
    } finally {
      _stopping = false;
    }
  }

  Future<void> dispose() async {
    await stop();
    _recorder.dispose();
    _spotter?.free();
    _spotter = null;
    _initialized = false;
  }
}
