import 'package:flutter/material.dart';
import '../core/design.dart';
import '../models/voice.dart';
import 'speech_panel.dart';
import '../repositories/emulator.dart' show LocalFailure;

class Insights extends StatefulWidget {
  const Insights({
    super.key,
    required this.original,
    required this.initial,
    required this.send,
    required this.refresh,
  });
  final String original;
  final Map<String, dynamic> initial;
  final InsightRequest send;
  final Future<Map<String, dynamic>> Function() refresh;

  @override
  State<Insights> createState() => _InsightsState();
}

class _InsightsState extends State<Insights> {
  late Map<String, dynamic> data = widget.initial;
  final editor = TextEditingController();
  bool editing = false, busy = false, stale = false;
  String? problem;
  String? get reviewed => data['reviewedTranscript'];
  String get status => data['insightsStatus'] ?? 'review_required';

  Future<bool> verifySpeech() async {
    final current = await widget.refresh();
    return mounted &&
        !editing &&
        !busy &&
        !stale &&
        current['insightsStatus'] == 'completed' &&
        current['revision'] == data['revision'] &&
        current['transcript'] == widget.original &&
        current['reviewedTranscript'] == reviewed &&
        current['summary'] == data['summary'] &&
        current['contextualResponse'] == data['contextualResponse'];
  }

  @override
  void dispose() {
    editor.dispose();
    super.dispose();
  }

  Future<void> submit({bool refresh = false}) async {
    if (busy) return;
    final save = editing && !refresh;
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      final result = refresh
          ? await widget.refresh()
          : await widget.send(
              original: save ? widget.original : null,
              correction: save ? editor.text : null,
              revision: data['revision'],
            );
      if (!mounted) return;
      if (refresh && result['transcript'] != widget.original) {
        problem = 'The original changed. Reopen this recording.';
        stale = true;
        return;
      }
      data = result;
      editing = false;
      stale = false;
      editor.clear();
    } on LocalFailure catch (e) {
      if (e.status == 422 || e.status == 400) {
        problem =
            'Check your review. Include at least eight letters or numbers.';
      } else {
        stale = true;
        problem =
            'Could not confirm the latest version. Refresh before continuing.';
      }
    } catch (_) {
      problem = 'Connection interrupted. Refresh to check the saved result.';
      stale = true;
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void edit() {
    editor.text = reviewed ?? widget.original;
    setState(() {
      editing = true;
      problem = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final message = switch (data['sanitizedErrorCode']) {
      'busy' => 'Another recording is processing. Try again shortly.',
      'timeout' => 'Processing timed out. Try again.',
      'invalid_output' => 'The response failed validation. Try again.',
      _ =>
        'Local AI unavailable. Check Ollama and the Qwen model on your computer.',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (editing) ...[
          TextField(
            controller: editor,
            minLines: 2,
            maxLines: 7,
            maxLength: 1600,
            enabled: !busy && !stale,
            enableSuggestions: false,
            autocorrect: false,
            enableIMEPersonalizedLearning: false,
            decoration: const InputDecoration(
              labelText: 'Review transcript',
              border: OutlineInputBorder(),
            ),
          ),
          Text(
            'Correct any mistakes before confirming. Changing the review clears previous insights.',
            style: type(13, color: muted),
          ),
        ] else if (reviewed != null) ...[
          Text(
            reviewed == widget.original
                ? 'Reviewed · Original confirmed'
                : 'Reviewed · Edited by you',
            style: type(13, color: mint),
          ),
          if (reviewed != widget.original) ...[
            gap(8),
            SelectableText(reviewed!, style: type(16)),
          ],
        ],
        if (problem != null) ...[
          gap(10),
          Text(problem!, style: type(14, color: muted)),
        ],
        gap(12),
        if (busy) ...[
          const LinearProgressIndicator(),
          gap(8),
          Text(editing ? 'Saving review…' : 'Checking local insights…'),
        ] else if (stale || status == 'processing') ...[
          if (status == 'processing')
            const Text('Processing on your computer…'),
          OutlinedButton(
            onPressed: () => submit(refresh: true),
            child: const Text('Refresh insights'),
          ),
        ] else if (editing) ...[
          FilledButton(
            onPressed: () => submit(),
            child: const Text('Confirm reviewed transcript'),
          ),
          TextButton(
            onPressed: () => setState(() {
              editing = false;
              problem = null;
              editor.clear();
            }),
            child: const Text('Cancel'),
          ),
        ] else ...[
          OutlinedButton(
            onPressed: edit,
            child: Text(reviewed == null ? 'Review transcript' : 'Edit review'),
          ),
          if (reviewed != null) ...[
            gap(12),
            if (status == 'completed') ...[
              Text('AI insights', style: type(20, weight: semi)),
              gap(10),
              Text(data['summary'], style: type(16)),
              gap(12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tag in data['tags'])
                    Container(
                      decoration: box(raised),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      child: Text(tag, style: type(13, weight: medium)),
                    ),
                ],
              ),
              gap(12),
              Text(
                "Suggested category · ${data['suggestedCategory']}",
                style: type(14, color: mint),
              ),
              gap(12),
              Text(data['contextualResponse'], style: type(16)),
              SpeechPanel.private(
                summary: data['summary'],
                response: data['contextualResponse'],
                authorize: verifySpeech,
              ),
            ] else ...[
              if (status == 'failed' || status == 'unavailable')
                Text(message, style: type(14, color: muted)),
              FilledButton(
                onPressed: () => submit(),
                child: Text(
                  status == 'not_requested'
                      ? 'Generate Insights'
                      : 'Retry insights',
                ),
              ),
            ],
            gap(8),
            Text(
              'Private · AI-generated insights may contain errors. Suggestions do not change your post.',
              style: type(12, color: muted),
            ),
          ],
        ],
      ],
    );
  }
}
