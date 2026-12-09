import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'widgets.dart';
import '../i18n.dart';

/// Ayarlar gibi uzak yerlerden turu başlatmak için: değeri artınca Shell turu açar.
final tourRequest = ValueNotifier<int>(0);

class TourStep {
  const TourStep({required this.title, required this.body, this.target, this.onEnter});
  final String title, body;

  /// Öne çıkarılacak öğe; yoksa kart ortada durur.
  final GlobalKey? target;

  /// Adıma gelince çalışır (ör. ilgili sayfayı arkada aç).
  final VoidCallback? onEnter;
}

/// Ekranı karartıp bir öğeyi öne çıkaran, yanında açıklama kartı gösteren adım adım tur.
/// Klavye: → / Enter ileri, ← geri, Esc kapat.
class TourOverlay extends StatefulWidget {
  const TourOverlay({super.key, required this.steps, required this.onClose});
  final List<TourStep> steps;
  final VoidCallback onClose;
  @override
  State<TourOverlay> createState() => _TourOverlayState();
}

class _TourOverlayState extends State<TourOverlay> {
  int _i = 0;
  Rect? _rect;
  final _self = GlobalKey();

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_key);
    _enter();
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_key);
    super.dispose();
  }

  // Sayfa değiştirme (onEnter) çizim sırasında yapılamaz: bir sonraki kareye bırakılır.
  void _enter() {
    final step = _i;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || step != _i) return;
      widget.steps[step].onEnter?.call();
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    });
  }

  /// Hedefin konumunu kendi koordinatlarımıza çevirir. Kenar çubuğu açılırken kayabileceği için
  /// konum değişmişse bir kare sonra yeniden ölçer.
  void _measure() {
    if (!mounted) return;
    final target = widget.steps[_i].target?.currentContext?.findRenderObject() as RenderBox?;
    final me = _self.currentContext?.findRenderObject() as RenderBox?;
    Rect? r;
    if (target != null && me != null && target.attached && target.hasSize) {
      final o = me.globalToLocal(target.localToGlobal(Offset.zero));
      r = (o & target.size).inflate(6);
    }
    if (r != _rect) {
      setState(() => _rect = r);
      WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
    }
  }

  void _go(int d) {
    final n = _i + d;
    if (n < 0) return;
    if (n >= widget.steps.length) return widget.onClose();
    setState(() => _i = n);
    _enter();
  }

  // Klavye odağı nerede olursa olsun tur açıkken tuşları yakalar.
  bool _key(KeyEvent e) {
    if (e is! KeyDownEvent) return false;
    final k = e.logicalKey;
    if (k == LogicalKeyboardKey.escape) {
      widget.onClose();
    } else if (k == LogicalKeyboardKey.arrowRight || k == LogicalKeyboardKey.enter) {
      _go(1);
    } else if (k == LogicalKeyboardKey.arrowLeft) {
      _go(-1);
    } else {
      return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final dur = reduce ? Duration.zero : const Duration(milliseconds: 220);
    final step = widget.steps[_i];
    final last = _i == widget.steps.length - 1;
    return Focus(
      autofocus: true,
      child: LayoutBuilder(
        key: _self,
        builder: (context, c) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _measure());
          const cardW = 360.0;
          final r = _rect;
          // Kart hedefin sağında; sığmazsa solunda; hedef yoksa ortada.
          Offset pos;
          if (r == null) {
            pos = Offset((c.maxWidth - cardW) / 2, c.maxHeight / 2 - 110);
          } else {
            final right = r.right + 16 + cardW <= c.maxWidth - 16;
            final x = right ? r.right + 16 : (r.left - 16 - cardW).clamp(16.0, c.maxWidth - cardW - 16);
            pos = Offset(x, r.top.clamp(16.0, c.maxHeight - 240));
          }
          return Stack(children: [
            // Karartma; tıklamalar arkaya geçmez.
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {},
                child: TweenAnimationBuilder<Rect?>(
                  tween: RectTween(end: r ?? Rect.fromCenter(center: c.biggest.center(Offset.zero), width: 0, height: 0)),
                  duration: dur,
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => CustomPaint(painter: _DimPainter(v)),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: dur,
              curve: Curves.easeOutCubic,
              left: pos.dx,
              top: pos.dy,
              width: cardW,
              child: Semantics(
                liveRegion: true,
                label: tx('Tanıtım turu, adım ${_i + 1} / ${widget.steps.length}', 'Tour, step ${_i + 1} of ${widget.steps.length}'),
                child: Material(
                  color: C.surface,
                  borderRadius: BorderRadius.circular(12),
                  elevation: 0,
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: C.line)),
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${_i + 1} / ${widget.steps.length}', style: t(13, color: C.muted, tabular: true)),
                      const SizedBox(height: 6),
                      Text(step.title, style: t(20, w: 700, ls: -0.3)),
                      const SizedBox(height: 8),
                      Text(step.body, style: t(15, color: C.ink2, h: 1.45)),
                      const SizedBox(height: 18),
                      Row(children: [
                        if (!last)
                          TextButton(
                            onPressed: widget.onClose,
                            child: Text(tx('Turu atla', 'Skip tour'), style: t(14, w: 600, color: C.muted)),
                          ),
                        const Spacer(),
                        if (_i > 0) ...[Btn(tx('Geri', 'Back'), kind: BtnKind.outline, height: 40, onTap: () => _go(-1)), const SizedBox(width: 8)],
                        Btn(last ? tx('Bitir', 'Finish') : tx('İleri', 'Next'), height: 40, onTap: () => _go(1)),
                      ]),
                    ]),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _DimPainter extends CustomPainter {
  _DimPainter(this.hole);
  final Rect? hole;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    final h = hole;
    if (h != null && h.width > 1) p.addRRect(RRect.fromRectAndRadius(h, const Radius.circular(10)));
    canvas.drawPath(p, Paint()..color = C.ink.withValues(alpha: 0.55));
    if (h != null && h.width > 1) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(h, const Radius.circular(10)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = C.surface,
      );
    }
  }

  @override
  bool shouldRepaint(_DimPainter old) => old.hole != hole;
}
