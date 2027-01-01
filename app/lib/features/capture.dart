import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/voice.dart';
import '../repositories/drafts.dart';
import 'playback.dart';

enum Stage {
  idle,
  requestingPermission,
  recording,
  processing,
  preview,
  saving,
  error,
}

class Mic {
  Future<bool> permission() async =>
      await microphone.invokeMethod<bool>('permission') ?? false;
  Future<void> start() => microphone.invokeMethod<void>('start');
  Future<List<int>> sample() async =>
      (await microphone.invokeListMethod<int>('sample'))!;
  Future<int> stop() async => (await microphone.invokeMethod<int>('stop'))!;
  Future<void> cancel() => microphone.invokeMethod<void>('cancel');
}

class Capture extends ChangeNotifier {
  Capture(this.store, {Mic? mic}) : mic = mic ?? Mic();
  final DraftStore store;
  final Mic mic;
  Stage stage = Stage.idle;
  int elapsed = 0;
  final levels = List<double>.filled(41, 0, growable: true);
  Timer? _timer;
  bool _polling = false, _closed = false;
  Voice? preview;
  String? message;
  void _set(Stage next, [String? note]) {
    _timer?.cancel();
    stage = next;
    Playback.recording =
        next == Stage.requestingPermission ||
        next == Stage.recording ||
        next == Stage.processing;
    message = note;
    if (!_closed) notifyListeners();
  }

  Future<void> start() async {
    if (_closed ||
        preview != null ||
        !(stage == Stage.idle || stage == Stage.error)) {
      return;
    }
    elapsed = 0;
    levels.fillRange(0, levels.length, 0);
    _set(Stage.requestingPermission);
    try {
      await Playback.stopAll();
      if (_closed) return;
      if (!await mic.permission()) {
        _set(
          Stage.error,
          'Microphone denied. Allow access when prompted or in Android app settings.',
        );
        return;
      }
      if (_closed) return;
      await mic.start();
      if (_closed) {
        await mic.cancel();
        return;
      }
      _set(Stage.recording);
      _timer = Timer.periodic(
        const Duration(milliseconds: 125),
        (_) => _sample(),
      );
    } catch (_) {
      await _fail();
    }
  }

  Future<void> _sample() async {
    if (_closed || _polling || stage != Stage.recording) return;
    _polling = true;
    try {
      final reading = await mic.sample();
      if (_closed || stage != Stage.recording) return;
      elapsed = reading[0].clamp(0, 60000);
      if (reading[1] < 0 || elapsed >= 60000) {
        await stop();
        return;
      }
      levels.removeAt(0);
      levels.add((sqrt(reading[1] / 32767)).clamp(0, 1));
      notifyListeners();
    } catch (_) {
      if (stage == Stage.recording) await _fail();
    } finally {
      _polling = false;
    }
  }

  Future<void> _fail() async {
    _set(Stage.processing);
    try {
      await mic.cancel();
      await store.discard();
    } catch (_) {}
    elapsed = 0;
    preview = null;
    _set(
      Stage.error,
      'Could not record. Check your microphone and free space, then retry.',
    );
  }

  Future<void> stop() async {
    if (stage != Stage.recording || _closed) return;
    _set(Stage.processing);
    try {
      final length = await mic.stop();
      if (_closed) return;
      if (length <= 0 || length > 60000 || !await store.pending.exists()) {
        await _fail();
        return;
      }
      elapsed = length;
      preview = Voice.local(
        id: 'pending',
        title: 'Preview',
        path: store.pending.path,
        duration: length,
        created: DateTime.now(),
      );
      _set(Stage.preview);
    } catch (_) {
      await _fail();
    }
  }

  Future<void> discard() async {
    if (_closed ||
        !(stage == Stage.recording ||
            preview != null &&
                stage != Stage.saving &&
                stage != Stage.processing)) {
      return;
    }
    _set(Stage.processing);
    try {
      await Playback.stopAll();
      await mic.cancel();
      await store.discard();
      elapsed = 0;
      preview = null;
      _set(Stage.idle);
    } catch (_) {
      _set(Stage.error, 'Could not clear the temporary recording. Retry.');
    }
  }

  Future<Voice?> save() async {
    if (_closed ||
        preview == null ||
        !(stage == Stage.preview || stage == Stage.error)) {
      return null;
    }
    _set(Stage.saving);
    try {
      await Playback.stopAll();
      final draft = await store.save(elapsed);
      preview = null;
      elapsed = 0;
      _set(Stage.idle);
      return draft;
    } catch (_) {
      _set(Stage.error, 'Could not save. Free space and retry or discard.');
      return null;
    }
  }

  @override
  void dispose() {
    _closed = true;
    Playback.recording = false;
    _timer?.cancel();
    if (stage != Stage.saving && stage != Stage.idle) {
      unawaited(mic.cancel().catchError((Object _) {}));
    }
    super.dispose();
  }
}
