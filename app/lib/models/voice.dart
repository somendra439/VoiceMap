import 'dart:io';
import 'geo.dart';

typedef InsightRequest =
    Future<Map<String, dynamic>> Function({
      String? original,
      String? correction,
      String? revision,
    });

class Voice {
  final InsightRequest? insights;
  final Area? area;
  final Future<File> Function()? download;
  final Future<void> Function()? report;
  final Future<Map<String, dynamic>> Function(bool request)? speech;
  bool get remote => download != null;
  Voice.emulated(
    Map<String, dynamic> data, {
    required this.download,
    required this.report,
    this.speech,
    this.insights,
  }) : id = data['id'],
       title = data['title'],
       category = data['category'],
       milliseconds = data['durationMs'],
       seconds = ((data['durationMs'] as int) / 1000).ceil(),
       created = DateTime.fromMillisecondsSinceEpoch(data['created']),
       area = Area.fromDegrees(
         (data['area']['lat'] as num).toDouble(),
         (data['area']['lon'] as num).toDouble(),
       ),
       status = data['status'] == 'approved'
           ? 'Test · approved'
           : 'Test · pending',
       path = null,
       tags = const [],
       transcript = '';
  Voice.local({
    required this.id,
    required this.title,
    required this.path,
    required int duration,
    required this.created,
  }) : download = null,
       speech = null,
       insights = null,
       report = null,
       area = null,
       milliseconds = duration,
       seconds = (duration / 1000).ceil(),
       status = 'Local draft',
       category = '',
       tags = const [],
       transcript = '';
  Voice.fromJson(Map<String, dynamic> data)
    : download = null,
      speech = null,
      insights = null,
      report = null,
      area = data['sampleArea'] == null
          ? null
          : Area.fromDegrees(
              (data['sampleArea'][0] as num).toDouble(),
              (data['sampleArea'][1] as num).toDouble(),
            ),
      path = null,
      created = null,
      milliseconds = (data['seconds'] as int) * 1000,
      id = data['id'] as String,
      title = data['title'] as String,
      category = data['category'] as String,
      seconds = data['seconds'] as int,
      tags = List<String>.from(data['tags']),
      transcript = data['transcript'] as String,
      status = data['status'] as String?;
  final String id, title, category, transcript;
  final int seconds;
  final List<String> tags;
  final String? status;
  final String? path;
  final DateTime? created;
  final int milliseconds;
  bool get local => path != null;
  String get time => clock(seconds);
}

String clock(int seconds) =>
    '${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, "0")}';
