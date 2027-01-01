import 'package:flutter/material.dart';
import '../core/design.dart';
import '../models/voice.dart';
import 'library.dart';

/// Confirmation is shared by preview and retry from the local draft list.
Future<void> submitTest(
  BuildContext context,
  Library vm, {
  Voice? draft,
}) async {
  if (vm.sending != null) return;
  final category = await showDialog<String>(
    context: context,
    builder: (context) => SimpleDialog(
      title: const Text('Submit to local emulator?'),
      children: [
        const Padding(
          padding: EdgeInsets.all(20),
          child: Text(
            'Send this recording and the approximate Explore area to your test computer. The local draft stays on this device. Choose a category to submit for review.',
          ),
        ),
        for (final name in ['Story', 'Place', 'Thought'])
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, name),
            child: Text(name),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
      ],
    ),
  );
  if (category == null || !context.mounted || vm.sending != null) return;
  if (draft == null) {
    draft = await vm.capture!.save();
    if (draft == null || !context.mounted) return;
    vm.drafts.insert(0, draft);
    vm.navigate(2);
  }
  await vm.submit(draft, category);
}

class SubmitDraft extends StatelessWidget {
  const SubmitDraft(this.vm, this.draft, {super.key});
  final Library vm;
  final Voice draft;
  @override
  Widget build(BuildContext context) {
    if (vm.sending == draft.id) {
      return Column(
        children: [
          LinearProgressIndicator(value: vm.progress == 0 ? null : vm.progress),
          Text(vm.progress == 1 ? 'Checking audio…' : 'Uploading to emulator…'),
        ],
      );
    }
    if (vm.sent.containsKey(draft.id)) {
      return Text('Submitted · Local copy kept', style: type(13, color: mint));
    }
    final failed = vm.failedId == draft.id;
    return Column(
      children: [
        if (failed)
          const Text(
            'Submission failed. Check the local services and recording. Draft kept.',
          ),
        TextButton(
          onPressed: vm.sending == null
              ? () => submitTest(context, vm, draft: draft)
              : null,
          child: Text(failed ? 'Retry submission' : 'Submit to emulator'),
        ),
      ],
    );
  }
}
