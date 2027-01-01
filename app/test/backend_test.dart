import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:voicemap/features/library.dart';
import 'package:voicemap/models/geo.dart';
import 'package:voicemap/models/voice.dart';
import 'package:voicemap/repositories/emulator.dart';

void main() {
  late Directory dir;
  late HttpServer server;
  late EmulatorApi api;
  late Voice draft;
  late List<String> calls;
  bool failAuth = false, failUpload = false, done = false, disconnect = false;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('vm-test');
    final file = File('${dir.path}/sample.m4a');
    await file.writeAsBytes([
      0,
      0,
      0,
      32,
      ...ascii.encode('ftyp'),
      ...List.filled(100, 0),
    ]);
    draft = Voice.local(
      id: 'd1234567890123456',
      title: 'test',
      path: file.path,
      duration: 1000,
      created: DateTime.utc(2026),
    );
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    api = EmulatorApi(
      dir,
      host: '127.0.0.1',
      authPort: server.port,
      functionsPort: server.port,
    );
    calls = [];
    failAuth = failUpload = done = disconnect = false;
    server.listen((r) async {
      final action = r.uri.pathSegments.last;
      calls.add(action);
      await r.drain<void>();
      final response = r.response;
      response.headers.contentType = ContentType.json;
      Object body = {};
      if (action == 'accounts:signUp') {
        if (failAuth) {
          response.statusCode = 401;
        }
        body = {'idToken': 'fixture', 'refreshToken': 'test-refresh'};
      } else if (action == 'token') {
        body = {'id_token': 'fixture', 'refresh_token': 'test-refresh'};
      } else if (r.headers.value('authorization') != 'Bearer fixture') {
        response.statusCode = 401;
      } else if (action == 'check') {
        body = {'done': done, 'id': 'sample'};
      } else if (action == 'submit') {
        if (failUpload) {
          response.statusCode = 503;
        } else {
          done = true;
          if (disconnect) {
            // The server committed the object, but the acknowledgement was lost.
            final socket = await response.detachSocket(writeHeaders: false);
            socket.destroy();
            return;
          }
        }
        body = {'id': 'sample'};
      } else if (action == 'mine' || action == 'nearby') {
        body = {'items': []};
      }
      response.write(jsonEncode(body));
      await response.close();
    });
  });
  tearDown(() async {
    api.close();
    await server.close(force: true);
    await dir.delete(recursive: true);
  });
  test('standalone is default and external Firebase hosts are rejected', () {
    expect(emulatorMode, isFalse);
    expect(Library([]).api, isNull);
    expect(
      () => EmulatorApi(dir, host: 'example.org'),
      throwsA(isA<LocalFailure>()),
    );
    expect(calls, isEmpty);
  });
  test(
    'mock HTTP: sign-in on demand, shared requests, refresh after restart',
    () async {
      expect(calls, isEmpty);
      await Future.wait([api.list(), api.list(area: Area.sample)]);
      expect(calls.where((c) => c == 'accounts:signUp'), hasLength(1));
      api.close();
      api = EmulatorApi(
        dir,
        host: '127.0.0.1',
        authPort: server.port,
        functionsPort: server.port,
      );
      await api.list();
      expect(calls.where((c) => c == 'token'), hasLength(1));
      expect(calls.where((c) => c == 'accounts:signUp'), hasLength(1));
    },
  );
  test('mock HTTP: auth failure is visible and retry succeeds', () async {
    failAuth = true;
    final vm = Library([], api: api);
    await vm.discover();
    expect(vm.areaFailed, isTrue);
    expect(calls, ['accounts:signUp']);
    failAuth = false;
    await vm.discover();
    expect(vm.areaFailed, isFalse);
    vm.dispose();
  });
  test(
    'lost upload acknowledgement retries by lookup without resending audio',
    () async {
      final vm = Library([], api: api, saved: [draft]);
      disconnect = true;
      await vm.submit(draft, 'Story');
      expect(vm.failedId, draft.id);
      expect(done, true);
      expect(await File(draft.path!).exists(), true);
      disconnect = false;
      await vm.submit(draft, 'Story');
      expect(vm.sent[draft.id], 'sample');
      expect(calls.where((v) => v == 'submit'), hasLength(1));
      expect(calls.where((v) => v == 'check'), hasLength(2));
      vm.dispose();
    },
  );
  test(
    'mock HTTP: failed submission keeps draft, retry and duplicate taps send once',
    () async {
      failUpload = true;
      final vm = Library([], api: api, saved: [draft]);
      await vm.submit(draft, 'Story');
      expect(vm.failedId, draft.id);
      expect(await File(draft.path!).exists(), isTrue);
      failUpload = false;
      await Future.wait([vm.submit(draft, 'Story'), vm.submit(draft, 'Story')]);
      expect(vm.progress, 1);
      expect(vm.sent[draft.id], 'sample');
      await api.submit(draft, Area.sample, 'Story', (_) {});
      expect(calls.where((v) => v == 'submit'), hasLength(2));
      expect(vm.drafts.single, draft);
      vm.dispose();
    },
  );
  test(
    'missing file and unsupported category reject before authentication',
    () async {
      await expectLater(
        api.submit(draft, Area.sample, 'invalid', (_) {}),
        throwsA(isA<LocalFailure>()),
      );
      await File(draft.path!).delete();
      await expectLater(
        api.submit(draft, Area.sample, 'Place', (_) {}),
        throwsA(isA<LocalFailure>()),
      );
      expect(calls, isEmpty);
    },
  );
}
