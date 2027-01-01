import 'playback.dart';
import 'speech_panel.dart';
import 'transcription.dart';
import 'package:flutter/material.dart';
import '../core/design.dart';
import '../models/voice.dart';

void openVoice(
  BuildContext context,
  Voice voice, {
  required String from,
  bool play = false,
  Future<void> Function()? onDelete,
}) {
  Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) => Details(voice, from, play, onDelete: onDelete),
    ),
  );
}

class Details extends StatefulWidget {
  const Details(this.voice, this.from, this.play, {super.key, this.onDelete});
  final Future<void> Function()? onDelete;
  final Voice voice;
  final String from;
  final bool play;
  @override
  State<Details> createState() => _DetailsState();
}

class _DetailsState extends State<Details> {
  bool expanded = false;
  bool deleting = false;
  Future<void> remove() async {
    if (deleting || widget.onDelete == null) return;
    await Playback.stopAll();
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          widget.voice.remote
              ? 'Delete emulator submission?'
              : 'Delete local draft?',
        ),
        content: Text(
          widget.voice.remote
              ? 'Remove the emulator post and audio. Local drafts are unaffected.'
              : 'This permanently removes the recording from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => deleting = true);
    try {
      await widget.onDelete!();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() => deleting = false);
        notice(context, 'Could not delete. Retry.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.voice;
    return Scaffold(
      body: SafeArea(
        minimum: const EdgeInsets.only(top: 44),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 580),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(edge, 0, edge, 24),
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Flexible(
                      child: Hit(
                        Text(
                          '‹  ${widget.from}',
                          style: type(15, color: mint, weight: medium),
                        ),
                        () => Navigator.pop(context),
                      ),
                    ),
                    const DemoLabel(),
                  ],
                ),
                gap(8),
                Text(
                  v.id == 'corner' ? 'A quiet corner\nof the city' : v.title,
                  style: type(31, weight: bold),
                ),
                gap(12),
                Text(
                  v.remote
                      ? '${v.status} · ${v.category}'
                      : v.local
                      ? 'Local draft  ·  Only on this device'
                      : 'Anonymous  ·  Nearby area  ·  ${v.category}',
                  style: type(13, color: muted),
                ),
                gap(22),
                Player(v, widget.play),
                gap(30),
                if (v.remote) ...[
                  if (widget.onDelete != null && v.speech != null)
                    Transcription(v.speech!, insights: v.insights)
                  else
                    const Text('Transcription is private to the owner.'),
                  gap(12),
                  if (widget.onDelete != null)
                    OutlinedButton(
                      onPressed: deleting ? null : remove,
                      child: const Text('Delete submission'),
                    )
                  else
                    OutlinedButton(
                      onPressed: () async {
                        try {
                          await v.report!();
                          if (context.mounted) {
                            notice(context, 'Report recorded in emulator.');
                          }
                        } catch (_) {
                          if (context.mounted) {
                            notice(context, 'Report failed. Try again.');
                          }
                        }
                      },
                      child: const Text('Report unsafe test audio'),
                    ),
                ] else if (v.local) ...[
                  Text('Private recording', style: type(20, weight: semi)),
                  gap(8),
                  Text(
                    'Transcription requires a submitted copy on the optional local backend. This draft stays private.',
                    style: type(14, color: muted),
                  ),
                  gap(24),
                  if (widget.onDelete != null)
                    OutlinedButton(
                      onPressed: deleting ? null : remove,
                      child: const Text('Delete draft'),
                    ),
                ] else ...[
                  Text('Transcript', style: type(20, weight: semi)),
                  gap(6),
                  Text(
                    'Sample transcript · Synthetic voice',
                    style: type(12, color: muted),
                  ),
                  gap(9),
                  Hit(
                    Text(
                      v.transcript,
                      style: type(16),
                      maxLines: expanded ? null : 3,
                      overflow: expanded
                          ? TextOverflow.visible
                          : TextOverflow.ellipsis,
                    ),
                    () => setState(() => expanded = !expanded),
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      onPressed: () => setState(() => expanded = !expanded),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(48, 36),
                      ),
                      child: Text(
                        expanded ? 'Show less' : 'Read more',
                        style: type(12, color: muted),
                      ),
                    ),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final tag in v.tags)
                        Container(
                          decoration: box(raised),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Text(tag, style: type(13, weight: medium)),
                        ),
                    ],
                  ),
                  const SpeechPanel.samples(),
                  gap(24),
                  FilledButton(
                    onPressed: () => notice(
                      context,
                      'AI is unavailable in the offline demo.',
                    ),
                    child: const Text('Ask AI about this voice'),
                  ),
                  gap(12),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Hit(
                      Text(
                        'Report voice',
                        style: type(14, color: muted, weight: medium),
                      ),
                      () => notice(
                        context,
                        'Reporting is unavailable. No report was sent.',
                      ),
                    ),
                  ),
                  Text(
                    'AI and reporting unavailable in demo',
                    style: type(12, color: muted),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class Player extends StatefulWidget {
  const Player(this.voice, this.auto, {super.key});
  final Voice voice;
  final bool auto;
  @override
  State<Player> createState() => _PlayerState();
}

class _PlayerState extends State<Player> with WidgetsBindingObserver {
  late final Playback audio;
  double? dragged;
  @override
  void initState() {
    super.initState();
    audio = Playback(widget.voice);
    WidgetsBinding.instance.addObserver(this);
    if (widget.auto) audio.toggle();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) audio.suspend();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    audio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: audio,
    builder: (context, _) {
      final value = dragged ?? audio.position.toDouble();
      return Panel(
        Column(
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                Wave(value / audio.duration),
                Semantics(
                  label: 'Seek audio',
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      activeTrackColor: Colors.transparent,
                      inactiveTrackColor: Colors.transparent,
                      thumbColor: mint,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 5,
                      ),
                      overlayShape: SliderComponentShape.noOverlay,
                    ),
                    child: Slider(
                      value: value,
                      max: audio.duration.toDouble(),
                      semanticFormatterCallback: (v) => clock(v ~/ 1000),
                      onChanged: audio.busy
                          ? null
                          : (v) => setState(() => dragged = v),
                      onChangeEnd: (v) {
                        setState(() => dragged = null);
                        audio.seek(v.toInt());
                      },
                    ),
                  ),
                ),
              ],
            ),
            gap(10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(clock(value ~/ 1000), style: type(12, color: muted)),
                Text(widget.voice.time, style: type(12, color: muted)),
              ],
            ),
            if (audio.failed)
              Text(
                'Audio missing or could not be played.',
                style: type(13, color: muted),
              ),
            gap(8),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(80, 48),
                shape: const StadiumBorder(),
              ),
              onPressed: audio.busy ? null : audio.toggle,
              child: Text(
                audio.busy
                    ? 'Loading…'
                    : audio.failed
                    ? 'Retry'
                    : audio.playing
                    ? 'Pause'
                    : 'Play',
              ),
            ),
          ],
        ),
        radius: 20,
      );
    },
  );
}

class Wave extends StatelessWidget {
  const Wave(this.fraction, {super.key, this.height = 62});
  final double fraction, height;
  @override
  Widget build(BuildContext context) {
    const sizes = [
      .15,
      .4,
      .65,
      .3,
      .9,
      .55,
      .25,
      .8,
      .6,
      .35,
      1.0,
      .5,
      .7,
      .22,
      .45,
    ];
    return SizedBox(
      height: height,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          for (int i = 0; i < 41; i++)
            Container(
              width: 3,
              height: height * sizes[i % sizes.length],
              decoration: box(i / 41 < fraction ? mint : track, 2),
            ),
        ],
      ),
    );
  }
}
