import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'playback.dart';

enum SpeechStage {
  idle,
  initializing,
  ready,
  speaking,
  stopping,
  unavailable,
  error,
}

class Speech extends ChangeNotifier with WidgetsBindingObserver {
  Speech() {
    WidgetsBinding.instance.addObserver(this);
  }
  static const channel = MethodChannel('voicemap/speech');
  static int _serial = 0;
  static Speech? _owner;
  SpeechStage stage = SpeechStage.idle;
  String? message, activeLabel;
  int? latency;
  String? _id;
  bool _closed = false;
  Timer? _monitor;
  List<Map>? _voices;
  bool get busy => _id != null || stage == SpeechStage.stopping;

  static String? select(List<Map> voices, String language) {
    final choices = voices
        .where(
          (v) =>
              v['language'] == language &&
              v['name'] is String &&
              v['offline'] == true &&
              v['installed'] == true,
        )
        .toList();
    int rank(Map voice) =>
        (voice['country'] == 'IN' ? 10000 : 0) +
        (voice['quality'] as int? ?? 0);
    choices.sort((a, b) => rank(b).compareTo(rank(a)));
    return choices.isEmpty ? null : choices.first['name'] as String;
  }

  void _update(SpeechStage next, [String? note]) {
    stage = next;
    message = note;
    if (!_closed) notifyListeners();
  }

  void _finish(SpeechStage next, [String? note]) {
    _monitor?.cancel();
    _id = null;
    activeLabel = null;
    if (_owner == this) Playback.interruptSpeech = null;
    _update(next, note);
  }

  Future<void> _event(MethodCall event) async {
    if (_closed || _id == null || event.arguments['id'] != _id) return;
    switch (event.method) {
      case 'started':
        latency = event.arguments['elapsedMs'];
        _update(SpeechStage.speaking);
      case 'completed':
        _finish(SpeechStage.ready, 'Speech finished');
      case 'stopped':
        _finish(SpeechStage.ready, 'Speech stopped');
      case 'error':
        _voices = null;
        _finish(
          SpeechStage.error,
          'Speech failed. Check the installed voice and try again.',
        );
    }
  }

  Future<void> listen({
    required String text,
    required String language,
    required double speed,
    required String label,
    Future<bool> Function()? authorize,
  }) async {
    if (_closed || busy) return;
    if (Playback.recording || text.trim().isEmpty || text.length > 500) {
      _update(
        SpeechStage.unavailable,
        Playback.recording
            ? 'Finish recording before listening.'
            : 'This text cannot be read aloud.',
      );
      return;
    }
    final id = 'speech-${DateTime.now().microsecondsSinceEpoch}-${++_serial}';
    _id = id;
    activeLabel = label;
    latency = null;
    _update(SpeechStage.initializing);
    try {
      if (_owner != this) {
        await _owner?.stop();
        if (_id != id) return;
        _owner = this;
        channel.setMethodCallHandler(_event);
      }
      Playback.interruptSpeech = stop;
      _voices ??= await channel.invokeListMethod<Map>('initialize') ?? [];
      if (_id != id) return;
      final voice = select(_voices!, language);
      if (voice == null) {
        _voices = null;
        _finish(
          SpeechStage.unavailable,
          'No installed offline ${language == "hi" ? "Hindi" : "English"} voice. Check voice data in Android text-to-speech settings.',
        );
        return;
      }
      if (authorize != null && !await _authorized(authorize)) {
        if (_id == id) {
          _finish(
            SpeechStage.unavailable,
            'Cannot verify these insights. Reopen the recording.',
          );
        }
        return;
      }
      if (_id != id) return;
      await Playback.beginSpeech(() async {
        if (_id != id || _closed) return;
        await channel.invokeMethod<void>('speak', {
          'id': id,
          'voice': voice,
          'language': language,
          'speed': speed,
          'text': text,
        });
      });
      if (_id != id) return;
      if (Playback.recording) {
        await stop();
        return;
      }
      if (authorize != null) {
        // Check ownership and revision while speaking. Progress comes only from Android.
        _monitor = Timer.periodic(const Duration(seconds: 3), (timer) async {
          final valid = await _authorized(authorize);
          if (!valid && _id == id) await stop();
        });
      }
    } on PlatformException catch (e) {
      if (_id != id) return;
      _voices = null;
      if (e.code == 'voice' || e.code == 'engine') {
        _finish(
          SpeechStage.unavailable,
          'Offline speech unavailable. Check Android text-to-speech settings and installed voices.',
        );
      } else {
        _finish(
          SpeechStage.error,
          'Speech could not start. Check audio access and retry.',
        );
      }
    } catch (_) {
      if (_id == id) {
        _finish(
          SpeechStage.unavailable,
          'Offline speech is unavailable on this device.',
        );
      }
    }
  }

  Future<bool> _authorized(Future<bool> Function() verify) async {
    try {
      return await verify().timeout(const Duration(seconds: 2));
    } catch (_) {
      return false;
    }
  }

  Future<void> stop() async {
    if (_id == null) return;
    _id = null;
    _monitor?.cancel();
    _update(SpeechStage.stopping);
    try {
      if (_owner == this) await channel.invokeMethod<void>('stop');
      _finish(SpeechStage.ready, 'Speech stopped');
    } catch (_) {
      _finish(SpeechStage.error, 'Could not stop speech.');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) unawaited(stop());
  }

  @override
  void dispose() {
    _closed = true;
    _monitor?.cancel();
    _id = null;
    WidgetsBinding.instance.removeObserver(this);
    if (_owner == this) {
      _owner = null;
      Playback.interruptSpeech = null;
      channel.setMethodCallHandler(null);
      unawaited(
        channel.invokeMethod<void>('release').catchError((Object _) {}),
      );
    }
    super.dispose();
  }
}
