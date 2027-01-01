import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import '../models/voice.dart';

class Playback extends ChangeNotifier {
  Playback(this.voice, {this._engine});
  final Voice voice;
  AudioPlayer? _engine;
  File? _temporary;
  static Playback? _active;
  static bool recording = false;
  static Future<void> Function()? interruptSpeech;
  static Future<void> _queue = Future.value();
  final _streams = <StreamSubscription<dynamic>>[];
  bool playing = false,
      busy = false,
      failed = false,
      _closed = false,
      _suspended = false;
  int position = 0;
  int get duration => voice.milliseconds;
  void _update() {
    if (!_closed) notifyListeners();
  }

  // Serialize route changes, seeks and microphone hand-off.
  static Future<void> _run(Future<void> Function() work) {
    final task = _queue.then((_) => work());
    _queue = task.catchError((Object _) {});
    return task;
  }

  static Future<void> stopAll() => _run(() async {
    await interruptSpeech?.call();
    await _active?._release();
  });
  static Future<void> beginSpeech(Future<void> Function() start) =>
      _run(() async {
        if (recording) throw StateError('Microphone active');
        await _active?._release();
        if (!recording) await start();
      });
  Future<void> _release() async {
    for (final subscription in _streams) {
      await subscription.cancel();
    }
    _streams.clear();
    final p = _engine;
    _engine = null;
    if (_active == this) _active = null;
    playing = false;
    position = 0;
    final temp = _temporary;
    _temporary = null;
    try {
      await p?.dispose();
    } finally {
      if (temp != null) {
        try {
          await temp.delete();
        } on FileSystemException {
          /* Startup retries cleanup. */
        }
      }
    }
    _update();
  }

  void _error(Object _) {
    failed = true;
    playing = false;
    _update();
  }

  Future<void> toggle() => _operate(null);
  Future<void> seek(int target) => _operate(target.clamp(0, duration));
  void suspend() {
    _suspended = true;
    if (playing && !busy) unawaited(_operate(null, pause: true));
  }

  Future<void> _operate(int? target, {bool pause = false}) async {
    if (busy || _closed) return;
    busy = true;
    _suspended = pause;
    _update();
    await _run(() async {
      try {
        if (_closed || recording) return;
        await interruptSpeech?.call();
        if (_closed || recording) return;
        if (_active != this) await _active?._release();
        if (_closed) return;
        if (failed) await _release();
        failed = false;
        if (_active != this) {
          _active = this;
          if (voice.remote) {
            _temporary = await voice.download!();
            if (_closed) {
              await _release();
              return;
            }
          }
          final path = _temporary?.path ?? voice.path;
          if (path != null &&
              (!await File(path).exists() || await File(path).length() < 32)) {
            throw StateError('Missing file');
          }
          final p = _engine ??= AudioPlayer();
          _streams.add(
            p.onPositionChanged.listen((value) {
              final ms = value.inMilliseconds.clamp(0, duration);
              if ((ms - position).abs() >= 100) {
                position = ms;
                _update();
              }
            }, onError: _error),
          );
          _streams.add(
            p.onPlayerComplete.listen((_) {
              playing = false;
              position = 0;
              _update();
            }, onError: _error),
          );
          await p.setReleaseMode(ReleaseMode.stop);
          await p.setSource(
            path == null
                ? AssetSource('audio/${voice.id}.mp3')
                : DeviceFileSource(path),
          );
        }
        if (_closed) return;
        final p = _engine!;
        if (target != null) {
          await p.seek(Duration(milliseconds: target));
          position = target;
        } else if (playing || pause) {
          await p.pause();
        } else if (!_suspended) {
          await p.resume();
        }
        if (_suspended && p.state == PlayerState.playing) await p.pause();
        playing = p.state == PlayerState.playing;
      } catch (e) {
        _error(e);
        await _release();
      } finally {
        busy = false;
        _update();
      }
    });
  }

  @override
  void dispose() {
    _closed = true;
    unawaited(_run(_release));
    super.dispose();
  }
}
