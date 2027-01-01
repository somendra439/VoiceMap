import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voicemap/features/speech.dart';
import 'package:voicemap/features/insights.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = binding.defaultBinaryMessenger;
  const voice = {
    'language': 'en',
    'country': 'IN',
    'name': 'test',
    'offline': true,
    'installed': true,
  };
  late List<MethodCall> calls;
  const text = 'Hello from the station.';
  setUp(() {
    calls = [];
    messenger.setMockMethodCallHandler(Speech.channel, (c) async {
      calls.add(c);
      if (c.method == 'initialize') return [voice];
      return null;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(Speech.channel, null);
  });
  testWidgets(
    'only the selected authorized text is sent and editing releases speech',
    (tester) async {
      final saved = {
        'revision': 'one',
        'insightsStatus': 'completed',
        'transcript': text,
        'reviewedTranscript': text,
        'summary': 'Short summary.',
        'contextualResponse': 'How was the train?',
        'suggestedCategory': 'Story',
        'tags': ['train'],
      };
      var valid = true;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Insights(
                original: text,
                initial: saved,
                send: ({original, correction, revision}) async => saved,
                refresh: () async => {...saved, if (!valid) 'revision': 'two'},
              ),
            ),
          ),
        ),
      );
      expect(calls, isEmpty);
      Future<void> tap(String label) async {
        await tester.ensureVisible(find.text(label));
        await tester.pumpAndSettle();
        await tester.tap(find.text(label));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
      }

      await tap('Listen to summary');
      expect(calls.map((c) => c.method), ['initialize', 'speak']);
      expect(calls.last.arguments['text'], saved['summary']);
      valid = false;
      await tester.pump(const Duration(seconds: 3));
      expect(calls.last.method, 'stop');
      valid = true;
      await tap('Listen to AI response');
      expect(calls.last.arguments['text'], saved['contextualResponse']);
      await tap('Edit review');
      await tester.pump();
      expect(calls.last.method, 'release');
      expect(find.text('Listen to summary'), findsNothing);
    },
  );
  testWidgets(
    'stale or unauthorized private results never reach Android speak',
    (tester) async {
      final saved = {
        'revision': 'old',
        'insightsStatus': 'completed',
        'transcript': text,
        'reviewedTranscript': text,
        'summary': 'Test sentence',
        'contextualResponse': 'How was the train?',
        'suggestedCategory': 'Story',
        'tags': ['train'],
      };
      var denied = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Insights(
                original: text,
                initial: saved,
                send: ({original, correction, revision}) async => saved,
                refresh: () async {
                  if (denied) throw StateError('denied');
                  return {...saved, 'revision': 'changed'};
                },
              ),
            ),
          ),
        ),
      );
      for (final label in ['Listen to summary', 'Listen to AI response']) {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pumpAndSettle();
        expect(find.textContaining('Cannot verify'), findsOneWidget);
        denied = true;
      }
      expect(calls.where((c) => c.method == 'speak'), isEmpty);
    },
  );
}
