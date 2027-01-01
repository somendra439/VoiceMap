import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../models/geo.dart';
import '../models/voice.dart';

const emulatorMode = kDebugMode && bool.fromEnvironment('FIREBASE_EMULATORS');
typedef Json = Map<String, dynamic>;

class LocalFailure implements Exception {
  const LocalFailure(this.status);
  final int status;
  @override
  String toString() => 'Emulator request failed ($status)';
}

/// No automatic sign-in, redirects, system proxy or cloud fallback.
class EmulatorApi {
  EmulatorApi(
    this.root, {
    this.host = const String.fromEnvironment(
      'EMULATOR_HOST',
      defaultValue: '10.0.2.2',
    ),
    this.authPort = const int.fromEnvironment('AUTH_PORT', defaultValue: 9099),
    this.functionsPort = const int.fromEnvironment(
      'FUNCTIONS_PORT',
      defaultValue: 5001,
    ),
  }) {
    if (!['10.0.2.2', '127.0.0.1'].contains(host) ||
        [authPort, functionsPort].any((p) => p < 1 || p > 65535)) {
      throw const LocalFailure(400);
    }
  }
  final Directory root;
  final String host;
  final int authPort, functionsPort;
  late final _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 6)
    ..findProxy = (_) => 'DIRECT';
  String? _idToken;
  DateTime _expires = DateTime(1970);
  Future<String>? _signing;
  final _uploading = <String, Future<String>>{};
  File get _session => File('${root.path}/emulator-$authPort.session');
  Uri _endpoint(String path) => Uri.parse(
    'http://$host:$functionsPort/demo-voicemap/us-central1/api/$path',
  );
  void close() => _client.close(force: true);

  Future<HttpClientResponse> _request(
    Uri uri, {
    Json? data,
    String? token,
    File? file,
    Map<String, String>? headers,
    void Function(double)? progress,
  }) async {
    final request = await _client.postUrl(uri);
    request.followRedirects = false;
    if (token != null) request.headers.set('Authorization', 'Bearer $token');
    headers?.forEach((k, v) => request.headers.set(k, v));
    if (file == null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(data ?? {}));
    } else {
      request.headers.contentType = ContentType('audio', 'mp4');
      final size = await file.length();
      request.contentLength = size;
      int sent = 0;
      try {
        await for (final bytes in file.openRead()) {
          request.add(bytes);
          await request.flush().timeout(const Duration(seconds: 12));
          sent += bytes.length;
          progress?.call(sent / size);
        }
      } catch (_) {
        request.abort();
        rethrow;
      }
    }
    final response = await request.close().timeout(
      Duration(
        seconds:
            uri.path.endsWith('/transcribe') || uri.path.endsWith('/insights')
            ? 125
            : 40,
      ),
      onTimeout: () {
        request.abort();
        throw const LocalFailure(408);
      },
    );
    if (response.statusCode != 200) {
      await response.drain<void>().timeout(const Duration(seconds: 5));
      if (response.statusCode == 401) _idToken = null;
      throw LocalFailure(response.statusCode);
    }
    return response;
  }

  Future<Json> _read(Future<HttpClientResponse> request) async {
    final response = await request;
    final body = await utf8.decoder
        .bind(response)
        .join()
        .timeout(const Duration(seconds: 12));
    return jsonDecode(body) as Json;
  }

  Future<String> _auth() {
    if (_idToken != null && DateTime.now().isBefore(_expires)) {
      return Future.value(_idToken);
    }
    return _signing ??= _login().whenComplete(() => _signing = null);
  }

  Future<String> _login() async {
    final base = 'http://$host:$authPort';
    Json? result;
    if (await _session.exists()) {
      try {
        result = await _read(
          _request(
            Uri.parse(
              '$base/securetoken.googleapis.com/v1/token?key=demo-only',
            ),
            data: {
              'grant_type': 'refresh_token',
              'refresh_token': await _session.readAsString(),
            },
          ),
        );
      } on LocalFailure catch (e) {
        if (e.status != 400) rethrow;
        await _session.delete();
      }
    }
    result ??= await _read(
      _request(
        Uri.parse(
          '$base/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo-only',
        ),
        data: {'returnSecureToken': true},
      ),
    );
    final id = (result['idToken'] ?? result['id_token']) as String;
    final refresh =
        (result['refreshToken'] ?? result['refresh_token']) as String;
    await _session.writeAsString(refresh, flush: true);
    await _read(_request(_endpoint('session'), token: id));
    _expires = DateTime.now().add(const Duration(minutes: 50));
    return _idToken = id;
  }

  Future<Json> _call(
    String path, {
    Json? data,
    Map<String, String>? headers,
  }) async => _read(
    _request(
      _endpoint(path),
      data: data,
      token: await _auth(),
      headers: headers,
    ),
  );

  Future<String> submit(
    Voice draft,
    Area area,
    String category,
    void Function(double) progress,
  ) {
    return _uploading.putIfAbsent(
      draft.id,
      () => _send(draft, area, category, progress).whenComplete(() {
        // Returning remove() here would await this same in-flight future.
        _uploading.remove(draft.id);
      }),
    );
  }

  Future<String> _send(
    Voice draft,
    Area area,
    String category,
    void Function(double) progress,
  ) async {
    if (!draft.local ||
        draft.milliseconds < 1 ||
        draft.milliseconds > 60000 ||
        !RegExp(r'^d[0-9]{12,20}$').hasMatch(draft.id) ||
        !['Story', 'Place', 'Thought'].contains(category)) {
      throw const LocalFailure(400);
    }
    final file = File(draft.path!);
    if (!file.path.endsWith('.m4a') ||
        !await file.exists() ||
        await file.length() < 32 ||
        await file.length() > 1048576) {
      throw const LocalFailure(400);
    }
    final head = await file.openRead(4, 8).expand((b) => b).toList();
    if (!listEquals(head, ascii.encode('ftyp'))) throw const LocalFailure(400);
    final headers = {'X-Draft': draft.id};
    final check = await _call('check', headers: headers);
    if (check['done'] == true) return check['id'];
    headers.addAll({
      'X-Lat': '${area.latitude}',
      'X-Lon': '${area.longitude}',
      'X-Category': category,
    });
    return (await _read(
      _request(
        _endpoint('submit'),
        token: await _auth(),
        file: file,
        headers: headers,
        progress: progress,
      ),
    ))['id'];
  }

  Future<List<Voice>> list({Area? area}) async {
    final result = await _call(
      area == null ? 'mine' : 'nearby',
      data: area == null ? null : {'lat': area.latitude, 'lon': area.longitude},
    );
    return [
      for (final item in result['items'] as List)
        Voice.emulated(
          item,
          download: () => _download(item['id']),
          insights: area == null
              ? ({original, correction, revision}) => _call(
                  correction == null ? 'insights' : 'review',
                  data: {
                    'id': item['id'],
                    'revision': revision,
                    if (correction != null) ...{
                      'confirmed': true,
                      'original': original,
                      'reviewedTranscript': correction,
                    },
                  },
                )
              : null,
          speech: area == null
              ? (request) => _call(
                  request ? 'transcribe' : 'transcript',
                  data: {'id': item['id'], if (request) 'consent': true},
                )
              : null,
          report: () =>
              _call('report', data: {'id': item['id'], 'reason': 'unsafe'}),
        ),
    ];
  }

  Future<void> delete(String id) => _call('delete', data: {'id': id});

  Future<File> _download(String id) async {
    final response = await _request(
      _endpoint('audio'),
      token: await _auth(),
      data: {'id': id},
    );
    final file = File(
      '${root.path}/play-${DateTime.now().microsecondsSinceEpoch}.m4a',
    );
    try {
      await response
          .timeout(const Duration(seconds: 12))
          .pipe(file.openWrite());
      return file;
    } catch (_) {
      if (await file.exists()) await file.delete();
      rethrow;
    }
  }
}
