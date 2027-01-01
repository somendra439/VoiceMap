import '../models/geo.dart';
import '../models/voice.dart';

abstract interface class NearbyRepository {
  Future<List<Voice>> nearby(Area center, {String? category});
}

class SampleIndex implements NearbyRepository {
  SampleIndex(this.voices);
  final List<Voice> voices;
  static const maxResults = 30;
  static const radiusKm = 5.0;

  List<Voice> search(Area center, {String? category}) {
    final matches = <(Voice, double)>[];
    for (final voice in voices) {
      if (voice.local ||
          voice.area == null ||
          voice.status == 'Draft' ||
          (category != null && voice.category != category)) {
        continue;
      }
      final km = center.distanceKm(voice.area!);
      if (km <= radiusKm) matches.add((voice, km));
    }
    matches.sort((a, b) {
      final byDistance = a.$2.compareTo(b.$2);
      return byDistance != 0 ? byDistance : a.$1.id.compareTo(b.$1.id);
    });
    return matches.take(maxResults).map((m) => m.$1).toList(growable: false);
  }

  @override
  Future<List<Voice>> nearby(Area center, {String? category}) async =>
      search(center, category: category);
}
