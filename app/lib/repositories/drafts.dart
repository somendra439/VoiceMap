import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import '../models/voice.dart';

const microphone = MethodChannel('voicemap/mic');

class DraftStore {
  DraftStore(this.root);
  final Directory root;
  static Future<DraftStore> open() async {
    final path = await microphone.invokeMethod<String>('directory');
    return DraftStore(Directory(path!));
  }

  File get pending => File('${root.path}/pending.m4a');
  File _audio(String id) => File('${root.path}/$id.m4a');
  File _index(String id) => File('${root.path}/$id.json');
  final _id = RegExp(r'^d[0-9]+$');

  Future<Map<String, dynamic>?> _metadata(File file, String id) async {
    try {
      final data = jsonDecode(await file.readAsString());
      if (data is! Map<String, dynamic> ||
          data['id'] != id ||
          data['file'] != '$id.m4a' ||
          data['status'] != 'local' ||
          data['title'] is! String ||
          data['ms'] is! int ||
          data['ms'] <= 0 ||
          data['ms'] > 60000 ||
          data['created'] is! String ||
          DateTime.tryParse(data['created']) == null) {
        return null;
      }
      return data;
    } on FormatException {
      return null;
    }
  }

  // A flushed .tmp records explicit Save intent. The previous format wrote
  // no size or modification time, so it can only recover a matching named file.
  Future<void> _recover(List<File> journals) async {
    for (final journal in journals) {
      final id = journal.uri.pathSegments.last.split('.').first;
      final index = _index(id);
      if (await index.exists()) continue;
      final data = await _metadata(journal, id);
      if (data == null) continue;
      final audio = _audio(id);
      if (!await audio.exists()) {
        if (journals.length != 1 || !await pending.exists()) continue;
        final stat = await pending.stat();
        if (stat.size < 32 ||
            data['bytes'] != stat.size ||
            data['modified'] != stat.modified.microsecondsSinceEpoch) {
          continue;
        }
        await pending.rename(audio.path);
      }
      final size = await audio.length();
      if (size < 32 || (data.containsKey('bytes') && data['bytes'] != size)) {
        continue;
      }
      await journal.rename(index.path);
    }
    if (await pending.exists()) {
      if (journals.isEmpty) {
        await discard(); // An unsaved preview, never a named draft.
      } else {
        // Never attach an unrelated preview to an ambiguous transaction.
        final aside = File(
          '${root.path}/unmatched-${DateTime.now().microsecondsSinceEpoch}.m4a',
        );
        if (await aside.exists()) {
          throw StateError('Cannot preserve incomplete save');
        }
        await pending.rename(aside.path);
      }
    }
  }

  Future<List<Voice>> restore() async {
    await root.create(recursive: true);
    final journals = <File>[];
    await for (final entry in root.list(followLinks: false)) {
      if (entry is! File) continue;
      final name = entry.uri.pathSegments.last;
      if (RegExp(r'^d[0-9]+[.]tmp$').hasMatch(name)) journals.add(entry);
      if (RegExp(r'^play-[0-9]+[.]m4a$').hasMatch(name)) await entry.delete();
    }
    await _recover(journals);
    final drafts = <Voice>[];
    await for (final entry in root.list(followLinks: false)) {
      if (entry is! File) continue;
      final name = entry.uri.pathSegments.last;
      final id = name.split('.').first;
      if (!_id.hasMatch(id) || name != '$id.json') continue;
      final data = await _metadata(entry, id);
      if (data == null) continue;
      drafts.add(
        Voice.local(
          id: id,
          title: data['title'],
          path: _audio(id).path,
          duration: data['ms'],
          created: DateTime.parse(data['created']),
        ),
      );
    }
    return drafts..sort((a, b) => b.created!.compareTo(a.created!));
  }

  Future<void> discard() async {
    if (await pending.exists()) await pending.delete();
  }

  Future<Voice> save(int ms) async {
    final stat = await pending.stat();
    if (ms <= 0 || ms > 60000 || stat.size < 32) {
      throw StateError('Invalid recording');
    }
    final now = DateTime.now();
    final id = 'd${now.microsecondsSinceEpoch}';
    final title = 'Voice · ${now.toString().substring(0, 16)}';
    final audio = _audio(id);
    if (await audio.exists() || await _index(id).exists()) {
      throw StateError('Try again');
    }
    final temp = File('${root.path}/$id.tmp');
    if (await temp.exists()) throw StateError('Incomplete save already exists');
    await temp.writeAsString(
      jsonEncode({
        'id': id,
        'file': '$id.m4a',
        'status': 'local',
        'ms': ms,
        'bytes': stat.size,
        'modified': stat.modified.microsecondsSinceEpoch,
        'title': title,
        'created': now.toUtc().toIso8601String(),
      }),
      flush: true,
    );
    try {
      await pending.rename(audio.path);
      await temp.rename(_index(id).path);
    } catch (_) {
      // Keep the journal if rollback fails, so restore can finish the save.
      if (await audio.exists() && !await pending.exists()) {
        await audio.rename(pending.path);
      }
      if (await pending.exists() && await temp.exists()) await temp.delete();
      rethrow;
    }
    return Voice.local(
      id: id,
      title: title,
      path: audio.path,
      duration: ms,
      created: now.toUtc(),
    );
  }

  Future<void> delete(Voice v) async {
    if (!v.local || !_id.hasMatch(v.id) || v.path != _audio(v.id).path) {
      throw StateError('Not a local draft');
    }
    for (final file in [_audio(v.id), _index(v.id)]) {
      if (await file.exists()) await file.delete();
    }
  }
}
