import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:voicemap/features/explore.dart';
import 'package:voicemap/features/library.dart';
import 'package:voicemap/features/live_map.dart';
import 'package:voicemap/features/location.dart';
import 'package:voicemap/models/geo.dart';
import 'package:voicemap/repositories/demo.dart';
import 'package:voicemap/repositories/nearby.dart';

class FakeLocation extends GeolocatorPlatform {
  bool enabled = true;
  LocationPermission permission = LocationPermission.denied;
  LocationPermission answer = LocationPermission.denied;
  int requests = 0, fixes = 0;
  Object? error;
  @override
  Future<bool> isLocationServiceEnabled() async => enabled;
  @override
  Future<LocationPermission> checkPermission() async => permission;
  @override
  Future<LocationPermission> requestPermission() async {
    requests++;
    return answer;
  }

  @override
  Future<Position> getCurrentPosition({
    LocationSettings? locationSettings,
  }) async {
    fixes++;
    expect(locationSettings?.accuracy, LocationAccuracy.low);
    expect(locationSettings?.timeLimit, const Duration(seconds: 18));
    if (error != null) throw error!;
    return Position(
      longitude: 1.23,
      latitude: 45.67,
      timestamp: DateTime.utc(2026),
      accuracy: 1200,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('invalid coordinates and non-finite values are rejected', () {
    for (final x in [double.nan, double.infinity, -181.0, 181.0]) {
      expect(() => Area.fromDegrees(x, 0), throwsFormatException);
      expect(() => Area.fromDegrees(0, x), throwsFormatException);
    }
    expect(() => Area.fromDegrees(-90.1, 0), throwsFormatException);
  });
  test('cells are stable at high latitude, poles and date line', () {
    for (final lat in [-90.0, -89.95, 0.0, 60.0, 89.9, 90.0]) {
      final a = Area.fromDegrees(lat, 15.12345);
      expect(Area.fromDegrees(a.latitude, a.longitude), a);
      expect(a.longitude, isNot(15.12345));
      expect(Area.fromDegrees(lat, -180), Area.fromDegrees(lat, 180));
    }
    expect(Area.fromDegrees(90, 90), Area.fromDegrees(90, -90));
  });
  test('great circle accounts for latitude and wraps longitude', () {
    final a = Area.fromDegrees(0, 0);
    expect(a.distanceKm(a), 0);
    expect(a.distanceKm(Area.fromDegrees(0, 1)), closeTo(111.2, 1));
    expect(
      Area.fromDegrees(60, 0).distanceKm(Area.fromDegrees(60, 1)),
      closeTo(55.6, 1),
    );
    expect(
      Area.fromDegrees(0, 179.99).distanceKm(Area.fromDegrees(0, -179.99)),
      lessThan(4),
    );
  });
  test('only nearby samples sorted, filtered and capped', () async {
    final voices = await const DemoRepository().load();
    final NearbyRepository repo = SampleIndex(voices);
    final hits = await repo.nearby(Area.sample);
    expect(hits, hasLength(4));
    final distances = hits.map((v) => Area.sample.distanceKm(v.area!)).toList();
    expect(distances, orderedEquals([...distances]..sort()));
    expect(distances.last, lessThanOrEqualTo(5));
    expect(await repo.nearby(Area.fromDegrees(0, 0)), isEmpty);
    expect(
      (await repo.nearby(Area.sample, category: 'Place')).map((v) => v.id),
      ['cafe', 'river'],
    );
    expect(
      SampleIndex([for (int i = 0; i < 10; i++) ...voices]).search(Area.sample),
      hasLength(30),
    );
    final vm = Library(voices)..select(hits.last);
    expect(vm.selected, hits.last);
    vm.move(Area.fromDegrees(0, 0));
    expect(vm.selected, isNull);
    vm.reset();
    expect(vm.selected, hits.first);
    vm.dispose();
  });
  test('disabled, denied and permanently denied never fetch fixes', () async {
    final geo = FakeLocation()..enabled = false;
    final service = LocationService(client: geo);
    await expectLater(service.locate(), throwsA(LocationIssue.disabled));
    expect(geo.requests, 0);
    geo.enabled = true;
    await expectLater(service.locate(), throwsA(LocationIssue.denied));
    geo.answer = LocationPermission.deniedForever;
    await expectLater(service.locate(), throwsA(LocationIssue.blocked));
    expect(geo.fixes, 0);
  });
  test(
    'coarse grant snaps one fix, existing grant skips prompt and errors are sanitized',
    () async {
      final geo = FakeLocation()..answer = LocationPermission.whileInUse;
      final service = LocationService(client: geo);
      expect(await service.locate(), Area.fromDegrees(45.67, 1.23));
      expect(geo.fixes, 1);
      geo.permission = LocationPermission.whileInUse;
      geo.error = TimeoutException('late');
      await expectLater(service.locate(), throwsA(LocationIssue.timeout));
      geo.error = StateError('provider');
      await expectLater(service.locate(), throwsA(LocationIssue.unavailable));
      expect(geo.requests, 1);
    },
  );
  testWidgets('missing or unsuitable token never starts a map', (t) async {
    for (final token in ['', 'sk.invalid.example', 'broken']) {
      final session = MapSession(token: token)
        ..begin(initialize: () => fail('unexpected SDK call'));
      expect(session.mode, MapMode.demo);
      session.dispose();
    }
    final vm = Library(
      await t.runAsync(() => const DemoRepository().load()).then((v) => v!),
    );
    await t.pumpWidget(MaterialApp(home: Scaffold(body: MapPanel(vm))));
    expect(find.textContaining('No token'), findsOneWidget);
    expect(find.byType(LiveMap), findsNothing);
    await t.tap(find.text('0:41'));
    expect(vm.selected?.time, '0:41');
  });
  testWidgets('initialization error and timeout fall back, retry can recover', (
    t,
  ) async {
    final session = MapSession(token: 'pk.invalid.example');
    session.begin(initialize: () => throw StateError('offline'));
    expect(session.mode, MapMode.failed);
    final vm = Library([]);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(body: MapPanel(vm, session: session)),
      ),
    );
    expect(find.textContaining('Live failed'), findsOneWidget);
    expect(find.byType(LiveMap), findsNothing);
    await t.pumpWidget(const SizedBox());
    vm.dispose();
    session.begin(initialize: () {});
    await t.pump(const Duration(seconds: 21));
    expect(session.mode, MapMode.failed);
    session.begin(initialize: () {});
    session.loaded();
    await t.pump(const Duration(seconds: 21));
    expect(session.mode, MapMode.live);
    session.dispose();
  });
}
