import 'package:flutter/material.dart';
import '../core/design.dart';
import '../core/card.dart';
import 'library.dart';
import 'live_map.dart';
import 'location.dart';
import '../models/geo.dart';

class Explore extends StatelessWidget {
  const Explore(this.vm, {required this.viewportHeight, super.key});
  final Library vm;
  final double viewportHeight;
  @override
  Widget build(BuildContext context) {
    final current = vm.selected;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Heading('VoiceMap', 'Every place has a voice.'),
        if (vm.api != null) ...[
          TextButton(
            onPressed: vm.loadingArea ? null : vm.discover,
            child: Text(
              vm.areaFailed
                  ? 'Test posts unavailable · Retry'
                  : vm.loadingArea
                  ? 'Loading test posts…'
                  : vm.connected
                  ? 'Refresh approved test posts'
                  : 'Load approved test posts',
            ),
          ),
          if (vm.loadingArea) const LinearProgressIndicator(),
        ],
        gap(9),
        Wrap(
          spacing: 8,
          children: [
            for (final (i, name) in Library.categories.indexed)
              Hit(
                Container(
                  constraints: BoxConstraints(
                    minWidth: const [85.0, 77.0, 72.0, 84.0][i],
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: box(vm.filter == i ? mint : raised, 22),
                  child: Text(
                    name,
                    style: type(
                      13,
                      color: vm.filter == i ? ink : paper,
                      weight: medium,
                    ),
                  ),
                ),
                () => vm.changeFilter(i),
                selected: vm.filter == i,
              ),
          ],
        ),
        gap(10),
        LayoutBuilder(
          builder: (context, c) {
            // Reserve the header, filters, card and privacy note at normal scale.
            // Short screens and large text can still scroll.
            final height = (viewportHeight - 323).clamp(255.0, 420.0);
            return SizedBox(
              height: height,
              child: OverflowBox(
                minWidth: c.maxWidth + 16,
                maxWidth: c.maxWidth + 16,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: MapPanel(vm),
                ),
              ),
            );
          },
        ),
        gap(2),
        Row(
          children: [
            Expanded(
              child: Text(
                vm.connected ? 'SAMPLES + TEST · 5 KM' : 'SAMPLES · 5 KM',
                style: type(11, color: muted, weight: bold),
              ),
            ),
            if (vm.nearby.isNotEmpty)
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: EdgeInsets.zero,
                ),
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  useSafeArea: true,
                  builder: (context) => SafeArea(
                    child: ListView(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(20),
                      children: [
                        Text(
                          vm.connected
                              ? 'Samples and test voices'
                              : 'Demo voices',
                          style: type(20, weight: bold),
                        ),
                        for (final v in vm.nearby) ...[gap(12), VoiceCard(v)],
                      ],
                    ),
                  ),
                ),
                child: Text('List view', style: type(12, color: muted)),
              ),
          ],
        ),
        if (current != null)
          VoiceCard(current)
        else
          Panel(
            Column(
              children: [
                const Text('No voices here'),
                TextButton(
                  onPressed: () {
                    vm.move(Area.sample, recenter: true);
                    vm.changeFilter(0);
                  },
                  child: const Text('Reset sample area & filters'),
                ),
              ],
            ),
          ),
        gap(19),
        Text('Approximate locations only', style: type(13, color: muted)),
      ],
    );
  }
}

class MapPanel extends StatefulWidget {
  const MapPanel(this.vm, {super.key, this.session});
  final Library vm;
  final MapSession? session;
  @override
  State<MapPanel> createState() => _MapPanelState();
}

class _MapPanelState extends State<MapPanel> {
  late final session = widget.session ?? MapSession();
  final transform = TransformationController();
  bool busy = false;
  Library get vm => widget.vm;
  @override
  void initState() {
    super.initState();
    if (widget.session == null) session.begin();
    session.addListener(_changed);
  }

  void _changed() {
    if (session.mode == MapMode.failed) vm.move(Area.sample, recenter: true);
    setState(() {});
  }

  @override
  void dispose() {
    session.removeListener(_changed);
    if (widget.session == null) session.dispose();
    transform.dispose();
    super.dispose();
  }

  void reset() {
    transform.value = Matrix4.identity();
    vm.move(Area.sample, recenter: true);
  }

