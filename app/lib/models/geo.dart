import 'dart:math' as math;

const _r = 6371.0088;
const _rad = math.pi / 180;

/// Only cell centers leave the location boundary. No raw position fields.
class Area {
  const Area._(this.latitude, this.longitude);
  final double latitude, longitude;
  static final sample = Area.fromDegrees(40.741, -73.989);

  factory Area.fromDegrees(double lat, double lon) {
    if (!lat.isFinite || !lon.isFinite || lat.abs() > 90 || lon.abs() > 180) {
      throw const FormatException('Invalid geographic position');
    }
    // Split each latitude band into an integral number of equal-sized
    // longitude cells. Both representations of the date line use column 0.
    final rows = (math.pi * _r).round();
    final row = ((lat + 90) * rows / 180).floor().clamp(0, rows - 1);
    final center = (row + .5) * 180 / rows - 90;
    final columns = (2 * math.pi * _r * math.cos(center * _rad)).round();
    if (row == 0 || row == rows - 1) return Area._(center, 0);
    final col = lon == 180
        ? 0
        : ((lon + 180) * columns / 360).floor().clamp(0, columns - 1);
    return Area._(center, (col + .5) * 360 / columns - 180);
  }

  double distanceKm(Area other) {
    final lat = math.sin((other.latitude - latitude) * _rad / 2);
    final lon = math.sin((other.longitude - longitude) * _rad / 2);
    final a =
        lat * lat +
        math.cos(latitude * _rad) * math.cos(other.latitude * _rad) * lon * lon;
    return 2 * _r * math.asin(math.sqrt(a.clamp(0, 1)));
  }

  @override
  bool operator ==(Object other) =>
      other is Area &&
      latitude == other.latitude &&
      longitude == other.longitude;
  @override
  int get hashCode => Object.hash(latitude, longitude);
}
