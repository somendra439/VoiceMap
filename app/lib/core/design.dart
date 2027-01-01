import 'package:flutter/material.dart';
import '../repositories/emulator.dart';

const bg = Color(0xff101214),
    paper = Color(0xfff4f5f7),
    muted = Color(0xffa7b0ba),
    mint = Color(0xff34d399),
    ink = Color(0xff10251d),
    surface = Color(0xff1a1e23),
    raised = Color(0xff252b30),
    mapColor = Color(0xff202c2d),
    street = Color(0xff435151),
    track = Color(0xff343c43);
const edge = 24.0;
const bold = FontWeight.w700, semi = FontWeight.w600, medium = FontWeight.w500;
TextStyle type(
  double size, {
  Color color = paper,
  FontWeight weight = FontWeight.w400,
}) => TextStyle(
  fontFamily: 'Inter',
  fontSize: size,
  height: 1.22,
  color: color,
  fontWeight: weight,
  fontVariations: [FontVariation('wght', weight.value.toDouble())],
  letterSpacing: 0,
);
BoxDecoration box(Color color, [double radius = 18]) =>
    BoxDecoration(color: color, borderRadius: BorderRadius.circular(radius));
Widget gap(double h) => SizedBox(height: h);
ThemeData get theme => ThemeData(
  brightness: Brightness.dark,
  scaffoldBackgroundColor: bg,
  fontFamily: 'Inter',
  colorScheme: const ColorScheme.dark(
    primary: mint,
    onPrimary: ink,
    surface: surface,
    onSurface: paper,
  ),
  splashFactory: NoSplash.splashFactory,
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 52),
      textStyle: type(15, weight: semi),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
  ),
  bottomSheetTheme: const BottomSheetThemeData(backgroundColor: surface),
);

class Hit extends StatelessWidget {
  const Hit(this.child, this.action, {super.key, this.label, this.selected});
  final Widget child;
  final VoidCallback action;
  final String? label;
  final bool? selected;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: label != null,
    onTap: label == null ? null : action,
    child: InkWell(
      onTap: action,
      borderRadius: BorderRadius.circular(16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        child: Align(widthFactor: 1, heightFactor: 1, child: child),
      ),
    ),
  );
}

class Heading extends StatelessWidget {
  const Heading(this.title, this.subtitle, {super.key});
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(title, style: type(29, weight: bold)),
          ),
          const DemoLabel(),
        ],
      ),
      gap(6),
      Text(subtitle, style: type(14, color: muted)),
    ],
  );
}

class DemoLabel extends StatelessWidget {
  const DemoLabel({super.key});
  @override
  Widget build(BuildContext context) => Text(
    emulatorMode ? 'EMULATOR' : 'DEMO',
    style: type(10, color: muted, weight: bold),
  );
}

class Panel extends StatelessWidget {
  const Panel(this.child, {super.key, this.radius = 18, this.padding = 16});
  final Widget child;
  final double radius, padding;
  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: EdgeInsets.all(padding),
    decoration: box(surface, radius),
    child: child,
  );
}

void notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: raised,
        content: Text(message, style: type(14)),
      ),
    );
}
