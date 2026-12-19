import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

const ink = Color(0xff352037);
const muted = Color(0xff705e6b);
const berry = Color(0xffac315b);
const blush = Color(0xffffe5e9);
const plum = Color(0xff562645);
const teal = Color(0xff24756c);
const mint = Color(0xffe0f2ed);
const paper = Color(0xfffffaf7);
const line = Color(0xffefe3e3);

final longDate = DateFormat.yMMMMd();
final shortDate = DateFormat.MMMd();
final fullDate = DateFormat.yMMMEd();

String days(int count) => '$count ${count == 1 ? 'day' : 'days'}';

TextStyle display(double size) => TextStyle(
  fontFamily: defaultTargetPlatform == TargetPlatform.iOS ? 'Georgia' : 'serif',
  fontSize: size,
  letterSpacing: -size * .035,
  height: 1.14,
  fontWeight: FontWeight.w500,
  color: ink,
);

const heading = TextStyle(
  fontSize: 18,
  fontWeight: FontWeight.w700,
  color: ink,
);
const small = TextStyle(fontSize: 14, height: 1.45, color: muted);
const eyebrow = TextStyle(
  color: berry,
  fontSize: 12,
  letterSpacing: 1.4,
  fontWeight: FontWeight.w700,
);

ThemeData petalTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: berry).copyWith(
    primary: berry,
    onPrimary: Colors.white,
    surface: paper,
    onSurface: ink,
    onSurfaceVariant: muted,
    primaryContainer: blush,
    onPrimaryContainer: plum,
    secondaryContainer: blush,
    onSecondaryContainer: plum,
    outlineVariant: line,
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: paper,
    iconTheme: const IconThemeData(color: ink),
    navigationBarTheme: const NavigationBarThemeData(
      elevation: 0,
      height: 72,
      backgroundColor: Colors.white,
      indicatorColor: blush,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 52),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
      ),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: Colors.white,
      selectedColor: blush,
      side: BorderSide(color: Color(0xffe2ced5)),
      shape: StadiumBorder(),
      checkmarkColor: berry,
    ),
  );
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.color = Colors.white,
    this.onTap,
  });
  final Widget child;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: color,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(24),
      side: BorderSide(
        color: color == Colors.white ? line : Colors.transparent,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(18), child: child),
    ),
  );
}

class Blossom extends StatelessWidget {
  const Blossom(this.size, {super.key, this.pale = false});
  final double size;
  final bool pale;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _BlossomPainter(pale));
}

class _BlossomPainter extends CustomPainter {
  const _BlossomPainter(this.pale);
  final bool pale;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    canvas.translate(r, r);
    canvas.scale(r);
    final petal = Path()
      ..moveTo(0, .08)
      ..cubicTo(-.53, -.23, -.48, -.95, -.09, -.99)
      ..cubicTo(.41, -1.04, .53, -.55, 0, .08);
    final paint = Paint();
    for (var i = 0; i < 6; i++) {
      paint.color = pale
          ? (i.isEven ? const Color(0x99ffabad) : const Color(0x99f78393))
          : (i.isEven ? berry : const Color(0xffe65d7d));
      canvas.drawPath(petal, paint);
      canvas.rotate(math.pi / 3);
    }
    canvas.drawCircle(Offset.zero, .2, paint..color = const Color(0xffffcf88));
  }

  @override
  bool shouldRepaint(_BlossomPainter old) => old.pale != pale;
}

class BloomPanel extends StatelessWidget {
  const BloomPanel({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(32),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xffffe7dd), Color(0xffffdee5), Color(0xfff7d7e7)],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Positioned(
            right: -44,
            top: -60,
            child: Blossom(150, pale: true),
          ),
          const Positioned(
            left: -65,
            bottom: -52,
            child: Blossom(170, pale: true),
          ),
          const Positioned(
            left: 28,
            top: 36,
            child: Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
          const Positioned(
            right: 30,
            bottom: 44,
            child: Icon(
              Icons.auto_awesome_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 32),
              child: child,
            ),
          ),
        ],
      ),
    ),
  );
}
