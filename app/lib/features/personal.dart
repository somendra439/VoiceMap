import 'package:flutter/material.dart';
import '../core/card.dart';
import '../core/design.dart';
import 'library.dart';
import 'submission.dart';

class Mine extends StatelessWidget {
  const Mine(this.vm, {super.key});
  final Library vm;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const Heading('My voices', 'Your local drafts and sample posts.'),
      gap(32),
      if (vm.api != null) ...[
        Text(
          'EMULATOR · PRIVATE SUBMISSIONS',
          style: type(11, color: muted, weight: bold),
        ),
        if (vm.loadingMine) const LinearProgressIndicator(),
        if (vm.mineFailed)
          const Text('Could not load submissions. Check the local emulators.'),
        TextButton(
          onPressed: vm.loadingMine ? null : vm.loadMine,
          child: Text(vm.mineFailed ? 'Retry' : 'Load submissions'),
        ),
        for (final post in vm.submissions) ...[
          VoiceCard(
            post,
            owned: true,
            onDelete: () => vm.deleteSubmission(post),
          ),
          gap(12),
        ],
      ],
      if (vm.drafts.isNotEmpty) ...[
        Text(
          'LOCAL DRAFTS · ONLY ON THIS DEVICE',
          style: type(11, color: muted, weight: bold),
        ),
        gap(10),
        for (final v in vm.drafts) ...[
          VoiceCard(
            v,
            owned: true,
            onDelete: vm.sending == v.id ? null : () => vm.remove(v),
          ),
          if (vm.api != null) SubmitDraft(vm, v),
          gap(12),
        ],
        gap(12),
      ],
      Text(
        'SAMPLE POSTS',
        style: type(11, color: muted, weight: bold),
      ),
      gap(10),
      for (final voice in vm.mine) ...[VoiceCard(voice, owned: true), gap(12)],
      if (vm.mine.isEmpty)
        Panel(
          Column(
            children: [
              Text(
                vm.drafts.isEmpty ? 'No voices yet' : 'No sample posts',
                style: type(16, weight: semi),
              ),
              gap(8),
              Text(
                'Sample posts are hidden or unavailable.',
                style: type(14, color: muted),
              ),
              if (!vm.showMine)
                TextButton(
                  onPressed: vm.toggleMine,
                  child: const Text('Show sample posts'),
                ),
            ],
          ),
        ),
      gap(31),
      Hit(
        Panel(
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Privacy & settings', style: type(17, weight: semi)),
              gap(9),
              Text(
                'Approximate location sharing\nManage your posts and permissions.',
                style: type(14, color: muted),
              ),
              gap(8),
            ],
          ),
        ),
        () => showModalBottomSheet<void>(
          context: context,
          useSafeArea: true,
          builder: (ctx) => SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(edge),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('Privacy & settings', style: type(22, weight: bold)),
                  gap(14),
                  Text(
                    'Sample posts are synthetic. Recording asks for microphone access only when you start. Your local drafts stay on this device. Reset clears demo settings only. No location is collected.',
                    style: type(15, color: muted),
                  ),
                  gap(16),
                  TextButton(
                    onPressed: () {
                      vm.toggleMine();
                      Navigator.pop(ctx);
                    },
                    child: Text(
                      vm.showMine ? 'Hide sample posts' : 'Show sample posts',
                    ),
                  ),
                  FilledButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      vm.reset();
                    },
                    child: const Text('Reset demo'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ],
  );
}
