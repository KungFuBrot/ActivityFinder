/// Colours, theme and the small building blocks that all pages share.
library;

import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import 'texts.dart';

abstract final class Palette {
  static const background = Color(0xFF0A0C11);
  static const surface = Color(0xFF12151C);
  static const raised = Color(0xFF1A1E27);
  static const border = Color(0x17FFFFFF);
  static const text = Color(0xFFEEF0F6);
  static const muted = Color(0xFFA3ABBB);
  static const accent = Color(0xFFFFB86B);
  static const tint = Color(0x26FFB86B);
  static const good = Color(0xFF5DD39E);
  static const kids = Color(0xFFFF8FB1);
  static const rain = Color(0xFF6BB8FF);
}

ThemeData appTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: Palette.accent, brightness: Brightness.dark).copyWith(
    primary: Palette.accent,
    onPrimary: Palette.background,
    surface: Palette.background,
    onSurface: Palette.text,
    onSurfaceVariant: Palette.muted,
    outline: const Color(0x40FFFFFF),
    outlineVariant: Palette.border,
  );
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: Palette.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: Palette.background,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: TextStyle(color: Palette.text, fontSize: 20, fontWeight: FontWeight.w700),
    ),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: Palette.surface, indicatorColor: Color(0x33FFB86B)),
    dividerTheme: const DividerThemeData(color: Palette.border, space: 1, thickness: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Palette.surface,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0x33FFFFFF)),
      ),
      helperMaxLines: 3,
      errorMaxLines: 3,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(minimumSize: const Size(64, 50), shape: shape, textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
    ),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Palette.surface, showDragHandle: true),
    snackBarTheme: const SnackBarThemeData(backgroundColor: Palette.raised, contentTextStyle: TextStyle(color: Palette.text), behavior: SnackBarBehavior.floating),
  );
}

const mutedText = TextStyle(color: Palette.muted, fontSize: 14, height: 1.4);
const titleText = TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.3);

/// A rounded surface; tappable if [onTap] is set.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(16), this.border});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color? border;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Material(
      color: Palette.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: border ?? Palette.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: SizedBox(width: double.infinity, child: child)),
      ),
    ),
  );
}

/// Two to four views side by side, one of them active. Equal widths, large targets.
class Choice<T> extends StatelessWidget {
  const Choice({super.key, required this.selected, required this.options, required this.onChanged});

  final T selected;
  final Map<T, String> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(color: Palette.surface, borderRadius: BorderRadius.circular(14), border: Border.all(color: Palette.border)),
    child: Row(
      children: [
        for (final MapEntry(key: value, value: name) in options.entries)
          Expanded(
            child: Semantics(
              button: true,
              selected: value == selected,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(value),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  constraints: const BoxConstraints(minHeight: 40),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  decoration: BoxDecoration(color: value == selected ? Palette.accent : Colors.transparent, borderRadius: BorderRadius.circular(10)),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      name,
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600, color: value == selected ? Palette.background : Palette.muted),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// Content of a sheet from below. The button always stays visible, and above the sheet
/// remains enough room to close it by tapping next to it.
class SheetBody extends StatelessWidget {
  const SheetBody({super.key, required this.child, required this.done});

  final Widget child;
  final String done;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.78),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 12), child: child)),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(context), child: Text(done))),
        ),
      ],
    ),
  );
}

/// Heading of a section.
class Heading extends StatelessWidget {
  const Heading(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.2)));
}

/// Opens an address in the browser. Only https, also for addresses from downloaded data.
Future<void> openLink(BuildContext context, String url) async {
  final messenger = ScaffoldMessenger.of(context);
  final failed = Texts.of(context)('Der Link ließ sich nicht öffnen.', 'The link could not be opened.');
  final uri = Uri.tryParse(url);
  var opened = false;
  if (uri != null && uri.scheme == 'https') {
    try {
      opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    } on Object {
      opened = false;
    }
  }
  if (!opened) messenger.showSnackBar(SnackBar(content: Text(failed)));
}

class LinkButton extends StatelessWidget {
  const LinkButton(this.text, this.url, {super.key});

  final String text, url;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
      onPressed: () => openLink(context, url),
      icon: const Icon(Icons.open_in_new, size: 18),
      label: Text(text),
    ),
  );
}

/// The app's sign: the sun coming up.
class SunMark extends StatelessWidget {
  const SunMark({super.key, this.size = 28});

  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: CustomPaint(size: Size.square(size), painter: _SunPainter()));
}

class _SunPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 32);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 32, 32), const Radius.circular(8)), Paint()..color = Palette.raised);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    const middle = Offset(16, 20.5);
    canvas.drawArc(Rect.fromCircle(center: middle, radius: 5.6), pi, pi, true, Paint()..color = Palette.accent);
    for (final angle in [-pi + 0.12, -pi * 0.75, -pi / 2, -pi / 4, -0.12]) {
      final direction = Offset(cos(angle), sin(angle));
      canvas.drawLine(middle + direction * 8.6, middle + direction * 11.4, line..color = Palette.accent);
    }
    canvas.drawLine(const Offset(6, 24.6), const Offset(26, 24.6), line..color = Palette.text);
  }

  @override
  bool shouldRepaint(_SunPainter oldDelegate) => false;
}

/// An icon on a soft patch of its colour.
class IconPatch extends StatelessWidget {
  const IconPatch(this.icon, this.color, {super.key, this.size = 44});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(size * 0.28)),
      child: Icon(icon, color: color, size: size * 0.52),
    ),
  );
}

/// A small label, such as "Kostenlos".
class Tag extends StatelessWidget {
  const Tag(this.text, {super.key, this.color = Palette.muted, this.icon});

  final String text;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(7)),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 4)],
        Flexible(child: Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: color))),
      ],
    ),
  );
}

/// One of several filters in a row.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.selected, required this.onTap, this.icon, this.leading, this.color = Palette.accent});

  final String text;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Widget? leading;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? color : Palette.surface,
      shape: StadiumBorder(side: BorderSide(color: selected ? color : const Color(0x26FFFFFF))),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: EdgeInsets.fromLTRB(leading == null ? 13 : 5, 4, 14, 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (leading != null) ...[leading!, const SizedBox(width: 8)],
                if (icon != null) ...[Icon(icon, size: 18, color: selected ? Palette.background : color), const SizedBox(width: 7)],
                Text(text, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: selected ? Palette.background : Palette.text)),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// Filters side by side that can be pushed sideways.
class PillRow extends StatelessWidget {
  const PillRow({super.key, required this.children, this.controller});

  final List<Widget> children;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: controller,
    scrollDirection: Axis.horizontal,
    padding: const EdgeInsets.symmetric(horizontal: 16),
    child: Row(children: [for (final (i, child) in children.indexed) Padding(padding: EdgeInsets.only(left: i == 0 ? 0 : 8), child: child)]),
  );
}

/// What to say when there is nothing to show.
class EmptyNote extends StatelessWidget {
  const EmptyNote({super.key, required this.icon, required this.title, this.text, this.action, this.onAction});

  final IconData icon;
  final String title;
  final String? text, action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 20),
    child: Column(
      children: [
        Icon(icon, size: 42, color: Palette.muted),
        const SizedBox(height: 12),
        Text(title, style: titleText, textAlign: TextAlign.center),
        if (text != null) Padding(padding: const EdgeInsets.only(top: 6), child: Text(text!, style: mutedText, textAlign: TextAlign.center)),
        if (action != null) Padding(padding: const EdgeInsets.only(top: 16), child: FilledButton(onPressed: onAction, child: Text(action!))),
      ],
    ),
  );
}
