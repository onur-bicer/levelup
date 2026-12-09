import 'package:material_ui/material_ui.dart';

import '../services/win.dart';
import '../theme.dart';
import '../i18n.dart';

/// Windows'un başlık çubuğu yerine uygulamanın kendi çubuğu.
/// Yükseklik ve düğme genişliği runner'daki kCaptionHeight / kButtonsWidth ile aynı olmalı:
/// düğmelerin solundaki her yer sürükleme, çift tık büyütme ve Aero Snap için Windows'a bırakılır.
const kTitleBarHeight = 40.0;
const _btnW = 46.0;
const _toggleW = 52.0; // runner'daki kLeftButtonsWidth ile aynı

class TitleBar extends StatefulWidget {
  const TitleBar({super.key, required this.sidebarWidth, required this.collapsed, required this.onToggleSidebar, required this.onSettings, this.dark = false, this.settingsKey});
  final Key? settingsKey;
  final VoidCallback onSettings;

  /// Kenar çubuğunun o anki (animasyonlu) genişliği.
  final double sidebarWidth;
  final bool collapsed;
  final VoidCallback onToggleSidebar;
  final bool dark;
  @override
  State<TitleBar> createState() => _TitleBarState();
}

class _TitleBarState extends State<TitleBar> {
  bool _max = true;

  @override
  void initState() {
    super.initState();
    Win.channel.setMethodCallHandler((call) async {
      if (call.method == 'maximized' && mounted) setState(() => _max = call.arguments == true);
    });
    Win.isMaximized().then((v) {
      if (mounted && v != null) setState(() => _max = v);
    });
  }

  @override
  void dispose() {
    Win.channel.setMethodCallHandler(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = widget.dark;
    final fg = dark ? C.nightMuted : C.ink2;
    final w = widget.sidebarWidth;
    // Menü kapalıyken düğmenin zemini sayfanınkiyle aynı olsun (odakta gece rengi).
    final onPage = w < _toggleW;
    return SizedBox(
      height: kTitleBarHeight,
      child: Row(children: [
        Container(
          width: _toggleW,
          color: onPage && dark ? C.night : C.bg,
          alignment: Alignment.center,
          child: _SidebarToggle(collapsed: widget.collapsed, dark: onPage && dark, onTap: widget.onToggleSidebar),
        ),
        // Kenar çubuğunun devamı: çizgisi yukarıya kadar kesintisiz uzansın.
        if (w > _toggleW)
          Container(
            width: w - _toggleW,
            decoration: const BoxDecoration(color: C.bg, border: Border(right: BorderSide(color: C.line))),
          ),
        Expanded(
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            color: dark ? C.night : C.bg,
            child: Row(children: [
              const Spacer(),
              // Ayarlar: pencere düğmelerinden biraz ayrık (runner bu 48 pikseli de tıklanabilir bırakır).
              Padding(padding: const EdgeInsets.only(right: 10), child: _IconBtn(key: widget.settingsKey, tooltip: tx('Ayarlar', 'Settings'), icon: Icons.settings_outlined, dark: dark, onTap: widget.onSettings)),
              _WinBtn(tooltip: tx('Küçült', 'Minimize'), glyph: _Glyph.min, fg: fg, dark: dark, onTap: Win.minimize),
              _WinBtn(
                tooltip: _max ? tx('Önceki boyut', 'Restore') : tx('Büyüt', 'Maximize'),
                glyph: _max ? _Glyph.restore : _Glyph.max,
                fg: fg,
                dark: dark,
                onTap: Win.toggleMaximize,
              ),
              _WinBtn(tooltip: tx('Kapat', 'Close'), glyph: _Glyph.close, fg: fg, dark: dark, danger: true, onTap: Win.close),
            ]),
          ),
        ),
      ]),
    );
  }
}

enum _Glyph { min, max, restore, close }

class _WinBtn extends StatefulWidget {
  const _WinBtn({required this.tooltip, required this.glyph, required this.fg, required this.dark, required this.onTap, this.danger = false});
  final String tooltip;
  final _Glyph glyph;
  final Color fg;
  final bool dark, danger;
  final VoidCallback onTap;
  @override
  State<_WinBtn> createState() => _WinBtnState();
}

class _WinBtnState extends State<_WinBtn> {
  bool _hover = false, _down = false;

  @override
  Widget build(BuildContext context) {
    final hoverBg = widget.danger ? C.danger : (widget.dark ? const Color(0x1FFFFFFF) : C.tray);
    final bg = _hover ? (_down ? hoverBg.withValues(alpha: hoverBg.a * 0.8) : hoverBg) : Colors.transparent;
    final fg = _hover && widget.danger ? Colors.white : (_hover ? (widget.dark ? C.nightText : C.ink) : widget.fg);
    return Semantics(
      button: true,
      label: widget.tooltip,
      child: MouseRegion(
        onEnter: (_) => setState(() => _hover = true),
        onExit: (_) => setState(() => _hover = _down = false),
        child: GestureDetector(
          onTapDown: (_) => setState(() => _down = true),
          onTapCancel: () => setState(() => _down = false),
          onTapUp: (_) => setState(() => _down = false),
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 90),
            width: _btnW,
            height: kTitleBarHeight,
            color: bg,
            child: CustomPaint(painter: _GlyphPainter(widget.glyph, fg)),
          ),
        ),
      ),
    );
  }
}