  void message(String text, {SnackBarAction? action}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), action: action));
  }

  Future<void> locate() async {
    final service = LocationService();
    setState(() => busy = true);
    try {
      final area = await service.locate();
      if (!mounted ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
          ModalRoute.of(context)?.isCurrent == false) {
        return;
      }
      transform.value = Matrix4.identity();
      vm.move(area, recenter: true);
      message('Searching around your approximate area.');
    } on LocationIssue catch (issue) {
      if (!mounted) return;
      final settings =
          issue == LocationIssue.blocked || issue == LocationIssue.disabled;
      message(
        issue.message,
        action: settings
            ? SnackBarAction(
                label: 'Settings',
                onPressed: () async {
                  try {
                    if (await service.settings(issue)) return;
                  } catch (_) {}
                  if (mounted) {
                    message('Open Android settings to change location access.');
                  }
                },
              )
            : null,
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final demo = session.mode == MapMode.demo || session.mode == MapMode.failed;
    final failed = session.mode == MapMode.failed;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!demo)
          LiveMap(vm, session)
        else
          InteractiveViewer(
            transformationController: transform,
            maxScale: 4,
            child: CustomPaint(
              painter: const Streets(),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  for (final (i, voice) in vm.nearby.indexed)
                    Align(
                      alignment:
                          const {
                            'corner': Alignment(-.54, -.45),
                            'cafe': Alignment(.51, -.25),
                            'rain': Alignment(-.11, .39),
                            'river': Alignment(.8, .71),
                            'walk': Alignment(.2, .05),
                          }[voice.id] ??
                          Alignment(
                            (i % 4 - 1.5) * .48,
                            ((i ~/ 4) % 6 - 2.5) * .24,
                          ),
                      child: Hit(
                        Container(
                          constraints: const BoxConstraints(
                            minWidth: 56,
                            minHeight: 32,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: mint,
                            borderRadius: BorderRadius.circular(22),
                            border: Border.all(
                              width: 2,
                              color: voice == vm.selected ? paper : mint,
                            ),
                          ),
                          child: Center(
                            widthFactor: 1,
                            heightFactor: 1,
                            child: Text(
                              voice.time,
                              style: type(13, color: ink, weight: bold),
                            ),
                          ),
                        ),
                        () => vm.select(voice),
                        selected: voice == vm.selected,
                        label:
                            'Select ${voice.title}, ${voice.seconds} seconds',
                      ),
                    ),
                ],
              ),
            ),
          ),
        if (session.mode == MapMode.loading)
          const Center(
            child: CircularProgressIndicator(semanticsLabel: 'Loading map'),
          ),
        Positioned(
          top: 8,
          left: 8,
          right: demo ? 8 : 48,
          child: Row(
            children: [
              if (demo)
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      style: TextButton.styleFrom(
                        backgroundColor: bg,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                      ),
                      onPressed: failed
                          ? () => session.begin()
                          : () => message(
                              'Illustrative map. Set MAPBOX_ACCESS_TOKEN at build time for live maps.',
                            ),
                      child: Text(
                        failed
                            ? 'DEMO MAP · Live failed · Retry'
                            : 'DEMO MAP · No token',
                        style: type(11, color: paper, weight: bold),
                      ),
                    ),
                  ),
                ),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: bg,
                  foregroundColor: mint,
                ),
                tooltip: 'Return to sample area',
                onPressed: reset,
                icon: const Icon(Icons.home_outlined),
              ),
              IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: bg,
                  foregroundColor: mint,
                ),
                tooltip: 'Use approximate location',
                onPressed: busy ? null : locate,
                icon: busy
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.my_location),
              ),
            ],
          ),
        ),
        if (demo)
          Positioned(
            bottom: 8,
            left: 8,
            child: IconButton.filled(
              tooltip: 'Zoom demo map',
              style: IconButton.styleFrom(
                backgroundColor: bg,
                foregroundColor: paper,
              ),
              onPressed: () {
                transform.value = transform.value.getMaxScaleOnAxis() > 1
                    ? Matrix4.identity()
                    : (Matrix4.identity()..scaleByDouble(1.5, 1.5, 1, 1));
              },
              icon: const Icon(Icons.zoom_in),
            ),
          ),
      ],
    );
  }
}

class Streets extends CustomPainter {
  const Streets();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(mapColor, BlendMode.src);
    canvas.scale(size.width / 358, size.height / 360);
    final pen = Paint()
      ..color = street
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 5; i++) {
      final x = 94.0 * i;
      canvas.drawLine(Offset(x - 40, 0), Offset(x + 120, 360), pen);
      canvas.drawLine(Offset(x + 9, 0), Offset(x - 108, 360), pen);
      final y = 57.0 + 68 * i;
      canvas.drawLine(Offset(0, y), Offset(358, y + 50), pen);
    }
  }

  @override
  bool shouldRepaint(Streets oldDelegate) => false;
}
