import 'package:flutter/material.dart';
import 'core/design.dart';
import 'features/library.dart';
import 'repositories/emulator.dart';
import 'features/explore.dart';
import 'features/personal.dart';
import 'repositories/demo.dart';
import 'repositories/drafts.dart';
import 'features/capture.dart';
import 'features/record.dart';

class VoiceMap extends StatelessWidget {
  const VoiceMap({
    super.key,
    this.repository = const DemoRepository(),
    this.openStore = DraftStore.open,
  });
  final Future<DraftStore> Function()? openStore;
  final VoiceRepository repository;
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'VoiceMap',
    debugShowCheckedModeBanner: false,
    theme: theme,
    home: Home(repository, openStore),
  );
}

class Home extends StatefulWidget {
  const Home(this.repository, this.openStore, {super.key});
  final Future<DraftStore> Function()? openStore;
  final VoiceRepository repository;
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  Library? library;
  bool failed = false;
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final data = await widget.repository.load();
      final store = await widget.openStore?.call();
      final drafts = await store?.restore();
      if (mounted) {
        setState(
          () => library = Library(
            data,
            store: store,
            saved: drafts,
            api: emulatorMode && store != null ? EmulatorApi(store.root) : null,
          ),
        );
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    library?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = library;
    if (vm == null) {
      return Scaffold(
        body: Center(
          child: failed
              ? FilledButton(
                  onPressed: () {
                    setState(() => failed = false);
                    load();
                  },
                  child: const Text('Demo unavailable · Retry'),
                )
              : const CircularProgressIndicator(semanticsLabel: 'Loading demo'),
        ),
      );
    }
    void navigate(int index) {
      if (vm.tab == index) return;
      final capture = vm.capture;
      if (vm.tab == 1 &&
          capture != null &&
          (capture.preview != null ||
              ![Stage.idle, Stage.error].contains(capture.stage))) {
        notice(context, 'Finish or discard the recording before leaving.');
        return;
      }
      vm.navigate(index);
    }

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) => PopScope(
        canPop: vm.tab == 0,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) navigate(0);
        },
        child: Scaffold(
          body: SafeArea(
            bottom: false,
            minimum: const EdgeInsets.only(top: 60),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 580),
                child: LayoutBuilder(
                  builder: (_, bounds) => ListView(
                    key: PageStorageKey(vm.tab),
                    padding: const EdgeInsets.fromLTRB(edge, 0, edge, 12),
                    children: [
                      switch (vm.tab) {
                        0 => Explore(vm, viewportHeight: bounds.maxHeight),
                        1 => RecordView(vm),
                        _ => Mine(vm),
                      },
                    ],
                  ),
                ),
              ),
            ),
          ),
          bottomNavigationBar: ColoredBox(
            color: surface,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 12,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (final (i, name) in [
                      'Explore',
                      'Record',
                      'My voices',
                    ].indexed)
                      Expanded(
                        child: Hit(
                          ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 100),
                            child: Container(
                              width: double.infinity,
                              constraints: const BoxConstraints(minHeight: 53),
                              padding: const EdgeInsets.symmetric(
                                vertical: 6,
                                horizontal: 3,
                              ),
                              decoration: box(
                                vm.tab == i ? raised : Colors.transparent,
                                16,
                              ),
                              child: Center(
                                heightFactor: 1,
                                child: Text(
                                  name,
                                  textAlign: TextAlign.center,
                                  style: type(
                                    15,
                                    color: vm.tab == i ? mint : muted,
                                    weight: semi,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          () => navigate(i),
                          selected: vm.tab == i,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
