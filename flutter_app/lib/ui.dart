import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

const ink = Color(0xff17182f),
    muted = Color(0xff5b627b),
    accent = Color(0xff5856df),
    soft = Color(0xfff0f1ff),
    line = Color(0xffe4e6f1),
    paper = Color(0xfff8f9ff);
const lift = [
  BoxShadow(color: Color(0x135066af), blurRadius: 32, offset: Offset(0, 12)),
];

TextStyle type(
  double size, {
  Color color = ink,
  int weight = 500,
  double? spacing,
  double height = 1.35,
}) => TextStyle(
  fontFamily: 'DM Sans',
  fontSize: size,
  height: height,
  color: color,
  fontWeight: FontWeight.values[(weight ~/ 100) - 1],
  letterSpacing: spacing ?? (size >= 28 ? -size * .045 : -size * .014),
);

BoxDecoration box({
  Color color = Colors.white,
  double radius = 20,
  Color? border,
  bool shadow = false,
}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(radius),
  border: border == null ? null : Border.all(color: border),
  boxShadow: shadow ? lift : null,
);

class Sky extends StatelessWidget {
  const Sky({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    Widget wash(Alignment center, double radius, Color color) =>
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: center,
                radius: radius,
                colors: [color, color.withValues(alpha: 0)],
              ),
            ),
          ),
        );
    return ColoredBox(
      color: const Color(0xfffcfdff),
      child: Stack(
        children: [
          wash(const Alignment(-.8, .55), .95, const Color(0xffedf0ff)),
          wash(const Alignment(.13, -.86), 1, const Color(0xffe1f1ff)),
          wash(const Alignment(.62, .22), .96, const Color(0xffc5cdff)),
          wash(const Alignment(1, -.97), .76, const Color(0xffffefd6)),
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x64ffffff),
                    Color(0x00ffffff),
                    Color(0x00ffffff),
                    Colors.white,
                  ],
                  stops: [0, .25, .76, 1],
                ),
              ),
            ),
          ),
          child,
        ],
      ),
    );
  }
}

class Mark extends StatelessWidget {
  const Mark({super.key, this.size = 36});
  final double size;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _Book());
}

class _Book extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 40);
    canvas.drawPath(
      Path()
        ..moveTo(3, 7)
        ..quadraticBezierTo(3, 3, 7, 5)
        ..lineTo(18, 10)
        ..lineTo(18, 36)
        ..lineTo(6, 31)
        ..quadraticBezierTo(3, 30, 3, 27)
        ..close(),
      Paint()..color = ink,
    );
    canvas.drawPath(
      Path()
        ..moveTo(21, 10)
        ..lineTo(33, 4)
        ..quadraticBezierTo(37, 3, 37, 7)
        ..lineTo(37, 26)
        ..quadraticBezierTo(37, 29, 34, 30)
        ..lineTo(21, 36)
        ..close(),
      Paint()..color = const Color(0xff6766ed),
    );
    canvas.drawPath(
      Path()
        ..moveTo(29, 11)
        ..quadraticBezierTo(30, 17, 35, 18)
        ..quadraticBezierTo(30, 19, 29, 25)
        ..quadraticBezierTo(28, 19, 23, 18)
        ..quadraticBezierTo(28, 17, 29, 11)
        ..close(),
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_Book old) => false;
}

class Brand extends StatelessWidget {
  const Brand({super.key, this.small = false});
  final bool small;
  @override
  Widget build(BuildContext context) => Tap(
    action: () => context.go('/'),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Mark(size: small ? 29 : 37),
        SizedBox(width: small ? 5 : 8),
        Text(
          'PDFMind',
          style: type(small ? 20 : 26, weight: 800, spacing: -1.2),
        ),
      ],
    ),
  );
}

class Tap extends StatelessWidget {
  const Tap({super.key, required this.action, required this.child});
  final VoidCallback action;
  final Widget child;
  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: action,
        child: child,
      ),
    ),
  );
}

class ActionButton extends StatelessWidget {
  const ActionButton(
    this.label,
    this.action, {
    super.key,
    this.icon,
    this.light = false,
    this.compact = false,
    this.trailing = false,
  });
  final String label;
  final VoidCallback? action;
  final IconData? icon;
  final bool light, compact, trailing;
  @override
  Widget build(BuildContext context) {
    final symbol = Icon(icon, size: compact ? 17 : 20);
    return FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: light ? Colors.white : ink,
        foregroundColor: light ? ink : Colors.white,
        side: light ? const BorderSide(color: line) : null,
        minimumSize: Size(0, compact ? 45 : 54),
        visualDensity: VisualDensity.standard,
        padding: EdgeInsets.symmetric(horizontal: compact ? 17 : 24),
        shape: const StadiumBorder(),
        textStyle: type(compact ? 14 : 16, weight: 600),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onPressed: action,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 9,
        children: [
          if (icon != null && !trailing) symbol,
          Text(label),
          if (icon != null && trailing) symbol,
        ],
      ),
    );
  }
}

class Bot extends StatelessWidget {
  const Bot(this.size, {super.key});
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/mind.png',
    width: size,
    height: size,
    filterQuality: FilterQuality.medium,
    excludeFromSemantics: true,
  );
}

class TileIcon extends StatelessWidget {
  const TileIcon(this.icon, this.color, {super.key, this.size = 52});
  final IconData icon;
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: Stack(
      children: [
        Transform.rotate(
          angle: .17,
          child: Container(
            decoration: box(
              color: color.withValues(alpha: .22),
              radius: size * .32,
            ),
          ),
        ),
        Transform.rotate(
          angle: -.08,
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color.lerp(color, Colors.white, .34)!, color],
              ),
              borderRadius: BorderRadius.circular(size * .31),
              boxShadow: [
                BoxShadow(
                  color: color.withValues(alpha: .21),
                  blurRadius: 15,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: Colors.white, size: size * .57),
          ),
        ),
      ],
    ),
  );
}

void notice(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String detail,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(title, style: type(24, weight: 700)),
        content: Text(detail, style: type(15, color: muted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ActionButton(action, () => Navigator.pop(ctx, true), compact: true),
        ],
      ),
    ) ??
    false;
