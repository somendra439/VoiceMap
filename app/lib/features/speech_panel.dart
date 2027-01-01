import 'dart:async';
import 'package:flutter/material.dart';
import '../core/design.dart';
import 'speech.dart';

class SpeechPanel extends StatefulWidget {
  const SpeechPanel.samples({super.key})
    : summary = null,
      response = null,
      authorize = null;
  const SpeechPanel.private({
    super.key,
    required String this.summary,
    required String this.response,
    required Future<bool> Function() this.authorize,
  });
  final String? summary, response;
  final Future<bool> Function()? authorize;
  @override
  State<SpeechPanel> createState() => _SpeechPanelState();
}

class _SpeechPanelState extends State<SpeechPanel>
    with AutomaticKeepAliveClientMixin {
  final speech = Speech();
  static const samples = {
    'English':
        'Good morning. The train arrives at the station at nine. Please wait near the clock.',
    'Hindi':
        'सुप्रभात। ट्रेन सुबह नौ बजे स्टेशन पर आएगी। कृपया घड़ी के पास इंतज़ार करें।',
    'Hinglish':
        'Good morning. आज सुबह nine बजे train आएगी। Please wait near the clock.',
  };
  String sample = 'English';
  late String language = _defaultLanguage;
  String get _defaultLanguage =>
      RegExp(r'[\u0900-\u097F]').hasMatch(widget.summary ?? '') ? 'hi' : 'en';
  double speed = 1;
  @override
  bool get wantKeepAlive => true;
  @override
  void didUpdateWidget(SpeechPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.summary != oldWidget.summary ||
        widget.response != oldWidget.response) {
      unawaited(speech.stop());
      language = _defaultLanguage;
    }
  }

  @override
  void dispose() {
    speech.dispose();
    super.dispose();
  }

  Widget picker<T>(
    String name,
    T value,
    Map<T, String> options,
    ValueChanged<T> change,
  ) => Semantics(
    label: name,
    child: DropdownButton<T>(
      value: value,
      dropdownColor: raised,
      style: type(14),
      iconEnabledColor: mint,
      items: [
        for (final item in options.entries)
          DropdownMenuItem(value: item.key, child: Text(item.value)),
      ],
      onChanged: speech.busy
          ? null
          : (next) {
              if (next != null) setState(() => change(next));
            },
    ),
  );

  Widget listen(String label, String text) => OutlinedButton.icon(
    onPressed: () => speech.listen(
      text: text,
      language: language,
      speed: speed,
      label: label,
      authorize: widget.authorize,
    ),
    icon: const Icon(Icons.volume_up_outlined, size: 20),
    label: Text(label),
  );

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final demo = widget.summary == null;
    return PopScope(
      onPopInvokedWithResult: (popped, _) {
        if (popped) unawaited(speech.stop());
      },
      child: ListenableBuilder(
        listenable: speech,
        builder: (context, _) => Container(
          margin: const EdgeInsets.only(top: 16, bottom: 8),
          padding: const EdgeInsets.all(16),
          decoration: box(surface),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                demo ? 'Sample speech' : 'Read aloud',
                style: type(17, weight: semi),
              ),
              gap(5),
              Text(
                'Android synthetic voice · On device',
                style: type(12, color: muted),
              ),
              if (demo) ...[
                Align(
                  alignment: Alignment.centerLeft,
                  child: picker(
                    'Sample text',
                    sample,
                    {for (final key in samples.keys) key: '$key sample'},
                    (next) {
                      sample = next;
                      language = next == 'English' ? 'en' : 'hi';
                    },
                  ),
                ),
                Text(samples[sample]!, style: type(15)),
              ],
              gap(8),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 12,
                children: [
                  picker('Voice language', language, const {
                    'en': 'English voice',
                    'hi': 'Hindi voice',
                  }, (next) => language = next),
                  picker('Speech speed', speed, {
                    0.75: '0.75×',
                    1.0: '1.0×',
                    1.25: '1.25×',
                  }, (next) => speed = next),
                ],
              ),
              if (speech.busy) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(switch (speech.stage) {
                    SpeechStage.speaking => 'Speaking · ${speech.activeLabel}',
                    SpeechStage.stopping => 'Stopping speech…',
                    _ => 'Preparing speech…',
                  }, style: type(14, color: mint)),
                ),
                FilledButton.icon(
                  onPressed: speech.stop,
                  icon: const Icon(Icons.stop),
                  label: const Text('Stop speech'),
                ),
              ] else ...[
                if (speech.message != null)
                  Semantics(
                    liveRegion: true,
                    child: Text(speech.message!, style: type(13, color: muted)),
                  ),
                if (demo)
                  listen('Listen to sample', samples[sample]!)
                else ...[
                  listen('Listen to summary', widget.summary!),
                  listen('Listen to AI response', widget.response!),
                ],
              ],
            ],
          ),
        ),
      ),
    );
  }
}
