import 'dart:convert';
import 'package:flutter/services.dart';
import '../models/voice.dart';

abstract interface class VoiceRepository {
  Future<List<Voice>> load();
}

class DemoRepository implements VoiceRepository {
  const DemoRepository();
  @override
  Future<List<Voice>> load() async {
    final json = await rootBundle.loadString('assets/voices.json');
    return (jsonDecode(json) as List)
        .cast<Map<String, dynamic>>()
        .map(Voice.fromJson)
        .toList();
  }
}
