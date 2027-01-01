import 'package:flutter/material.dart';
import '../core/design.dart';
import '../models/voice.dart';
import 'insights.dart';

class Transcription extends StatefulWidget {
  const Transcription(this.fetch, {super.key, this.insights});
  final InsightRequest? insights;
  final Future<Map<String, dynamic>> Function(bool request) fetch;

  @override
  State<Transcription> createState() => _TranscriptionState();
}

class _TranscriptionState extends State<Transcription> {
  String status = 'loading';
  String? error, text, language;
  bool busy = false;
  Map<String, dynamic> saved = {};

  @override
  void initState() {
    super.initState();
    load(false);
  }

  Future<void> load(bool request) async {
    if (busy) return;
    setState(() {
      busy = true;
      status = request ? 'processing' : 'loading';
    });
    try {
      var result = await widget.fetch(request);
      // Another owner session may have started this job. Poll read-only.
      for (
        int i = 0;
        mounted && result['transcriptionStatus'] == 'processing' && i < 30;
        i++
      ) {
        setState(() => status = 'processing');
        await Future<void>.delayed(const Duration(seconds: 3));
        if (!mounted) return;
        result = await widget.fetch(false);
      }
      if (!mounted) return;
      status = result['transcriptionStatus'] as String;
      saved = result;
      text = result['transcript'] as String?;
      language = result['detectedLanguage'] as String?;
      error = result['sanitizedErrorCode'] as String?;
      if (status == 'completed' &&
          (text == null || text!.trim().isEmpty || language == null)) {
        status = 'offline';
      }
    } catch (_) {
      status = 'offline';
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final refresh = status == 'offline' || status == 'processing';
    final message = switch (status) {
      'loading' => 'Checking for a saved transcript…',
      'processing' => 'Transcribing on your computer…',
      'unavailable' =>
        'Local Whisper unavailable. Check the model and Python setup.',
      'offline' =>
        'Could not check the transcript. Reconnect to the local backend.',
      'failed' => switch (error) {
        'no_speech' =>
          'No clear speech detected. Background noise or silence can affect results.',
        'busy' => 'Another recording is processing. Try again shortly.',
        'timeout' => 'Transcription timed out. Try again.',
        _ =>
          'Audio could not be verified. Check the recording before resubmitting.',
      },
      _ =>
        'Process this recording on your test computer and save a private transcript there.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Transcript', style: type(20, weight: semi)),
        gap(8),
        if (status == 'completed') ...[
          Text(
            'AI-generated · Detected language: $language',
            style: type(13, color: mint),
          ),
          gap(10),
          SelectableText(text!, style: type(16)),
        ] else
          Text(message, style: type(14, color: muted)),
        gap(8),
        Text(
          'AI transcription may contain errors.',
          style: type(12, color: muted),
        ),
        gap(12),
        if (status == 'completed' && widget.insights != null)
          Insights(
            original: text!,
            initial: saved,
            send: widget.insights!,
            refresh: () => widget.fetch(false),
          ),
        if (busy)
          const LinearProgressIndicator()
        else if (status != 'completed' &&
            !(status == 'failed' && error == 'invalid_audio'))
          OutlinedButton(
            onPressed: () => load(!refresh),
            child: Text(
              refresh
                  ? 'Refresh transcript'
                  : status == 'not_requested'
                  ? 'Transcribe audio'
                  : 'Retry transcription',
            ),
          ),
      ],
    );
  }
}
