import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voicemap/features/transcription.dart';

void main() {
  const machine = 'The train arrives at either clock.';
  const corrected = 'The train arrives at nine.';
  testWidgets(
    'correction is explicit, separate and never automatically generates',
    (tester) async {
      final pending = Completer<Map<String, dynamic>>();
      var actions = 0;
      final reviewed = {'reviewedTranscript': corrected, 'revision': 'one'};
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: Transcription(
                (_) async => {
                  'transcriptionStatus': 'completed',
                  'transcript': machine,
                  'detectedLanguage': 'en',
                  'insightsStatus': 'review_required',
                },
                insights: ({original, correction, revision}) async {
                  actions++;
                  if (correction != null) {
                    expect(original, machine);
                    expect(correction, corrected);
                    return {...reviewed, 'insightsStatus': 'not_requested'};
                  }
                  expect(revision, 'one');
                  return pending.future;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Generate Insights'), findsNothing);
      await tester.tap(find.text('Review transcript'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), corrected);
      expect(actions, 0);
      await tester.tap(find.text('Confirm reviewed transcript'));
      await tester.pumpAndSettle();
      expect(actions, 1);
      expect(find.text(machine), findsOneWidget);
      expect(find.text(corrected), findsOneWidget);
      await tester.tap(find.text('Generate Insights'));
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('Generate Insights'), findsNothing);
      pending.complete({
        ...reviewed,
        'insightsStatus': 'completed',
        'summary': 'Morning train',
        'suggestedCategory': 'Story',
        'tags': ['train'],
        'contextualResponse': 'What time?',
      });
      await tester.pumpAndSettle();
      expect(actions, 2);
      expect(find.text('Morning train'), findsOneWidget);
      expect(find.text('Suggested category · Story'), findsOneWidget);
      expect(find.text('What time?'), findsOneWidget);
      await tester.tap(find.text('Edit review'));
      await tester.pumpAndSettle();
      expect(find.text('Morning train'), findsNothing);
    },
  );
  testWidgets('unavailable leaves review intact and offers explicit retry', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Transcription(
            (_) async => {
              'transcriptionStatus': 'completed',
              'transcript': machine,
              'detectedLanguage': 'en',
              'insightsStatus': 'unavailable',
              'reviewedTranscript': corrected,
              'revision': 'r',
            },
            insights: ({original, correction, revision}) async =>
                throw StateError('unused'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Local AI unavailable'), findsOneWidget);
    expect(find.text(corrected), findsOneWidget);
    expect(find.text('Retry insights'), findsOneWidget);
    expect(find.text('AI insights'), findsNothing);
  });
}
