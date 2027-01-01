import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voicemap/app.dart';
import 'package:voicemap/features/library.dart';
import 'package:voicemap/features/details.dart';
import 'package:voicemap/models/voice.dart';
import 'package:voicemap/repositories/demo.dart';

class Fixture implements VoiceRepository {
  Fixture(this.data, {this.fail = false});
  final List<Voice> data;
  bool fail;
  @override
  Future<List<Voice>> load() async {
    if (fail) {
      fail = false;
      throw StateError('offline');
    }
    return data;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<Voice> voices;
  setUpAll(() async {
    voices = await const DemoRepository().load();
  });
  test('six distinct posts have bundled clips and bounded metadata', () async {
    expect(voices.map((v) => v.id).toSet(), hasLength(6));
    for (final v in voices) {
      expect(v.seconds, inInclusiveRange(1, 60));
      expect(v.transcript, isNotEmpty);
      expect(
        (await rootBundle.load('assets/audio/${v.id}.mp3')).lengthInBytes,
        greaterThan(10000),
      );
    }
  });
  test('selection, category filtering, draft exclusion and reset', () {
    final vm = Library(voices);
    expect(vm.mine.map((v) => v.id), ['walk', 'cafe', 'thought']);
    expect(vm.nearby, hasLength(4));
    vm.select(voices.firstWhere((v) => v.id == 'rain'));
    expect(vm.selected?.id, 'rain');
    vm.changeFilter(2);
    expect(vm.nearby.map((v) => v.id), ['cafe', 'river']);
    vm.select(voices.last);
    expect(vm.selected?.id, 'cafe');
    vm.toggleMine();
    vm.reset();
    expect(vm.mine, hasLength(3));
    expect(vm.selected?.id, 'corner');
    vm.dispose();
  });
  Future<void> start(
    WidgetTester t, {
    Fixture? repo,
    double width = 390,
    double scale = 1,
  }) async {
    t.view.physicalSize = Size(width, 844);
    t.view.devicePixelRatio = 1;
    t.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(() {
      t.view.resetPhysicalSize();
      t.view.resetDevicePixelRatio();
      t.platformDispatcher.clearTextScaleFactorTestValue();
    });
    await t.pumpWidget(
      VoiceMap(repository: repo ?? Fixture(voices), openStore: null),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, String name) async {
    final f = find.text(name).first;
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets(
    'pin changes preview, filter and detail back preserve selection',
    (t) async {
      await start(t);
      await tap(t, '0:41');
      expect(find.text('Local café tip'), findsOneWidget);
      await tap(t, 'Thoughts');
      expect(find.text('After the rain'), findsOneWidget);
      await tap(t, 'After the rain');
      expect(find.text('Transcript'), findsOneWidget);
      expect(find.byType(Wave), findsOneWidget);
      await tap(t, 'Read more');
      expect(find.text('Show less'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('After the rain'), findsOneWidget);
    },
  );
  testWidgets('record screen opens sample without microphone access', (
    t,
  ) async {
    await start(t);
    await tap(t, 'Record');
    expect(find.text('New voice'), findsOneWidget);
    await tap(t, 'Preview sample draft');
    expect(find.text('A small thought'), findsOneWidget);
  });
  testWidgets('owned samples can be hidden and restored', (t) async {
    await start(t);
    await tap(t, 'My voices');
    expect(find.textContaining('Draft  ·'), findsOneWidget);
    await tap(t, 'Privacy & settings');
    await tap(t, 'Hide sample posts');
    expect(find.text('No voices yet'), findsOneWidget);
    await tap(t, 'Show sample posts');
    expect(find.text('Morning walk'), findsOneWidget);
  });
  testWidgets('failed repository retries into empty state', (t) async {
    await start(t, repo: Fixture([], fail: true));
    await tap(t, 'Demo unavailable · Retry');
    expect(find.text('No voices here'), findsOneWidget);
  });
  testWidgets('list provides an alternative to map pins', (t) async {
    await start(t);
    await tap(t, 'List view');
    expect(find.text('Demo voices'), findsOneWidget);
    await tap(t, 'The riverside steps');
    expect(find.text('Transcript'), findsOneWidget);
  });
  testWidgets('compact width with large text keeps navigation usable', (
    t,
  ) async {
    await start(t, width: 320, scale: 1.6);
    await tap(t, 'Record');
    await tap(t, 'My voices');
    await tap(t, 'Morning walk');
    expect(t.takeException(), isNull);
  });
}
