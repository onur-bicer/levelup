import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme.dart';
import 'geo.dart';
import '../../i18n.dart';

/// Gece temalı offline harita. Kamera rota değişince yumuşakça kayar.
class FlightMap extends StatelessWidget {
  const FlightMap({super.key, required this.geo, required this.from, this.to, this.progress = 0, this.candidates = const [], this.flying = false});
  final Geo geo;
  final String from;
  final String? to;
  final double progress;
  final List<String> candidates; // planlarken gösterilen olası varış noktaları
  final bool flying;

  @override
  Widget build(BuildContext context) {
    final a = geo.cities[from] ?? geo.at('İstanbul');
    final b = to == null ? null : greatCircle(a, geo.at(to!)).last;
    final framePts = [a, ?b, if (b == null) for (final c in candidates) if (geo.cities[c] case final p?) near(p, a.dx)];
    final view = viewFor(framePts);
    return TweenAnimationBuilder<Rect?>(
      tween: RectTween(end: view),
      duration: const Duration(milliseconds: 650),
      curve: Curves.easeInOutCubic,
      builder: (_, v, _) => CustomPaint(
        painter: _MapPainter(geo: geo, view: v ?? view, from: from, to: to, progress: progress, candidates: candidates, flying: flying),
        child: const SizedBox.expand(),
      ),
    );
  }
}

class _MapPainter extends CustomPainter {
  _MapPainter({required this.geo, required this.view, required this.from, required this.to, required this.progress, required this.candidates, required this.flying});
  final Geo geo;
  final Rect view;
  final String from;
  final String? to;
  final double progress;
  final List<String> candidates;
  final bool flying;

  @override
  void paint(Canvas canvas, Size size) {
    final pr = Projection(view, size);
    canvas.clipRect(Offset.zero & size);

    // Enlem/boylam ızgarası: yön duygusu için çok silik.
    final grid = Paint()
      ..color = C.nightLine.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    final l = (view.left / 10).floor() * 10, r = view.right, tp = math.min(85.0, view.top), bt = math.max(-85.0, view.bottom);
    for (var lon = l.toDouble(); lon <= r; lon += 10) {
      canvas.drawLine(pr(Offset(lon, tp)), pr(Offset(lon, bt)), grid);
    }
    for (var lat = -80.0; lat <= 80; lat += 10) {
      if (lat > tp || lat < bt) continue;
      canvas.drawLine(pr(Offset(view.left, lat)), pr(Offset(view.right, lat)), grid);
    }

    // Kara: tarih çizgisinin öbür yanı için kopyalarıyla birlikte.
    final fill = Paint()..color = C.nightLand;
    final coast = Paint()
      ..color = C.nightCoast
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    for (final shift in const [-360.0, 0.0, 360.0]) {
      if (view.right < -180 + shift || view.left > 180 + shift) continue;
      final land = geo.land.shift(Offset(shift, 0)).transform(pr.matrix);
      canvas.drawPath(land, fill);
      canvas.drawPath(land, coast);
    }

    final a = geo.at(from);

    // Silik şehir noktaları (öne çıkanlar)
    final dot = Paint()..color = C.nightCoast;
    for (final e in geo.featured.entries) {
      if (e.key == from || e.key == to || candidates.contains(e.key)) continue;
      canvas.drawCircle(pr(near(e.value, a.dx)), 2.2, dot);
    }

    final b = to == null ? null : geo.cities[to!];

    // Aday varış noktaları
    if (b == null || !flying) {
      for (final c in candidates) {
        final raw = geo.cities[c];
        if (raw == null || c == to) continue;
        final p = near(raw, a.dx);
        canvas.drawCircle(pr(p), 4, Paint()..color = C.nightMuted.withValues(alpha: 0.7));
        _label(canvas, c, pr(p) + const Offset(0, 9), C.nightMuted, 12);
      }
    }

    if (b != null) {
      final pts = greatCircle(a, geo.at(to!)).map(pr.call).toList();
      // Tüm rota: noktalı
      final dash = Paint()
        ..color = flying ? const Color(0xFF55688C) : C.route.withValues(alpha: 0.75)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      _dotted(canvas, pts, dash);
      // Uçulan kısım
      if (progress > 0) {
        final flown = Path()..moveTo(pts.first.dx, pts.first.dy);
        final upto = progress * (pts.length - 1);
        for (var i = 1; i <= upto.floor(); i++) {
          flown.lineTo(pts[i].dx, pts[i].dy);
        }
        final tip = _at(pts, progress);
        flown.lineTo(tip.dx, tip.dy);
        canvas.drawPath(
            flown,
            Paint()
              ..color = C.route
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..strokeCap = StrokeCap.round);
      }
      _endpoint(canvas, pts.last, progress >= 1 ? C.route : const Color(0xFF55688C));
      _label(canvas, to!, pts.last + const Offset(0, 12), C.nightText, 14, w: 600);
      // Kalkış noktası uçağın altında kalsın.
      _endpoint(canvas, pts.first, C.route);
      _label(canvas, from, pts.first + const Offset(0, 12), C.nightText, 14, w: 600);

      if (flying || progress > 0) {
        final p = _at(pts, progress);
        final q = _at(pts, math.min(1, progress + 0.01));
        final pBack = _at(pts, math.max(0, progress - 0.01));
        final heading = math.atan2(q.dy - pBack.dy, q.dx - pBack.dx);
        _plane(canvas, p, heading);
      }
    } else {
      _endpoint(canvas, pr(a), C.route);
      _label(canvas, from, pr(a) + const Offset(0, 12), C.nightText, 14, w: 600);
    }
  }

