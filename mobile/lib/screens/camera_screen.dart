import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../domain/camera_mode.dart';
import '../domain/visual_detection.dart';
import '../providers/app_provider.dart';
import '../services/camera_service.dart';
import '../services/gemini_service.dart';
import '../services/object_detection_service.dart';
import '../services/ocr_service.dart';
import '../services/speech_service.dart';
import '../services/wake_word_service.dart';
import '../widgets/detection_overlay.dart';

class CameraScreen extends StatefulWidget {
  final CameraMode initialMode;
  final bool standalone;
  final bool voiceFirst;
  const CameraScreen(
      {super.key,
      this.initialMode = CameraMode.describe,
      this.standalone = false,
      this.voiceFirst = false});
  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  final camera = CameraService();
  final gemini = GeminiService();
  final ocr = OcrService();
  final detector = ObjectDetectionService();
  final speech = SpeechService();
  final wakeWord = WakeWordService();
  CameraController? controller;
  String? cameraError;
  bool cameraInitializing = true;
  bool voiceLoopEnabled = false;
  bool voiceLoopRunning = false;
  bool awarenessLoopEnabled = false;
  bool awarenessLoopRunning = false;
  bool cameraOperationBusy = false;
  bool voiceCommandActive = false;
  bool appActive = true;
  bool liveFrameProcessing = false;
  bool liveTrackingAvailable = false;
  bool announcedReady = false;
  int emptyListenCount = 0;
  int cameraRetryCount = 0;
  String? pendingAwarenessAnnouncement;
  List<VisualDetection> visualDetections = const [];
  List<VisualDetection> confirmedDetections = const [];
  final Map<int, VisualDetection> trackedDetections = {};
  final Map<int, DateTime> trackedLastSeen = {};
  final Map<int, DateTime> trackedFirstSeen = {};
  final Map<int, DateTime> trackedConfirmedAt = {};
  final Map<int, String> trackedLabels = {};
  final Map<String, DateTime> awarenessCooldown = {};
  late CameraMode mode;
  String result = 'Starting Yuji.';
  String voiceStatus = 'Opening the camera.';
  Timer? continuousTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    mode = widget.initialMode;
    _initialize();
  }

  Future<void> _initialize() async {
    if (mounted) {
      setState(() {
        cameraInitializing = true;
        cameraError = null;
      });
    }
    try {
      final value =
          await camera.initialize().timeout(const Duration(seconds: 15));
      if (mounted) {
        setState(() {
          controller = value;
          cameraInitializing = false;
          cameraRetryCount = 0;
        });
        final app = context.read<AppProvider>();
        if (widget.voiceFirst && !voiceLoopRunning) {
          voiceLoopEnabled = true;
          unawaited(_runVoiceLoop());
        }
        if (widget.voiceFirst && !awarenessLoopRunning) {
          awarenessLoopEnabled = true;
          unawaited(_runAwarenessLoop());
        }
        if (widget.voiceFirst) unawaited(_startLiveTracking());
        if (app.settings.automaticDescription && mode == CameraMode.describe) {
          _analyze();
        }
        if (app.settings.continuousDetection &&
            mode == CameraMode.detectObjects &&
            continuousTimer == null) {
          _toggleContinuous();
        }
      }
    } catch (error) {
      await camera.dispose();
      if (mounted) {
        const message =
            'Camera could not start. Close other camera apps, then press Retry.';
        setState(() {
          controller = null;
          cameraInitializing = false;
          cameraError = message;
        });
        context.read<AppProvider>().setError(message);
        if (widget.voiceFirst && cameraRetryCount < 3) {
          cameraRetryCount++;
          await context
              .read<AppProvider>()
              .speak('The camera did not start. Yuji will try again.');
          await Future<void>.delayed(const Duration(seconds: 3));
          if (mounted) unawaited(_initialize());
        }
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    appActive = state == AppLifecycleState.resumed;
    if (!appActive) {
      _clearLiveTracks();
      unawaited(wakeWord.stop());
      unawaited(speech.stop());
      unawaited(camera.dispose());
      controller = null;
    }
    if (state == AppLifecycleState.resumed && controller == null) _initialize();
  }

  void _clearLiveTracks() {
    trackedDetections.clear();
    trackedLastSeen.clear();
    trackedFirstSeen.clear();
    trackedConfirmedAt.clear();
    trackedLabels.clear();
    confirmedDetections = const [];
    if (mounted) setState(() => visualDetections = const []);
  }

  Future<bool> _online() async => !(await Connectivity().checkConnectivity())
      .contains(ConnectivityResult.none);

  Future<void> _startLiveTracking() async {
    try {
      await camera.startImageStream(_processLiveFrame);
      liveTrackingAvailable = true;
    } catch (error) {
      liveTrackingAvailable = false;
      debugPrint('Live object tracking unavailable: $error');
    }
  }

  void _processLiveFrame(CameraImage image) {
    if (liveFrameProcessing ||
        !mounted ||
        !appActive ||
        voiceCommandActive ||
        cameraOperationBusy) {
      return;
    }
    liveFrameProcessing = true;
    detector
        .detectFrame(image, controller!.description.sensorOrientation)
        .then(_updateTrackedDetections)
        .catchError((Object error) {
      debugPrint('Live object frame error: $error');
    }).whenComplete(() => liveFrameProcessing = false);
  }

  void _updateTrackedDetections(List<DetectedObjectInfo> items) {
    if (!mounted || voiceCommandActive) return;
    final now = DateTime.now();
    final untracked = <VisualDetection>[];
    for (final item in items) {
      final id = item.trackingId;
      if (id == null) {
        final confirmed = _confirmedLabel(item.normalizedBox);
        if (confirmed != null) {
          untracked.add(VisualDetection(
            label: confirmed,
            confidence: item.confidence,
            direction: item.direction,
            normalizedBox: item.normalizedBox,
          ));
        }
        continue;
      }
      final old = trackedDetections[id];
      trackedFirstSeen.putIfAbsent(id, () => now);
      final smoothed = old == null
          ? item.normalizedBox
          : Rect.lerp(old.normalizedBox, item.normalizedBox, .55)!;
      final confirmed = _confirmedLabel(smoothed);
      if (smoothed.width * smoothed.height > .45 && confirmed == null) {
        continue;
      }
      if (confirmed != null) {
        trackedLabels[id] = confirmed;
        trackedConfirmedAt[id] = now;
      } else {
        final confirmedAt = trackedConfirmedAt[id];
        if (confirmedAt != null &&
            now.difference(confirmedAt).inMilliseconds > 2800) {
          trackedLabels.remove(id);
          trackedConfirmedAt.remove(id);
        }
      }
      trackedDetections[id] = VisualDetection(
        label: trackedLabels[id] ?? 'scanning',
        confidence: item.confidence,
        direction: item.direction,
        normalizedBox: smoothed,
        trackingId: id,
      );
      trackedLastSeen[id] = now;
    }
    final expired = trackedLastSeen.entries
        .where((entry) => now.difference(entry.value).inMilliseconds > 750)
        .map((entry) => entry.key)
        .toList();
    for (final id in expired) {
      trackedLastSeen.remove(id);
      trackedFirstSeen.remove(id);
      trackedConfirmedAt.remove(id);
      trackedDetections.remove(id);
      trackedLabels.remove(id);
    }
    // Only render a track after the accurate detector names it. ML Kit is
    // useful for smooth motion tracking, but its unnamed proposals include
    // background texture and can otherwise look like stuck object boxes.
    final visibleTracked = trackedDetections.entries
        .where((entry) =>
            trackedLabels.containsKey(entry.key) ||
            now.difference(trackedFirstSeen[entry.key] ?? now).inMilliseconds <
                5000)
        .map((entry) => entry.value)
        .toList();
    final cloudOnly = confirmedDetections.where((candidate) => !visibleTracked
        .any((tracked) => _boxOverlap(tracked.normalizedBox,
                candidate.normalizedBox) >=
            .12));
    setState(() => visualDetections = [
          ...visibleTracked,
          ...untracked,
          ...cloudOnly,
        ]);
  }

  double _boxOverlap(Rect first, Rect second) {
    final intersection = first.intersect(second);
    if (intersection.isEmpty) return 0;
    final union = first.width * first.height +
        second.width * second.height -
        intersection.width * intersection.height;
    return union <= 0
        ? 0
        : intersection.width * intersection.height / union;
  }

  String? _confirmedLabel(Rect box) {
    VisualDetection? best;
    var bestOverlap = 0.0;
    for (final candidate in confirmedDetections) {
      final overlap = _boxOverlap(box, candidate.normalizedBox);
      if (overlap > bestOverlap) {
        bestOverlap = overlap;
        best = candidate;
      }
    }
    return bestOverlap >= .12 ? best?.label : null;
  }

  Future<void> _analyze({String? voiceQuestion}) async {
    final app = context.read<AppProvider>();
    if (controller?.value.isInitialized != true ||
        app.busy ||
        cameraOperationBusy) {
      if (widget.voiceFirst) await app.speak('One moment, then try again.');
      return;
    }
    cameraOperationBusy = true;
    if (mounted && widget.voiceFirst) {
      setState(() => voiceStatus = 'Yuji is analyzing.');
    }
    app.setBusy(true);
    try {
      final path = await camera.capture(dataSaving: app.settings.dataSaving);
      String spoken;
      String? question;
      double? confidence;
      if (mode == CameraMode.readText) {
        spoken = await ocr.read(path);
        if (spoken.isEmpty) {
          spoken =
              'No readable text found. Move closer, improve lighting, and hold the camera steady.';
        }
      } else if (mode == CameraMode.detectObjects) {
        final items = await detector.detect(path, app.settings.cooldownSeconds);
        spoken = items.isEmpty
            ? 'No new supported objects to announce.'
            : items
                .map((item) => '${item.label} detected ${item.direction}.')
                .join(' ');
        if (items.any((item) => item.direction == 'center')) {
          spoken +=
              ' Possible obstacle ahead. Please verify using your cane or another mobility aid.';
        }
      } else {
        if (!await _online()) {
          throw Exception(
              'Internet connection is unavailable. Object detection and text reading are still available.');
        }
        if (mode == CameraMode.askAi) {
          question = voiceQuestion;
          if (question == null) {
            await app.speak('What would you like to know?');
            question = await speech.listen(localeId: app.settings.language);
          }
          if (question == null) throw Exception('No question was heard.');
        }
        final prompt = mode == CameraMode.askAi
            ? '''You are Yuji, a visual assistant for a blind user. Answer this question from the image: $question
Read visible labels and brands carefully. Give the exact product name when supported. Never force packaging into broad labels such as book, cup, remote, or phone. Be concise and state uncertainty when necessary.'''
            : '''Describe this scene concisely for a blind user. Prioritize obstacles, people, their left/center/right positions, readable labels, and exact branded products. Do not guess unsupported details.''';
        spoken = await gemini.analyze(imagePath: path, prompt: prompt);
      }
      if (!app.settings.saveImages) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() => result = spoken);
      app.setBusy(false);
      await app.record(
          mode: mode.label,
          question: question,
          response: spoken,
          confidence: confidence);
      await app.speak(spoken);
      if (mounted && widget.voiceFirst) {
        setState(() => voiceStatus = 'Listening. Say Yuji, then your command.');
      }
    } catch (error) {
      final message = error.toString().replaceFirst('Exception: ', '');
      if (mounted) {
        app.setError(message);
        setState(() => result = message);
        await app.speak(message);
        if (mounted && widget.voiceFirst) {
          setState(() => voiceStatus = 'Listening. Say Yuji to try again.');
        }
      }
    } finally {
      cameraOperationBusy = false;
    }
  }

  String? _commandAfterWakeWord(String heard) {
    final match = RegExp(
            r'\b(yuji|yugi|youji|uji|juji|you ji|you g|u g|you see|usually)\b',
            caseSensitive: false)
        .firstMatch(heard);
    if (match == null) {
      // Android occasionally transcribes "Yuji" incorrectly or omits it. A
      // clear VisionAid instruction is still safer to handle than to ignore.
      final commandWords = RegExp(
          r'\b(read|describe|detect|object|what|where|is there|how many|color|colour|in front|table|repeat|stop speaking)\b',
          caseSensitive: false);
      return commandWords.hasMatch(heard) ? heard.trim() : null;
    }
    return heard.substring(match.end).trim();
  }

  Future<bool> _waitForCamera() async {
    for (var attempt = 0; attempt < 50; attempt++) {
      if (!cameraOperationBusy && !context.read<AppProvider>().busy) {
        return controller?.value.isInitialized == true;
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
      if (!mounted || !appActive) return false;
    }
    return false;
  }

  Future<void> _runVoiceLoop() async {
    if (voiceLoopRunning) return;
    voiceLoopRunning = true;
    final app = context.read<AppProvider>();
    if (!announcedReady) {
      announcedReady = true;
      await app.speak('Yuji ready.');
    }
    while (mounted && voiceLoopEnabled) {
      if (!appActive || controller?.value.isInitialized != true) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        continue;
      }
      setState(() => voiceStatus = 'Waiting for Yuji.');
      bool woke;
      try {
        woke = await wakeWord.waitForWakeWord();
      } catch (error) {
        debugPrint('Yuji wake-word error: $error');
        if (mounted) {
          setState(() => voiceStatus = 'Yuji wake listening is restarting.');
        }
        await Future<void>.delayed(const Duration(seconds: 1));
        continue;
      }
      if (!mounted || !voiceLoopEnabled) break;
      if (!appActive || !woke) continue;

      voiceCommandActive = true;
      pendingAwarenessAnnouncement = null;
      setState(() {
        visualDetections = const [];
        voiceStatus = 'Yuji heard you.';
      });
      await app.speak('Yes.');
      if (!mounted || !appActive) {
        voiceCommandActive = false;
        continue;
      }
      setState(() => voiceStatus = 'Listening for your command.');
      final heard = await speech.listen(localeId: app.settings.language);
      if (heard == null) {
        emptyListenCount++;
        voiceCommandActive = false;
        setState(() => voiceStatus = 'Waiting for Yuji.');
        await Future<void>.delayed(const Duration(milliseconds: 500));
        continue;
      }
      emptyListenCount = 0;
      debugPrint('Yuji speech heard: $heard');
      final command = _commandAfterWakeWord(heard) ?? heard.trim();
      if (command.isEmpty) {
        voiceCommandActive = false;
        continue;
      }
      debugPrint('Yuji command: $command');
      if (mounted) setState(() => voiceStatus = 'Heard: $command');
      try {
        if (await _waitForCamera()) {
          await _handleVoiceCommand(command);
        } else if (mounted && appActive) {
          await app
              .speak('The camera is not ready yet. Please say Yuji again.');
        }
      } finally {
        voiceCommandActive = false;
      }
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
    voiceLoopRunning = false;
  }

  Future<void> _handleVoiceCommand(String command) async {
    final app = context.read<AppProvider>();
    final normalized = command.toLowerCase();
    if (normalized.contains('repeat')) {
      await app.tts.repeat();
      return;
    }
    if (normalized.contains('stop speaking') || normalized == 'stop') {
      await app.tts.stop();
      return;
    }
    if (normalized.contains('read')) {
      mode = CameraMode.readText;
      await _analyze();
      return;
    }
    if (normalized.contains('detect') || normalized.contains('object')) {
      mode = CameraMode.detectObjects;
      await _analyze();
      return;
    }
    if (normalized.contains('describe') ||
        normalized.contains('what do you see') ||
        normalized.contains('surrounding')) {
      mode = CameraMode.describe;
      await _analyze();
      return;
    }
    mode = CameraMode.askAi;
    await _analyze(voiceQuestion: command);
  }

  Future<void> _runAwarenessLoop() async {
    if (awarenessLoopRunning) return;
    awarenessLoopRunning = true;
    await Future<void>.delayed(const Duration(seconds: 2));
    while (mounted && awarenessLoopEnabled) {
      if (appActive && !voiceCommandActive) {
        await _scanForObstacles();
        await _speakPendingAwareness();
      }
      await Future<void>.delayed(const Duration(seconds: 2));
    }
    awarenessLoopRunning = false;
  }

  bool _awarenessCanAnnounce(String label, String direction, int cooldown) {
    final key = '$label:$direction';
    final now = DateTime.now();
    final last = awarenessCooldown[key];
    if (last != null && now.difference(last).inSeconds < cooldown) return false;
    awarenessCooldown[key] = now;
    return true;
  }

  Future<void> _scanForObstacles() async {
    if (!mounted ||
        !appActive ||
        voiceCommandActive ||
        controller?.value.isInitialized != true ||
        cameraOperationBusy ||
        context.read<AppProvider>().busy) {
      return;
    }
    final app = context.read<AppProvider>();
    cameraOperationBusy = true;
    var cameraLockHeld = true;
    String? path;
    try {
      path = await camera.capture(dataSaving: true);
      cameraOperationBusy = false;
      cameraLockHeld = false;
      final cloudObjects = await gemini.detectObjects(
        imagePath: path,
      );
      final currentDetections = _deduplicateDetections(cloudObjects
          .map((item) => VisualDetection.fromJson(item))
          .toList());
      final announcements = <VisualDetection>[];
      announcements.addAll(currentDetections.where((detection) {
        final cooldown = detection.direction == 'center' ? 8 : 20;
        return _awarenessCanAnnounce(
            detection.label, detection.direction, cooldown);
      }));
      confirmedDetections = currentDetections;
      if (mounted && !voiceCommandActive) {
        setState(() => visualDetections = currentDetections);
      }
      if (announcements.isNotEmpty) {
        final ahead = announcements.any((item) => item.direction == 'center');
        final description = _describePositions(announcements);
        pendingAwarenessAnnouncement =
            ahead ? '$description Obstacle ahead.' : description;
      }
    } catch (error) {
      confirmedDetections = const [];
      debugPrint('Gemini automatic detection error: $error');
      if (mounted && !voiceCommandActive) {
        final message = error.toString().replaceFirst('Exception: ', '');
        setState(() {
          visualDetections = const [];
          result = message;
        });
      }
    } finally {
      if (path != null && !app.settings.saveImages) {
        try {
          await File(path).delete();
        } catch (_) {}
      }
      if (cameraLockHeld) cameraOperationBusy = false;
    }
  }

  List<VisualDetection> _deduplicateDetections(
      List<VisualDetection> detections) {
    final sorted = [...detections]
      ..sort((a, b) => b.confidence.compareTo(a.confidence));
    final kept = <VisualDetection>[];
    for (final detection in sorted) {
      final duplicate = kept.any((existing) {
        if (existing.label.toLowerCase() != detection.label.toLowerCase()) {
          return false;
        }
        final intersection =
            existing.normalizedBox.intersect(detection.normalizedBox);
        if (intersection.isEmpty) return false;
        final intersectionArea = intersection.width * intersection.height;
        final smallerArea = math.min(
          existing.normalizedBox.width * existing.normalizedBox.height,
          detection.normalizedBox.width * detection.normalizedBox.height,
        );
        return smallerArea > 0 && intersectionArea / smallerArea >= .35;
      });
      if (!duplicate) kept.add(detection);
    }
    return kept;
  }

  String _describePositions(List<VisualDetection> detections) {
    final groups = <String, List<String>>{
      'left': [],
      'right': [],
      'center': [],
    };
    for (final detection in detections) {
      final labels = groups[detection.direction] ?? groups['center']!;
      if (!labels.contains(detection.label)) labels.add(detection.label);
    }
    final phrases = <String>[];
    for (final direction in const ['left', 'right', 'center']) {
      final labels = groups[direction]!;
      if (labels.isEmpty) continue;
      final objects = labels.length == 1
          ? '${_articleFor(labels.first)} ${labels.first}'
          : '${labels.sublist(0, labels.length - 1).join(', ')} and ${labels.last}';
      phrases.add(direction == 'center'
          ? 'In the center, there is $objects.'
          : 'There is $objects on the $direction.');
    }
    return phrases.join(' ');
  }

  String _articleFor(String label) =>
      RegExp(r'^[aeiou]', caseSensitive: false).hasMatch(label) ? 'an' : 'a';

  Future<void> _speakPendingAwareness() async {
    final announcement = pendingAwarenessAnnouncement;
    if (announcement == null || !mounted || !appActive || voiceCommandActive) {
      return;
    }
    pendingAwarenessAnnouncement = null;
    final app = context.read<AppProvider>();
    setState(() {
      result = announcement;
      voiceStatus = 'Obstacle awareness announcement.';
    });
    await app.record(
        mode: 'Continuous obstacle awareness', response: announcement);
    await app.speak(announcement);
  }

  void _toggleContinuous() {
    final app = context.read<AppProvider>();
    if (continuousTimer != null) {
      continuousTimer!.cancel();
      continuousTimer = null;
      app.speak('Continuous mode off.');
    } else {
      mode = CameraMode.detectObjects;
      continuousTimer = Timer.periodic(
          Duration(seconds: app.settings.cooldownSeconds.clamp(4, 60).toInt()),
          (_) => _analyze());
      app.speak('Continuous object detection on.');
      _analyze();
    }
    setState(() {});
  }

  @override
  void dispose() {
    voiceLoopEnabled = false;
    awarenessLoopEnabled = false;
    speech.stop();
    wakeWord.dispose();
    WidgetsBinding.instance.removeObserver(this);
    continuousTimer?.cancel();
    camera.dispose();
    ocr.dispose();
    detector.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppProvider>();
    if (widget.voiceFirst) {
      return Scaffold(
        body: Stack(children: [
          Positioned.fill(
              child: Semantics(
                  label: 'Live rear camera view for Yuji',
                  image: true,
                  child: controller?.value.isInitialized == true
                      ? CameraPreview(controller!)
                      : Center(
                          child: cameraError != null
                              ? Text(cameraError!, textAlign: TextAlign.center)
                              : const CircularProgressIndicator(
                                  semanticsLabel: 'Opening camera')))),
          if (!voiceCommandActive && !app.busy)
            Positioned.fill(
                child: DetectionOverlay(detections: visualDetections)),
          Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: SafeArea(
                  child: Container(
                      padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
                      decoration: const BoxDecoration(
                          gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Colors.transparent, Colors.black87])),
                      child: Semantics(
                          liveRegion: true,
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                            Icon(
                                app.busy
                                    ? Icons.auto_awesome
                                    : Icons.graphic_eq,
                                size: 44,
                                color: Colors.yellow),
                            const SizedBox(height: 8),
                            Text(voiceStatus,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.bold)),
                            if (result.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Text(result,
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 17))
                            ]
                          ])))))
        ]),
      );
    }
    return Scaffold(
      appBar: AppBar(
          title: Text(mode.label),
          automaticallyImplyLeading: widget.standalone),
      body: Column(children: [
        Expanded(
            child: Semantics(
                label: 'Live rear camera preview',
                image: true,
                child: controller?.value.isInitialized == true
                    ? CameraPreview(controller!)
                    : cameraError != null
                        ? Center(
                            child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.no_photography,
                                          size: 64),
                                      const SizedBox(height: 16),
                                      Text(cameraError!,
                                          textAlign: TextAlign.center),
                                      const SizedBox(height: 16),
                                      ElevatedButton.icon(
                                          onPressed: _initialize,
                                          icon: const Icon(Icons.refresh),
                                          label: const Text('Retry camera'))
                                    ])))
                        : Center(
                            child: CircularProgressIndicator(
                                semanticsLabel: cameraInitializing
                                    ? 'Opening camera'
                                    : 'Camera unavailable')))),
        Semantics(
            liveRegion: true,
            child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(app.busy ? 'Analyzing, please wait.' : result,
                    maxLines: 4, overflow: TextOverflow.ellipsis))),
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: SegmentedButton<CameraMode>(
              segments: CameraMode.values
                  .map((value) => ButtonSegment(
                      value: value, label: Text(value.label.split(' ').first)))
                  .toList(),
              selected: {mode},
              onSelectionChanged: (value) => setState(() => mode = value.first),
            )),
        Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              Expanded(
                  child: ElevatedButton.icon(
                      onPressed: app.busy ? null : _analyze,
                      icon: app.busy
                          ? const SizedBox.square(
                              dimension: 24, child: CircularProgressIndicator())
                          : const Icon(Icons.camera),
                      label: Text(app.busy ? 'Analyzing' : 'Analyze'))),
              const SizedBox(width: 8),
              IconButton.filled(
                  tooltip: continuousTimer == null
                      ? 'Turn on continuous detection'
                      : 'Turn off continuous detection',
                  onPressed: _toggleContinuous,
                  icon: Icon(
                      continuousTimer == null ? Icons.play_arrow : Icons.stop)),
              IconButton.filled(
                  tooltip: 'Stop speaking',
                  onPressed: app.tts.stop,
                  icon: const Icon(Icons.volume_off)),
              PopupMenuButton<String>(
                  tooltip: 'Speech and text actions',
                  onSelected: (value) async {
                    if (value == 'pause') await app.tts.pause();
                    if (value == 'resume') await app.tts.resume();
                    if (value == 'repeat') await app.tts.repeat();
                    if (value == 'copy') {
                      await Clipboard.setData(ClipboardData(text: result));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Result copied.')));
                      }
                    }
                  },
                  itemBuilder: (_) => const [
                        PopupMenuItem(
                            value: 'pause', child: Text('Pause speech')),
                        PopupMenuItem(
                            value: 'resume', child: Text('Resume speech')),
                        PopupMenuItem(
                            value: 'repeat', child: Text('Repeat result')),
                        PopupMenuItem(
                            value: 'copy', child: Text('Copy result')),
                      ]),
            ])),
      ]),
    );
  }
}
