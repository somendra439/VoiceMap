import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voicemap/features/capture.dart';
import 'package:voicemap/features/playback.dart';
import 'package:voicemap/models/voice.dart';
import 'package:voicemap/repositories/drafts.dart';

class TestMic implements Mic {
  TestMic(this.store);
  final DraftStore store;
  bool allowed = true;
  int starts = 0, stops = 0, length = 2550, amplitude = 8192;
  @override
  Future<bool> permission() async => allowed;
  @override
  Future<void> start() async {
    starts++;
    await store.pending.writeAsBytes(List.filled(64, 1));
  }

  @override
  Future<List<int>> sample() async => [length, amplitude];
  @override
  Future<int> stop() async {
    stops++;
    return length;
  }

  @override
  Future<void> cancel() async {}
}

class TestPlayer implements AudioPlayer {
  final ticks = StreamController<Duration>.broadcast(sync: true);
  final complete = StreamController<void>.broadcast(sync: true);
  @override
  Stream<Duration> get onPositionChanged => ticks.stream;
  @override
  Stream<void> get onPlayerComplete => complete.stream;
  @override
  PlayerState state = PlayerState.stopped;
  @override
  Future<void> setReleaseMode(ReleaseMode releaseMode) async {}
  @override
  Future<void> setSource(Source source) async {}
  @override
  Future<void> seek(Duration position) async {
    ticks.add(position);
  }

  @override
  Future<void> pause() async {
    state = PlayerState.paused;
  }

  @override
  Future<void> resume() async {
    state = PlayerState.playing;
  }

