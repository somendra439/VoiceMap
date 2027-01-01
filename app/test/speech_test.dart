import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voicemap/features/speech.dart';
import 'package:voicemap/features/playback.dart';
import 'package:voicemap/models/voice.dart';
import 'audio_test.dart' show TestPlayer;

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const voice = {
    'language': 'en',
    'country': 'IN',
    'name': 'test',
    'offline': true,
    'installed': true,
  };
  late Speech speech;
  late List<MethodCall> calls;
  const text = 'Hello from the station.';
  Future<void> listen({
    String language = 'en',
    Future<bool> Function()? authorize,
  }) => speech.listen(
    text: text,
    language: language,
    speed: 1.25,
    label: 'sample',
    authorize: authorize,
  );
  String getId() => calls.lastWhere((c) => c.method == 'speak').arguments['id'];
  Future<void> event(String method, String id) async {
    await messenger.handlePlatformMessage(
      Speech.channel.name,
      Speech.channel.codec.encodeMethodCall(
        MethodCall(method, {'id': id, 'elapsedMs': 55}),
      ),
      (_) {},
    );
  }

  setUp(() {
    calls = [];
    speech = Speech();
    messenger.setMockMethodCallHandler(Speech.channel, (c) async {
      calls.add(c);
      if (c.method == 'initialize') return [voice];
      return null;
    });
  });
  tearDown(() {
    speech.dispose();
    Playback.recording = false;
    messenger.setMockMethodCallHandler(Speech.channel, null);
  });
  test('offline and installed are mandatory, India preferred', () {
    final options = [
      {...voice, 'name': 'other', 'country': 'US', 'quality': 500},
      {...voice, 'name': 'online', 'offline': false},
      {...voice, 'name': 'download', 'installed': false},
    ];
    expect(Speech.select(options, 'en'), 'other');
    expect(Speech.select([...options, voice], 'en'), 'test');
    expect(Speech.select(options, 'hi'), isNull);
    expect(
      Speech.select([
        {'language': 'en', 'name': 'unknown'},
      ], 'en'),
      isNull,
    );
  });
  test(
    'lazy start, exact text, duplicate taps, real event ordering and reuse',
    () async {
      expect(calls, isEmpty);
      await Future.wait([listen(), listen()]);
      expect(calls.map((e) => e.method), ['initialize', 'speak']);
      expect(calls.last.arguments['text'], text);
      expect(calls.last.arguments['speed'], 1.25);
      final id = getId();
      expect(speech.stage, SpeechStage.initializing);
      await event('started', id);
      expect(speech.stage, SpeechStage.speaking);
      await event('completed', id);
      expect(speech.stage, SpeechStage.ready);
      await listen();
      expect(getId(), isNot(id));
      await event('started', getId());
      await event('completed', id);
      expect(speech.stage, SpeechStage.speaking);
      await speech.stop();
      expect(calls.last.method, 'stop');
      expect(calls.where((c) => c.method == 'initialize'), hasLength(1));
    },
  );
  test('missing engine fails closed', () async {
    messenger.setMockMethodCallHandler(
      Speech.channel,
      (c) async => throw PlatformException(code: 'engine'),
    );
    await listen();
    expect(speech.stage, SpeechStage.unavailable);
  });
  test('unsupported language cannot fall back to English', () async {
    await listen(language: 'hi');
    expect(speech.stage, SpeechStage.unavailable);
    expect(calls, hasLength(1));
  });
  test(
    'speech blocked during capture, stops for player and mic handoff',
    () async {
      Playback.recording = true;
      await listen();
      expect(calls, isEmpty);
      Playback.recording = false;
      final audio = Playback(
        Voice.fromJson({
          'id': 'sample',
          'title': 'Fixture',
          'seconds': 4,
          'category': 'Story',
          'tags': <String>[],
          'transcript': text,
        }),
        engine: TestPlayer(),
      );
      await audio.toggle();
      expect(audio.playing, isTrue);
      await listen();
      expect(audio.playing, isFalse);
      await Playback.stopAll();
      expect(calls.last.method, 'stop');
      await listen();
      final next = Playback(audio.voice, engine: TestPlayer());
      await next.toggle();
      expect(calls.last.method, 'stop');
      expect(next.playing, isTrue);
      audio.dispose();
      next.dispose();
    },
  );
  test('background cancels pending authorization and stale callback', () async {
    final check = Completer<bool>();
    final work = listen(authorize: () => check.future);
    await Future<void>.delayed(Duration.zero);
    speech.didChangeAppLifecycleState(AppLifecycleState.paused);
    check.complete(true);
    await work;
    expect(calls.where((c) => c.method == 'speak'), isEmpty);
    expect(speech.busy, isFalse);
  });
  test('errors and noisy stop release speech state', () async {
    await listen();
    await event('error', getId());
    expect(speech.stage, SpeechStage.error);
    await listen();
    await event('stopped', getId());
    expect(speech.busy, isFalse);
  });
}