  Offset _at(List<Offset> pts, double f) {
    final x = f.clamp(0.0, 1.0) * (pts.length - 1);
    final i = x.floor().clamp(0, pts.length - 2);
    return Offset.lerp(pts[i], pts[i + 1], x - i)!;
  }

  void _dotted(Canvas c, List<Offset> pts, Paint p) {
    var carry = 0.0;
    const gap = 10.0;
    for (var i = 1; i < pts.length; i++) {
      final seg = pts[i] - pts[i - 1];
      final len = seg.distance;
      var d = carry;
      while (d < len) {
        c.drawCircle(pts[i - 1] + seg * (d / len), 1.1, p);
        d += gap;
      }
      carry = d - len;
    }
  }

  void _endpoint(Canvas c, Offset p, Color ring) {
    c.drawCircle(p, 7, Paint()..color = C.night);
    c.drawCircle(
        p,
        7,
        Paint()
          ..color = ring
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
  }

  void _plane(Canvas c, Offset p, double heading) {
    c.save();
    c.translate(p.dx, p.dy);
    c.rotate(heading);
    final body = Path()
      ..moveTo(-16, 0)
      ..lineTo(14, -2)
      ..lineTo(18, 0)
      ..lineTo(14, 2)
      ..close()
      ..moveTo(-2, -1)
      ..lineTo(-8, -14)
      ..lineTo(-3, -14)
      ..lineTo(6, -1)
      ..close()
      ..moveTo(-2, 1)
      ..lineTo(-8, 14)
      ..lineTo(-3, 14)
      ..lineTo(6, 1)
      ..close()
      ..moveTo(-14, -1)
      ..lineTo(-18, -7)
      ..lineTo(-15, -7)
      ..lineTo(-10, -1)
      ..close()
      ..moveTo(-14, 1)
      ..lineTo(-18, 7)
      ..lineTo(-15, 7)
      ..lineTo(-10, 1)
      ..close();
    c.drawPath(body, Paint()..color = C.nightText);
    c.restore();
  }

  void _label(Canvas c, String s, Offset at, Color color, double size, {double w = 450}) {
    final tp = TextPainter(text: TextSpan(text: placeName(s), style: t(size, w: w, color: color)), textDirection: TextDirection.ltr)..layout();
    tp.paint(c, at - Offset(tp.width / 2, 0));
  }

  @override
  bool shouldRepaint(_MapPainter o) =>
      o.view != view || o.progress != progress || o.from != from || o.to != to || o.flying != flying || !listEquals(o.candidates, candidates);
}
