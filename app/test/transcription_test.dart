import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:voicemap/features/transcription.dart';
import 'package:voicemap/repositories/emulator.dart';

void main() {
  test(
    'standalone has no emulator opt-in',
    () => expect(emulatorMode, isFalse),
  );
  testWidgets(
    'read only until explicit consent, one request and labeled result',
    (tester) async {
      final pending = Completer<Map<String, dynamic>>();
      final calls = <bool>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Transcription((request) async {
              calls.add(request);
              if (request) return pending.future;
              return {'transcriptionStatus': 'not_requested'};
            }),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(calls, [false]);
      await tester.tap(find.text('Transcribe audio'));
      await tester.pump();
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(find.text('Transcribe audio'), findsNothing);
      pending.complete({
        'transcriptionStatus': 'completed',
        'transcript': 'Synthetic test',
        'detectedLanguage': 'en',
      });
      await tester.pumpAndSettle();
      expect(calls, [false, true]);
      expect(find.textContaining('AI-generated'), findsOneWidget);
      expect(find.text('Synthetic test'), findsOneWidget);
    },
  );
  testWidgets('unavailable retries, silence never pretends to be text', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Transcription(
            (request) async => request
                ? {
                    'transcriptionStatus': 'failed',
                    'sanitizedErrorCode': 'no_speech',
                  }
                : {'transcriptionStatus': 'unavailable'},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Whisper unavailable'), findsOneWidget);
    await tester.tap(find.text('Retry transcription'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No clear speech'), findsOneWidget);
    expect(find.textContaining('AI-generated'), findsNothing);
  });
}