/// Windows'un ince çizgili düğme simgeleri; uygulamanın mürekkep rengiyle.
class _GlyphPainter extends CustomPainter {
  _GlyphPainter(this.glyph, this.color);
  final _Glyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.1
      ..style = PaintingStyle.stroke;
    final c = size.center(Offset.zero);
    const h = 5.0; // yarım genişlik
    switch (glyph) {
      case _Glyph.min:
        canvas.drawLine(c + const Offset(-h, 0), c + const Offset(h, 0), p);
      case _Glyph.max:
        canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: h * 2, height: h * 2), const Radius.circular(1.5)), p);
      case _Glyph.restore:
        final front = Rect.fromCenter(center: c + const Offset(-1.5, 1.5), width: h * 1.6, height: h * 1.6);
        canvas.drawRRect(RRect.fromRectAndRadius(front, const Radius.circular(1.5)), p);
        final back = Path()
          ..moveTo(front.left + 3, front.top - 0.5)
          ..lineTo(front.left + 3, front.top - 3)
          ..lineTo(front.right + 3, front.top - 3)
          ..lineTo(front.right + 3, front.bottom - 3)
          ..lineTo(front.right + 0.5, front.bottom - 3);
        canvas.drawPath(back, p);
      case _Glyph.close:
        canvas.drawLine(c + const Offset(-h, -h), c + const Offset(h, h), p);
        canvas.drawLine(c + const Offset(h, -h), c + const Offset(-h, h), p);
    }
  }

  @override
  bool shouldRepaint(_GlyphPainter old) => old.glyph != glyph || old.color != color;
}

/// Menüyü aç/kapa: panel simgesi; açıkken sol şerit dolu.
class _SidebarToggle extends StatefulWidget {
  const _SidebarToggle({required this.collapsed, required this.dark, required this.onTap});
  final bool collapsed, dark;
  final VoidCallback onTap;
  @override
  State<_SidebarToggle> createState() => _SidebarToggleState();
}

class _SidebarToggleState extends State<_SidebarToggle> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final fg = widget.dark ? (_hover ? C.nightText : C.nightMuted) : (_hover ? C.ink : C.ink2);
    return Tooltip(
      message: widget.collapsed ? tx('Menüyü göster (Ctrl+B)', 'Show menu (Ctrl+B)') : tx('Menüyü gizle (Ctrl+B)', 'Hide menu (Ctrl+B)'),
      waitDuration: const Duration(milliseconds: 500),
      child: Semantics(
        button: true,
        label: widget.collapsed ? tx('Menüyü göster', 'Show menu') : tx('Menüyü gizle', 'Hide menu'),
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 34,
              height: 30,
              decoration: BoxDecoration(
                color: _hover ? (widget.dark ? const Color(0x1FFFFFFF) : C.tray) : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
              ),
              child: CustomPaint(painter: _PanelPainter(open: !widget.collapsed, color: fg)),
            ),
          ),
        ),
      ),
    );
  }
}

class _PanelPainter extends CustomPainter {
  _PanelPainter({required this.open, required this.color});
  final bool open;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromCenter(center: size.center(Offset.zero), width: 16, height: 13);
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.3
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2.5)), p);
    final side = Rect.fromLTWH(r.left, r.top, 5.5, r.height);
    if (open) {
      canvas.drawRRect(
        RRect.fromRectAndCorners(side, topLeft: const Radius.circular(2.5), bottomLeft: const Radius.circular(2.5)),
        Paint()..color = color,
      );
    } else {
      canvas.drawLine(Offset(side.right, r.top), Offset(side.right, r.bottom), p);
    }
  }

  @override
  bool shouldRepaint(_PanelPainter o) => o.open != open || o.color != color;
}

/// Başlık çubuğundaki küçük simge düğmesi (ayarlar).
class _IconBtn extends StatefulWidget {
  const _IconBtn({super.key, required this.tooltip, required this.icon, required this.dark, required this.onTap});
  final String tooltip;
  final IconData icon;
  final bool dark;
  final VoidCallback onTap;
  @override
  State<_IconBtn> createState() => _IconBtnState();
}

class _IconBtnState extends State<_IconBtn> {
  bool _hover = false;
  @override
  Widget build(BuildContext context) {
    final fg = widget.dark ? (_hover ? C.nightText : C.nightMuted) : (_hover ? C.ink : C.ink2);
    return Tooltip(
      message: widget.tooltip,
      waitDuration: const Duration(milliseconds: 500),
      child: Semantics(
        button: true,
        label: widget.tooltip,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hover = true),
          onExit: (_) => setState(() => _hover = false),
          child: GestureDetector(
            onTap: widget.onTap,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              width: 36,
              height: 30,
              decoration: BoxDecoration(
                color: _hover ? (widget.dark ? const Color(0x1FFFFFFF) : C.tray) : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Icon(widget.icon, size: 18, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}
