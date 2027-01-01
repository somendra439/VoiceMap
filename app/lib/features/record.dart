import 'package:flutter/material.dart';
import '../core/design.dart';
import 'library.dart';
import 'submission.dart';
import 'capture.dart';
import 'details.dart';

class RecordView extends StatelessWidget {
  const RecordView(this.library, {super.key});
  final Library library;
  @override
  Widget build(BuildContext context) {
    final capture = library.capture;
    final sample = library.voices.where((v) => v.status == 'Draft').firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('New voice', 'Record a private draft on this device.'),
        gap(28),
        Panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Only on this device · No location',
                style: type(15, weight: semi),
              ),
              gap(8),
              Text(
                'Your voice may still reveal your identity.',
                style: type(12, color: muted),
              ),
            ],
          ),
          radius: 16,
        ),
        if (capture != null)
          ListenableBuilder(
            listenable: capture,
            builder: (context, _) => _Controls(capture, library),
          )
        else
          Text('Microphone unavailable', style: type(14)),
        if (sample != null)
          ListenableBuilder(
            listenable: capture ?? library,
            builder: (_, _) => capture == null || capture.stage == Stage.idle
                ? TextButton(
                    onPressed: () => openVoice(context, sample, from: 'Record'),
                    child: const Text('Preview sample draft'),
                  )
                : const SizedBox.shrink(),
          ),
      ],
    );
  }
}

class _Controls extends StatelessWidget {
  const _Controls(this.vm, this.library);
  final Capture vm;
  final Library library;
  @override
  Widget build(BuildContext context) {
    final stage = vm.stage;
    final active = stage == Stage.recording;
    final seconds = vm.elapsed ~/ 1000;
    final preview = vm.preview;
    final label = switch (stage) {
      Stage.requestingPermission => 'Requesting microphone…',
      Stage.processing => 'Finishing recording…',
      Stage.saving => 'Saving draft…',
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vm.message != null) ...[
          gap(16),
          Semantics(
            liveRegion: true,
            child: Text(vm.message!, style: type(14, color: mint)),
          ),
        ],
        if (label != null) ...[
          gap(52),
          const Center(child: CircularProgressIndicator()),
          gap(16),
          Text(label, textAlign: TextAlign.center),
        ] else if (preview != null) ...[
          gap(28),
          Text('Preview', style: type(20, weight: semi)),
          gap(12),
          Player(preview, false),
          gap(24),
          if (library.api != null)
            OutlinedButton(
              onPressed: library.sending == null
                  ? () => submitTest(context, library)
                  : null,
              child: const Text('Save & submit to emulator'),
            ),
          FilledButton(
            onPressed: () async {
              final voice = await vm.save();
              if (voice != null && context.mounted) {
                library.drafts.insert(0, voice);
                library.navigate(2);
                notice(context, 'Draft saved on this device.');
              }
            },
            child: const Text('Save draft'),
          ),
          gap(10),
          TextButton(
            onPressed: vm.discard,
            child: const Text('Discard recording'),
          ),
        ] else ...[
          gap(48),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${(seconds ~/ 60).toString().padLeft(2, "0")}:${(seconds % 60).toString().padLeft(2, "0")}',
              style: type(56, weight: bold),
            ),
          ),
          gap(6),
          Text(
            'of 01:00 maximum',
            style: type(14, color: muted),
            textAlign: TextAlign.center,
          ),
          gap(24),
          SizedBox(
            height: 100,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                for (final peak in vm.levels)
                  Container(
                    width: 3,
                    height: 3 + (active ? 97 * peak : 0),
                    decoration: box(active ? mint : track, 2),
                  ),
              ],
            ),
          ),
          gap(32),
          Center(
            child: Hit(
              Container(
                height: 90,
                width: 90,
                decoration: box(mint, 45),
                child: Icon(
                  active ? Icons.stop_rounded : Icons.mic_rounded,
                  color: ink,
                  size: 44,
                ),
              ),
              active ? vm.stop : vm.start,
              label: active ? 'Stop recording' : 'Start recording',
            ),
          ),
          gap(14),
          Text(
            active ? 'Recording · Tap to stop' : 'Tap to record',
            style: type(15, color: active ? mint : paper, weight: semi),
            textAlign: TextAlign.center,
          ),
          gap(14),
          if (active)
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: raised,
                foregroundColor: paper,
              ),
              onPressed: vm.discard,
              child: const Text('Cancel recording'),
            )
          else
            Text(
              'Microphone access is requested when you start.',
              style: type(12, color: muted),
              textAlign: TextAlign.center,
            ),
        ],
      ],
    );
  }
}
