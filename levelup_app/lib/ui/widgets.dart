import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import '../i18n.dart';

/// "Le^elUp": v harfi ters dönüp yukarı oka dönüşür. Açılışta bir kez döner.
class Wordmark extends StatefulWidget {
  const Wordmark({super.key, this.size = 24, this.color = C.ink, this.arrow = C.lift});
  final double size;
  final Color color, arrow;
  @override
  State<Wordmark> createState() => _WordmarkState();
}

class _WordmarkState extends State<Wordmark> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 700));
  late final _turn = CurvedAnimation(parent: _c, curve: Curves.easeOutBack);

  @override
  void initState() {
    super.initState();
    final reduce = WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;
    if (reduce) {
      _c.value = 1;
    } else {
      Future.delayed(const Duration(milliseconds: 250), () => mounted ? _c.forward() : null);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = t(widget.size, w: 750, color: widget.color, ls: -widget.size * 0.03, h: 1);
    final arrowW = widget.size * 0.6, arrowH = widget.size * 0.53;
    return Semantics(
      label: 'LevelUp',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
        Text('Le', style: s),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: widget.size * 0.01),
          child: SizedBox(
            width: arrowW,
            height: widget.size * 0.72,
            child: Align(
              alignment: const Alignment(0, 0.62),
              child: AnimatedBuilder(
                animation: _turn,
                builder: (_, _) => Transform.rotate(
                  angle: math.pi * (1 - _turn.value),
                  child: CustomPaint(size: Size(arrowW, arrowH), painter: _ArrowPainter(widget.arrow, widget.size)),
                ),
              ),
            ),
          ),
        ),
        Text('elUp', style: s),
      ]),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter(this.color, this.fontSize);
  final Color color;
  final double fontSize;
  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 11.3, sy = size.height / 10;
    final p = Path()
      ..moveTo(1.4 * sx, 10 * sy)
      ..lineTo(5.65 * sx, 1.6 * sy)
      ..lineTo(9.9 * sx, 10 * sy);
    canvas.drawPath(
        p,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.7 * sx
          ..strokeJoin = StrokeJoin.miter);
  }

  @override
  bool shouldRepaint(_ArrowPainter o) => o.color != color;
}

/// Beyaz yüzey, ince çizgi, gölgesiz.
/// Yan yana kartlar: hepsi en uzununun boyunu alır (IntrinsicHeight + stretch).
/// İçinde LayoutBuilder / kaydırılabilir liste olan kartlarda kullanma.
class EqualRow extends StatelessWidget {
  const EqualRow({super.key, required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: children));
}

/// Tıklanınca bir yere götüren kart: imleç el olur, klavyeyle de seçilebilir.
class TapCard extends StatelessWidget {
  const TapCard({super.key, required this.label, required this.onTap, required this.child});
  final String label;
  final VoidCallback onTap;
  final Widget child;
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Tooltip(
          message: label,
          waitDuration: const Duration(milliseconds: 600),
          child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(10), child: child),
        ),
      );
}

class Panel extends StatelessWidget {
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(24, 22, 24, 22), this.dark = false});
  final Widget child;
  final EdgeInsets padding;
  final bool dark;
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(
          color: dark ? C.ink : C.surface,
          borderRadius: BorderRadius.circular(10),
          border: dark ? null : Border.all(color: C.line),
        ),
        child: child,
      );
}

class Btn extends StatelessWidget {
  const Btn(this.label, {super.key, required this.onTap, this.icon, this.kind = BtnKind.primary, this.height = 48, this.expand = false});
  final String label;
  final VoidCallback? onTap;
  final IconData? icon;
  final BtnKind kind;
  final double height;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, side) = switch (kind) {
      BtnKind.primary => (C.lift, Colors.white, BorderSide.none),
      BtnKind.outline => (Colors.transparent, C.ink, const BorderSide(color: C.ink, width: 1.5)),
      BtnKind.light => (C.nightText, C.night, BorderSide.none),
      BtnKind.ghostNight => (Colors.transparent, C.nightText, const BorderSide(color: Color(0xFF3A4A66), width: 1.5)),
    };
    return SizedBox(
      height: height,
      width: expand ? double.infinity : null,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          disabledBackgroundColor: kind == BtnKind.primary ? C.lineSoft : bg.withValues(alpha: bg.a * 0.4),
          side: side,
          padding: EdgeInsets.symmetric(horizontal: expand ? 12 : 22),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          textStyle: t(16, w: 650),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 18, color: onTap == null && kind == BtnKind.primary ? C.muted : fg), const SizedBox(width: 10)],
          Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: t(16, w: 650, color: onTap == null && kind == BtnKind.primary ? C.muted : fg)),
          ),
        ]),
      ),
    );
  }
}

enum BtnKind { primary, outline, light, ghostNight }

class Bar extends StatelessWidget {
  const Bar({super.key, required this.value, this.color = C.lift, this.track = C.lineSoft, this.height = 6});
  final double value;
  final Color color, track;
  final double height;
  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height / 2),
        child: SizedBox(
          height: height,
          child: Stack(children: [
            Positioned.fill(child: ColoredBox(color: track)),
            FractionallySizedBox(widthFactor: value.clamp(0.0, 1.0), heightFactor: 1, alignment: Alignment.centerLeft, child: ColoredBox(color: color)),
          ]),
        ),
      );
}

String fmtNum(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(isEn ? ',' : '.');
    b.write(s[i]);
  }
  return b.toString();
}

String fmtMinutes(int m) {
  if (m < 60) return tx('$m dk', '$m min');
  final h = m ~/ 60, r = m % 60;
  return r == 0 ? tx('$h sa', '$h h') : tx('$h sa $r dk', '$h h $r min');
}