  @override
  Future<void> dispose() async {
    state = PlayerState.disposed;
    await ticks.close();
    await complete.close();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  late DraftStore store;
  late TestMic mic;
  late Capture capture;
  setUp(() async {
    store = DraftStore(await Directory.systemTemp.createTemp('vm_test_'));
    mic = TestMic(store);
    capture = Capture(store, mic: mic);
  });
  tearDown(() async {
    capture.dispose();
    await Playback.stopAll();
    await store.root.delete(recursive: true);
  });
  test('permission denial creates no recording and supports retry', () async {
    mic.allowed = false;
    await capture.start();
    expect(capture.stage, Stage.error);
    expect(mic.starts, 0);
    expect(await store.pending.exists(), false);
    mic.allowed = true;
    await capture.start();
    expect(capture.stage, Stage.recording);
  });
  test(
    'restart completes interrupted save after audio rename exactly once',
    () async {
      await capture.start();
      await capture.stop();
      final saved = (await capture.save())!;
      final sidecar = File('${store.root.path}/${saved.id}.json');
      await sidecar.rename('${store.root.path}/${saved.id}.tmp');
      final reopened = DraftStore(store.root);
      expect((await reopened.restore()).single.id, saved.id);
      expect(
        (await reopened.restore()).single.milliseconds,
        saved.milliseconds,
      );
      expect(await File(saved.path!).length(), 64);
      expect(await sidecar.exists(), true);
    },
  );
  test('restart recovers a journal flushed before the audio move', () async {
    await capture.start();
    await capture.stop();
    final saved = (await capture.save())!;
    await File(
      '${store.root.path}/${saved.id}.json',
    ).rename('${store.root.path}/${saved.id}.tmp');
    await File(saved.path!).rename(store.pending.path);
    expect((await DraftStore(store.root).restore()).single.id, saved.id);
    expect(await File(saved.path!).length(), 64);
    expect(await store.pending.exists(), false);
  });
  test(
    'unpaired audio and broken journals are preserved but never listed',
    () async {
      final audio = File('${store.root.path}/d111.m4a');
      await audio.writeAsBytes(List.filled(64, 1));
      await File('${store.root.path}/d111.tmp').writeAsString('{');
      expect(await store.restore(), isEmpty);
      expect(await audio.exists(), true);
    },
  );
  test(
    'mismatched preview cannot inherit an unfinished draft identity',
    () async {
      await capture.start();
      await capture.stop();
      final saved = (await capture.save())!;
      await File(
        '${store.root.path}/${saved.id}.json',
      ).rename('${store.root.path}/${saved.id}.tmp');
      await File(saved.path!).rename(store.pending.path);
      await store.pending.writeAsBytes(List.filled(100, 2));
      expect(await store.restore(), isEmpty);
      expect(await File(saved.path!).exists(), false);
      final preserved = await store.root
          .list()
          .where((f) => f.path.endsWith('.m4a'))
          .single;
      expect(await File(preserved.path).length(), 100);
    },
  );
  test(
    'legacy interrupted save recovers only with matching named audio',
    () async {
      await File(
        '${store.root.path}/d101.m4a',
      ).writeAsBytes(List.filled(64, 1));
      await File('${store.root.path}/d101.tmp').writeAsString(
        '{"id":"d101","file":"d101.m4a","title":"Fixture","ms":1200,"status":"local","created":"2026-01-01T00:00:00Z"}',
      );
      expect((await store.restore()).single.id, 'd101');
      expect(await File('${store.root.path}/d101.tmp').exists(), false);
    },
  );
  test(
    'single session and single save, persisted across reopen and deleted',
    () async {
      final states = <Stage>[];
      capture.addListener(() {
        if (states.lastOrNull != capture.stage) states.add(capture.stage);
      });
      await Future.wait([capture.start(), capture.start()]);
      expect(mic.starts, 1);
      expect(await capture.save(), isNull);
      await capture.stop();
      await capture.stop();
      expect(mic.stops, 1);
      final saved = await Future.wait([capture.save(), capture.save()]);
      expect(saved.whereType<Voice>(), hasLength(1));
      expect(states, [
        Stage.requestingPermission,
        Stage.recording,
        Stage.processing,
        Stage.preview,
        Stage.saving,
        Stage.idle,
      ]);
      final reopened = DraftStore(store.root);
      final item = (await reopened.restore()).single;
      expect(item.id, saved.first!.id);
      expect(item.milliseconds, 2550);
      expect(item.local, isTrue);
      expect(item.transcript, isEmpty);
      expect(await File(item.path!).exists(), true);
      await reopened.delete(item);
      expect(await reopened.restore(), isEmpty);
      expect(await store.root.list().isEmpty, true);
    },
  );
  test('capture follows mock elapsed time and stops at the limit', () async {
    final level = Completer<void>(), ready = Completer<void>();
    capture.addListener(() {
      if (capture.levels.last > 0 && !level.isCompleted) level.complete();
      if (capture.stage == Stage.preview && !ready.isCompleted) {
        ready.complete();
      }
    });
    await capture.start();
    await level.future.timeout(const Duration(seconds: 3));
    expect(capture.elapsed, 2550);
    expect(capture.levels.last, closeTo(.5, .01));
    mic.length = 60000;
    await ready.future.timeout(const Duration(seconds: 3));
    expect(capture.preview!.milliseconds, 60000);
    expect(mic.stops, 1);
  });
  test('native interruption moves to preview without resuming', () async {
    mic.amplitude = -1;
    final ready = Completer<void>();
    capture.addListener(() {
      if (capture.stage == Stage.preview) ready.complete();
    });
    await capture.start();
    await ready.future.timeout(const Duration(seconds: 3));
    expect(mic.starts, 1);
    expect(mic.stops, 1);
  });
  test('empty or overlong media cannot be saved', () async {
    for (final length in [0, 60001]) {
      mic.length = length;
      await capture.start();
      await capture.stop();
      expect(capture.stage, Stage.error);
      expect(await capture.save(), isNull);
      expect(await store.pending.exists(), false);
    }
  });
  test('cancel, discard and startup cleanup remove temporary files', () async {
    await capture.start();
    await capture.discard();
    expect(capture.stage, Stage.idle);
    expect(await store.pending.exists(), false);
    await capture.start();
    await capture.stop();
    await capture.discard();
    expect(await store.pending.exists(), false);
    await store.pending.writeAsString('abandoned');
    // Unpaired named audio is preserved separately from unsaved previews.
    await store.restore();
    expect(await store.root.list().isEmpty, true);
  });
  test(
    'missing file is recoverable without losing the delete action',
    () async {
      await capture.start();
      await capture.stop();
      final draft = (await capture.save())!;
      await File(draft.path!).delete();
      final item = (await store.restore()).single;
      final audio = Playback(item);
      await audio.toggle();
      expect(audio.failed, true);
      expect(audio.playing, false);
      audio.dispose();
      await store.delete(item);
      expect(await store.restore(), isEmpty);
    },
  );
  test('failed save keeps preview available for retry', () async {
    await capture.start();
    await capture.stop();
    await store.pending.writeAsBytes([]);
    expect(await capture.save(), isNull);
    expect(capture.stage, Stage.error);
    expect(capture.preview, isNotNull);
    await store.pending.writeAsBytes(List.filled(64, 1));
    expect(await capture.save(), isNotNull);
    expect(await store.restore(), hasLength(1));
  });

  test(
    'truncated audio and malformed metadata do not break other drafts',
    () async {
      await capture.start();
      await capture.stop();
      final draft = (await capture.save())!;
      await File(draft.path!).writeAsBytes([1]);
      await File('${store.root.path}/d55.json').writeAsString('{');
      final item = (await store.restore()).single;
      final audio = Playback(item);
      await audio.toggle();
      expect(audio.failed, isTrue);
      audio.dispose();
      await store.delete(item);
      expect(await store.restore(), isEmpty);
    },
  );

  test(
    'starting a second player releases the first and mic start releases both',
    () async {
      final sample = Voice.fromJson({
        'id': 'sample',
        'title': 'Example',
        'seconds': 4,
        'category': 'Story',
        'tags': <String>[],
        'transcript': 'Example',
      });
      final first = Playback(sample, engine: TestPlayer());
      final second = Playback(sample, engine: TestPlayer());
      await Future.wait([first.toggle(), second.toggle()]);
      expect(first.playing, isFalse);
      expect(second.playing, isTrue);
      await capture.start();
      expect(second.playing, isFalse);
      expect(capture.stage, Stage.recording);
      first.dispose();
      second.dispose();
    },
  );

  test('play, pause, seek, resume, completion and mic handoff', () async {
    await capture.start();
    await capture.stop();
    final engine = TestPlayer();
    final audio = Playback(capture.preview!, engine: engine);
    await audio.toggle();
    expect(audio.playing, true);
    engine.ticks.add(const Duration(seconds: 1));
    expect(audio.position, 1000);
    await audio.toggle();
    expect(audio.playing, false);
    await audio.seek(2100);
    expect(audio.position, 2100);
    await audio.toggle();
    expect(audio.playing, true);
    engine.complete.add(null);
    expect(audio.playing, false);
    expect(audio.position, 0);
    await audio.toggle();
    await capture.discard();
    expect(engine.state, PlayerState.disposed);
    expect(audio.playing, false);
    audio.dispose();
  });
}
