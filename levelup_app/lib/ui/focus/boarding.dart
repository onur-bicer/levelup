import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/scheduler.dart';
import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import '../../services/win.dart';
import '../../theme.dart';
import '../map/geo.dart';
import '../widgets.dart';
import 'ticket.dart';
import '../../i18n.dart';

// Kartın yerel ölçüleri (mantıksal piksel). Oran 2 : 3.4.
const double _cw = 340, _ch = 578;
const int _cols = 15; // yatay nokta sayısı
const int _rowsAll = 25; // dikey nokta sayısı (24 aralık)
const int _seam = 18; // koçanın başladığı satır (~%75)
const double _texScale = 2;
const double _camera = 1400; // perspektif uzaklığı

/// Kalkış öncesi: kâğıt biniş kartı. Koçanı yırtınca biniş tamamlanır.
class BoardingStage extends StatefulWidget {
  const BoardingStage({
    super.key,
    required this.geo,
    required this.from,
    required this.to,
    required this.minutes,
    this.examName,
    required this.onBack,
    required this.onBoarded,
  });
  final Geo geo;
  final String from, to;
  final int minutes;
  final String? examName;
  final VoidCallback onBack, onBoarded;

  @override
  State<BoardingStage> createState() => _BoardingStageState();
}

class _BoardingStageState extends State<BoardingStage> with SingleTickerProviderStateMixin {
  final _sim = _Sim();
  final _frame = ValueNotifier(0);
  late final Ticker _ticker = createTicker(_onTick);
  final DateTime _departure = DateTime.now();

  ui.Image? _front, _back, _frontStamped;
  bool _stamped = false;
  bool _done = false;

  // Görünüm
  double _tiltX = 0, _tiltY = 0, _tiltTX = 0, _tiltTY = 0;
  double _flip = 0, _flipFrom = 0, _flipTo = 0;
  Duration? _flipStart;
  Duration _now = Duration.zero;

  // Sürükleme
  int? _grab;
  Offset? _pointer;
  double _grabDepth = 0;
  Duration? _autoStart;
  Duration? _fallStart;

  // Ekran yerleşimi (paint sırasında güncellenir)
  Offset _center = Offset.zero;
  double _scale = 1;

  bool get _reduce => MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _buildTextures();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    _front?.dispose();
    _back?.dispose();
    _frontStamped?.dispose();
    super.dispose();
  }

  Future<void> _buildTextures() async {
    final data = _TicketData(widget.from, widget.to, widget.minutes, _departure, widget.examName,
        distanceKm(widget.geo.at(widget.from), widget.geo.at(widget.to)).round());
    final f = await _paintFront(data, stamped: false);
    final b = await _paintBack(data);
    final s = await _paintFront(data, stamped: true);
    if (!mounted) return;
    setState(() {
      _front = f;
      _back = b;
      _frontStamped = s;
    });
  }

  // ── Döngü ──────────────────────────────────────
  void _onTick(Duration now) {
    _now = now;
    final reduce = _reduce;

    // Eğim: imleç yönüne yumuşakça (hareket azaltılmışsa yok).
    final k = reduce ? 1.0 : 0.12;
    _tiltX += ((reduce ? 0 : _tiltTX) - _tiltX) * k;
    _tiltY += ((reduce ? 0 : _tiltTY) - _tiltY) * k;

    if (_flipStart != null) {
      final f = ((now - _flipStart!).inMilliseconds / (reduce ? 1 : 520)).clamp(0.0, 1.0);
      _flip = _flipFrom + (_flipTo - _flipFrom) * Curves.easeOutCubic.transform(f);
      if (f >= 1) _flipStart = null;
    }

    // Otomatik yırtma (düğme / klavye): koçanın sağ alt köşesi aşağı çekilir.
    if (_autoStart != null && !_sim.torn) {
      final f = ((now - _autoStart!).inMilliseconds / 1800).clamp(0.0, 1.0);
      final i = _sim.idx(1, _rowsAll - 1, _cols - 1);
      _grab = i;
      _sim.dragTo(i, _sim.rx[i] + 30 * f, _sim.ry[i] + 190 * f, _sim.rz[i] + 70 * f);
    } else if (_grab != null && _pointer != null) {
      final p = _unproject(_pointer!, _grabDepth);
      _sim.dragTo(_grab!, p.$1, p.$2, p.$3);
    }

    final broke = _sim.step(dragged: _grab);
    if (broke && _sim.brokenCount == 1) Win.playAsset('assets/sounds/paper_tear.wav');

    if (_sim.torn && _fallStart == null) {
      _grab = null;
      _pointer = null;
      _fallStart = now;
      _sim.release();
    }
    if (_fallStart != null && !_stamped && (now - _fallStart!).inMilliseconds > (reduce ? 150 : 1200)) {
      setState(() => _stamped = true);
    }
    if (_stamped && !_done && (now - _fallStart!).inMilliseconds > (reduce ? 700 : 2300)) {
      _done = true;
      widget.onBoarded();
      return;
    }
    _frame.value++;
  }

  // ── Dönüşümler ─────────────────────────────────
  double get _ay => _tiltY + _flip;
  double get _ax => _tiltX;

  (double, double, double) _rot(double x, double y, double z) {
    final cy = math.cos(_ay), sy = math.sin(_ay), cx = math.cos(_ax), sx = math.sin(_ax);
    final x1 = x * cy + z * sy, z1 = -x * sy + z * cy;
    final y2 = y * cx - z1 * sx, z2 = y * sx + z1 * cx;
    return (x1, y2, z2);
  }

  /// Ekran noktası -> kartın yerel 3D noktası, verilen döndürülmüş derinlikte.
  (double, double, double) _unproject(Offset s, double z2) {
    final f = _camera / (_camera - z2);
    final x1 = (s.dx - _center.dx) / (_scale * f), y2 = (s.dy - _center.dy) / (_scale * f);
    final cy = math.cos(_ay), sy = math.sin(_ay), cx = math.cos(_ax), sx = math.sin(_ax);
    final y = y2 * cx + z2 * sx, z1 = -y2 * sx + z2 * cx;
    final x = x1 * cy - z1 * sy, z = x1 * sy + z1 * cy;
    return (x, y, z);
  }

  Offset _project(int i) {
    final (x, y, z) = _rot(_sim.px[i], _sim.py[i], _sim.pz[i]);
    final f = _camera / (_camera - z);
    return _center + Offset(x * f * _scale, y * f * _scale);
  }

  // ── Girdi ──────────────────────────────────────
  void _down(PointerDownEvent e) {
    if (_sim.torn || _autoStart != null || _flipStart != null) return;
    var best = -1;
    var bestD = 34.0 * 34.0;
    for (var i = 0; i < _sim.n; i++) {
      if (_sim.part[i] == 1 && _sim.falling) continue;
      final d = (_project(i) - e.localPosition).distanceSquared;
      if (d < bestD) {
        bestD = d;
        best = i;
      }
    }
    if (best < 0) return;
    _grab = best;
    _pointer = e.localPosition;
    _grabDepth = _rot(_sim.px[best], _sim.py[best], _sim.pz[best]).$3 + 24;
  }

  void _move(PointerEvent e) {
    final size = context.size;
    if (size != null) {
      final d = e.localPosition - _center;
      _tiltTY = (d.dx / size.width).clamp(-0.5, 0.5) * 0.45;
      _tiltTX = -(d.dy / size.height).clamp(-0.5, 0.5) * 0.35;
    }
    if (_grab != null && _autoStart == null) _pointer = e.localPosition;
  }

  void _up(PointerEvent e) {
    if (_autoStart != null) return;
    _grab = null;
    _pointer = null;
  }

  void _toggleFlip() {
    if (_sim.torn || _grab != null) return;
    _flipFrom = _flip;
    _flipTo = (_flip / math.pi).round() * math.pi + math.pi;
    _flipStart = _now;
  }

  void _autoTear() {
    if (_sim.torn || _autoStart != null) return;
    if (_reduce) {
      Win.playAsset('assets/sounds/paper_tear.wav');
      _sim.tearAll();
      return;
    }
    if ((_flip / math.pi).round().isOdd) _toggleFlip();
    _autoStart = _now;
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(44, 28, 44, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            TextButton.icon(
              onPressed: _sim.torn ? null : widget.onBack,
              icon: const Icon(Icons.chevron_left_rounded, color: C.nightMuted),
              label: Text(tx('Plana dön', 'Back to plan'), style: t(15, w: 600, color: C.nightMuted)),
              style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
            ),
            const Spacer(),
            Text(tx('${flightNo(widget.from, widget.to)} · Kapı ${gate(widget.from, widget.to)}', '${flightNo(widget.from, widget.to)} · Gate ${gate(widget.from, widget.to)}'), style: t(14, color: C.nightMuted)),
          ]),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              _center = Offset(c.maxWidth / 2, c.maxHeight / 2);
              _scale = math.min(1.2, math.min((c.maxHeight - 24) / _ch, c.maxWidth * 0.8 / _cw));
              final front = _stamped ? _frontStamped : _front;
              return Semantics(
                label: tx('Biniş kartı. Koçanı yırtmak için aşağıdaki Biniş düğmesini kullan.', 'Boarding pass. Use the Board button below to tear off the stub.'),
                child: MouseRegion(
                  cursor: _grab != null ? SystemMouseCursors.grabbing : SystemMouseCursors.grab,
                  onHover: _move,
                  onExit: (_) {
                    _tiltTX = 0;
                    _tiltTY = 0;
                  },
                  child: GestureDetector(
                    onDoubleTap: _toggleFlip,
                    child: Listener(
                      onPointerDown: _down,
                      onPointerMove: _move,
                      onPointerUp: _up,
                      onPointerCancel: _up,
                      child: front == null || _back == null
                          ? const SizedBox.expand()
                          : CustomPaint(
                              painter: _TicketPainter(state: this, front: front, back: _back!, repaint: _frame),
                              child: const SizedBox.expand(),
                            ),
                    ),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: Text(
                _sim.torn ? tx('Biniş tamam. İyi uçuşlar.', 'Boarded. Have a good flight.') : tx('Koçanı tutup aşağı çekerek yırt. Çift tıklarsan kart döner.', 'Grab the stub and pull it down to tear it. Double-click to flip the pass.'),
                style: t(15, color: C.nightMuted),
              ),
            ),
            Btn(tx('Biniş', 'Board'), kind: BtnKind.light, height: 52, icon: Icons.flight_takeoff_rounded, onTap: _sim.torn ? null : _autoTear),
          ]),
        ],
      ),
    );
  }
}

// ── Kâğıt fiziği ─────────────────────────────────
// Verlet ızgarası: gövde (0) ve koçan (1) ayrı ağlar; aralarındaki dikiş liflerle bağlı.
// Lifler gerilince tek tek kopar; hepsi kopunca koçan düşer.

class _Con {
  _Con(this.a, this.b, this.rest, this.k, [this.fiber = -1]);
  final int a, b;
  final double rest, k;
  final int fiber; // dikiş sütunu; -1 = normal bağ
}

class _Sim {
  _Sim() {
    final dx = _cw / (_cols - 1), dy = _ch / (_rowsAll - 1);
    void add(int part, int r, int c) {
      final x = -_cw / 2 + c * dx, y = -_ch / 2 + r * dy;
      px.add(x);
      py.add(y);
      pz.add(0);
      ox.add(x);
      oy.add(y);
      oz.add(0);
      rx.add(x);
      ry.add(y);
      rz.add(0);
      this.part.add(part);
      u.add((x + _cw / 2) * _texScale);
      v.add((y + _ch / 2) * _texScale);
    }

    for (var r = 0; r <= _seam; r++) {
      for (var c = 0; c < _cols; c++) {
        add(0, r, c);
      }
    }
    for (var r = _seam; r < _rowsAll; r++) {
      for (var c = 0; c < _cols; c++) {
        add(1, r, c);
      }
    }
    n = px.length;

    void link(int part, int r0, int r1, double k1, double k2, double kb, double kb4) {
      for (var r = r0; r <= r1; r++) {
        for (var c = 0; c < _cols; c++) {
          final i = idx(part, r, c);
          void to(int rr, int cc, double k) {
            if (rr < r0 || rr > r1 || cc < 0 || cc >= _cols) return;
            final j = idx(part, rr, cc);
            cons.add(_Con(i, j, _dist(i, j), k));
          }

          to(r, c + 1, k1);
          to(r + 1, c, k1);
          to(r + 1, c + 1, k2);
          to(r + 1, c - 1, k2);
          to(r, c + 2, kb);
          to(r + 2, c, kb);
          to(r, c + 4, kb4);
          to(r + 4, c, kb4);
        }
      }
    }

    // 350 gr kartona yakın: yapı 0.94, kesme 0.82, bükülme 0.76 / 0.56
    link(0, 0, _seam, 0.94, 0.82, 0.76, 0.56);
    link(1, _seam, _rowsAll - 1, 0.94, 0.82, 0.76, 0.56);
    for (var c = 0; c < _cols; c++) {
      cons.insert(0, _Con(idx(0, _seam, c), idx(1, _seam, c), 0, 1, c));
      cons.insert(0, _Con(idx(0, _seam - 1, c), idx(1, _seam + 1, c), _dist(idx(0, _seam - 1, c), idx(1, _seam + 1, c)), 0.6, c));
    }
  }

  final px = <double>[], py = <double>[], pz = <double>[];
  final ox = <double>[], oy = <double>[], oz = <double>[];
  final rx = <double>[], ry = <double>[], rz = <double>[];
  final u = <double>[], v = <double>[];
  final part = <int>[];
  final cons = <_Con>[];
  final broken = <int>{};
  late final int n;
  bool falling = false;
  int _cooldown = 0;
  final _rand = math.Random(3);

  int get brokenCount => broken.length;
  bool get torn => broken.length >= _cols;

  int idx(int p, int r, int c) => p == 0 ? r * _cols + c : (_seam + 1) * _cols + (r - _seam) * _cols + c;

  double _dist(int i, int j) {
    final dx = px[j] - px[i], dy = py[j] - py[i], dz = pz[j] - pz[i];
    return math.sqrt(dx * dx + dy * dy + dz * dz);
  }

  void dragTo(int i, double x, double y, double z) {
    px[i] = x;
    py[i] = y;
    pz[i] = z;
    ox[i] = x;
    oy[i] = y;
    oz[i] = z;
  }

  void release() => falling = true;

  void tearAll() {
    for (var c = 0; c < _cols; c++) {
      broken.add(c);
    }
    falling = true;
  }

  /// Bir adım; bir lif koptuysa true.
  bool step({int? dragged}) {
    final dragPart = dragged == null ? -1 : part[dragged];
    // Verlet bütünleştirme + şekle dönme yayları
    for (var i = 0; i < n; i++) {
      if (i == dragged) continue;
      final fall = falling && part[i] == 1;
      final damp = fall ? 0.985 : 0.9;
      final vx = (px[i] - ox[i]) * damp, vy = (py[i] - oy[i]) * damp, vz = (pz[i] - oz[i]) * damp;
      ox[i] = px[i];
      oy[i] = py[i];
      oz[i] = pz[i];
      px[i] += vx;
      py[i] += vy;
      pz[i] += vz;
      if (fall) {
        // Yerçekimi + hava direncinde sallanma
        py[i] += 0.22;
        px[i] += math.sin(py[i] * 0.035) * 0.35;
        pz[i] += math.cos(py[i] * 0.03 + px[i] * 0.01) * 0.6;
      } else {
        final k = part[i] == dragPart ? 0.015 : 0.07;
        px[i] += (rx[i] - px[i]) * k;
        py[i] += (ry[i] - py[i]) * k;
        pz[i] += (rz[i] - pz[i]) * k;
      }
    }

    for (var it = 0; it < 8; it++) {
      for (final c in cons) {
        if (c.fiber >= 0 && broken.contains(c.fiber)) continue;
        _solve(c, dragged);
      }
    }

    // Koparma: en çok gerilen dikiş lifi, eşiği aştıysa (kare başına en fazla bir lif).
    if (_cooldown > 0) _cooldown--;
    if (torn || _cooldown > 0) return false;
    var worst = -1;
    var worstD = 5.5;
    for (var c = 0; c < _cols; c++) {
      if (broken.contains(c)) continue;
      final d = _dist(idx(0, _seam, c), idx(1, _seam, c));
      if (d > worstD) {
        worstD = d;
        worst = c;
      }
    }
    if (worst < 0) return false;
    broken.add(worst);
    _cooldown = 4; // lifler gözle görülür sırayla kopsun
    // Kopan kenar hafifçe kıvrılır: iki yana zıt z itkisi.
    final a = idx(0, _seam, worst), b = idx(1, _seam, worst);
    oz[a] -= 1.6 + _rand.nextDouble();
    oz[b] += 2.2 + _rand.nextDouble();
    return true;
  }

  void _solve(_Con c, int? dragged) {
    final dx = px[c.b] - px[c.a], dy = py[c.b] - py[c.a], dz = pz[c.b] - pz[c.a];
    final len = math.sqrt(dx * dx + dy * dy + dz * dz);
    if (len < 1e-6) return;
    final diff = (len - c.rest) / len * c.k;
    final aFixed = c.a == dragged, bFixed = c.b == dragged;
    if (aFixed && bFixed) return;
    final wa = aFixed ? 0.0 : (bFixed ? 1.0 : 0.5), wb = bFixed ? 0.0 : (aFixed ? 1.0 : 0.5);
    px[c.a] += dx * diff * wa;
    py[c.a] += dy * diff * wa;
    pz[c.a] += dz * diff * wa;
    px[c.b] -= dx * diff * wb;
    py[c.b] -= dy * diff * wb;
    pz[c.b] -= dz * diff * wb;
  }
}

// ── Çizim ───────────────────────────────────────

class _TicketPainter extends CustomPainter {
  _TicketPainter({required this.state, required this.front, required this.back, required Listenable repaint}) : super(repaint: repaint);
  final _BoardingStageState state;
  final ui.Image front, back;

  static const _light = (-0.35, -0.55, 0.76); // sol üstten ışık

  @override
  void paint(Canvas canvas, Size size) {
    final s = state._sim;
    final showBack = math.cos(state._ay) < 0;
    final img = showBack ? back : front;
    for (final part in const [0, 1]) {
      final r0 = part == 0 ? 0 : _seam, r1 = part == 0 ? _seam : _rowsAll - 1;
      final rows = r1 - r0 + 1;
      final pos = Float32List(rows * _cols * 2);
      final tex = Float32List(rows * _cols * 2);
      final col = Int32List(rows * _cols);
      for (var r = r0; r <= r1; r++) {
        for (var c = 0; c < _cols; c++) {
          final i = s.idx(part, r, c);
          final k = (r - r0) * _cols + c;
          final p = state._project(i);
          pos[k * 2] = p.dx;
          pos[k * 2 + 1] = p.dy;
          tex[k * 2] = showBack ? _cw * _texScale - s.u[i] : s.u[i];
          tex[k * 2 + 1] = s.v[i];
          // Normal: komşu farklarının çapraz çarpımı, döndürülmüş uzayda.
          int at(int rr, int cc) => s.idx(part, rr.clamp(r0, r1), cc.clamp(0, _cols - 1));
          final a = at(r, c - 1), b = at(r, c + 1), d = at(r - 1, c), e = at(r + 1, c);
          final (ax, ay, az) = state._rot(s.px[b] - s.px[a], s.py[b] - s.py[a], s.pz[b] - s.pz[a]);
          final (bx, by, bz) = state._rot(s.px[e] - s.px[d], s.py[e] - s.py[d], s.pz[e] - s.pz[d]);
          var nx = ay * bz - az * by, ny = az * bx - ax * bz, nz = ax * by - ay * bx;
          final l = math.sqrt(nx * nx + ny * ny + nz * nz);
          if (l > 0) {
            nx /= l;
            ny /= l;
            nz /= l;
          }
          if (nz < 0) {
            nx = -nx;
            ny = -ny;
            nz = -nz;
          }
          final diffuse = math.max(0.0, nx * _light.$1 + ny * _light.$2 + nz * _light.$3);
          final shade = (0.62 + 0.38 * diffuse).clamp(0.0, 1.0);
          final g = (shade * 255).round();
          col[k] = 0xFF000000 | (g << 16) | (g << 8) | g;
        }
      }
      final idx = <int>[];
      for (var r = 0; r < rows - 1; r++) {
        for (var c = 0; c < _cols - 1; c++) {
          final a = r * _cols + c, b = a + 1, d = a + _cols, e = d + 1;
          idx.addAll([a, b, d, b, e, d]);
        }
      }
      final verts = ui.Vertices.raw(VertexMode.triangles, pos, textureCoordinates: tex, colors: col, indices: Uint16List.fromList(idx));
      final paint = Paint()
        ..shader = ImageShader(img, TileMode.clamp, TileMode.clamp, Matrix4.identity().storage)
        ..filterQuality = FilterQuality.medium;
      canvas.drawVertices(verts, BlendMode.modulate, paint);
      verts.dispose();
    }
  }

  @override
  bool shouldRepaint(_TicketPainter o) => o.front != front || o.back != back;
}

// ── Kartın baskısı (kodla çizilir, resim dosyası yok) ──

class _TicketData {
  _TicketData(this.from, this.to, this.minutes, this.departure, this.exam, this.km);
  final String from, to;
  final int minutes, km;
  final DateTime departure;
  final String? exam;
}

const double _seamY = _ch * _seam / (_rowsAll - 1);

void _text(Canvas c, String s, Offset at, TextStyle style, {double? maxWidth, TextAlign align = TextAlign.left, int? maxLines}) {
  final tp = TextPainter(text: TextSpan(text: s, style: style), textDirection: TextDirection.ltr, textAlign: align, maxLines: maxLines, ellipsis: maxLines == null ? null : '…')
    ..layout(maxWidth: maxWidth ?? double.infinity);
  final dx = switch (align) {
    TextAlign.right => at.dx - tp.width,
    TextAlign.center => at.dx - tp.width / 2,
    _ => at.dx,
  };
  tp.paint(c, Offset(dx, at.dy));
}

void _dashes(Canvas c, double x0, double x1, double y, Color color) {
  final p = Paint()
    ..color = color
    ..strokeWidth = 1.5;
  for (var x = x0; x < x1; x += 8) {
    c.drawLine(Offset(x, y), Offset(math.min(x + 4, x1), y), p);
  }
}

void _plane(Canvas c, Offset at, double size, Color color) {
  final icon = Icons.flight_rounded;
  final tp = TextPainter(
    text: TextSpan(text: String.fromCharCode(icon.codePoint), style: TextStyle(fontFamily: icon.fontFamily, package: icon.fontPackage, fontSize: size, color: color)),
    textDirection: TextDirection.ltr,
  )..layout();
  c.save();
  c.translate(at.dx, at.dy);
  c.rotate(math.pi / 2);
  tp.paint(c, Offset(-tp.width / 2, -tp.height / 2));
  c.restore();
}

/// Kâğıt zemin + köşeler + dikişteki yan çentikler.
void _paper(Canvas c) {
  final card = RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, _cw, _ch), const Radius.circular(14));
  c.clipRRect(card);
  c.drawRect(const Rect.fromLTWH(0, 0, _cw, _ch), Paint()..color = const Color(0xFFF6F4EE));
  // Çok ince kâğıt lifi dokusu
  final r = math.Random(11);
  final fiber = Paint()
    ..color = const Color(0x0F15171A)
    ..strokeWidth = 0.6;
  for (var i = 0; i < 260; i++) {
    final x = r.nextDouble() * _cw, y = r.nextDouble() * _ch, a = r.nextDouble() * math.pi;
    c.drawLine(Offset(x, y), Offset(x + math.cos(a) * 6, y + math.sin(a) * 6), fiber);
  }
}

void _notches(Canvas c) {
  final clear = Paint()..blendMode = BlendMode.clear;
  c.drawCircle(const Offset(0, _seamY), 10, clear);
  c.drawCircle(const Offset(_cw, _seamY), 10, clear);
  // Delikli çizgi
  final hole = Paint()..color = const Color(0xFFB9BDB4);
  for (var x = 18.0; x < _cw - 16; x += 9) {
    c.drawCircle(Offset(x, _seamY), 1.6, hole);
  }
}

Future<ui.Image> _paintFront(_TicketData d, {required bool stamped}) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec)..scale(_texScale);
  c.saveLayer(const Rect.fromLTWH(0, 0, _cw, _ch), Paint());
  _paper(c);

  // Başlık bandı
  c.drawRect(const Rect.fromLTWH(0, 0, _cw, 56), Paint()..color = C.ink);
  _text(c, tx('LevelUp Odak Hatları', 'LevelUp Focus Lines'), const Offset(20, 18), t(15, w: 700, color: C.nightText));
  _text(c, tx('Biniş kartı', 'Boarding pass'), const Offset(_cw - 20, 19), t(13, color: C.nightMuted), align: TextAlign.right);

  // Rota
  final fc = cityCode(d.from), tc = cityCode(d.to);
  _text(c, fc, const Offset(20, 78), t(46, w: 750, ls: -1.5, h: 1, color: C.ink));
  _text(c, tc, const Offset(_cw - 20, 78), t(46, w: 750, ls: -1.5, h: 1, color: C.ink), align: TextAlign.right);
  _text(c, placeName(d.from), const Offset(20, 130), t(13, color: C.muted), maxWidth: 130, maxLines: 1);
  _text(c, placeName(d.to), const Offset(_cw - 20, 130), t(13, color: C.muted), maxWidth: 130, maxLines: 1, align: TextAlign.right);
  _dashes(c, 128, 158, 101, C.muted);
  _dashes(c, 182, 212, 101, C.muted);
  _plane(c, const Offset(_cw / 2, 101), 20, C.ink);
  _text(c, '${d.minutes} ${tx('dk', 'min')} · ${NumberFormat.decimalPattern(loc).format(d.km)} km', const Offset(_cw / 2, 152), t(13, color: C.muted), align: TextAlign.center);

  c.drawLine(const Offset(20, 182), const Offset(_cw - 20, 182), Paint()..color = C.line);

  void field(double x, double y, String label, String value) {
    _text(c, label, Offset(x, y), t(11, color: C.muted));
    _text(c, value, Offset(x, y + 15), t(17, w: 700, color: C.ink, tabular: true), maxWidth: 96, maxLines: 1);
  }

  final arrival = d.departure.add(Duration(minutes: d.minutes));
  const x1 = 20.0, x2 = 124.0, x3 = 228.0;
  field(x1, 198, tx('Sefer', 'Flight'), flightNo(d.from, d.to));
  field(x2, 198, tx('Tarih', 'Date'), DateFormat('d MMM', loc).format(d.departure));
  field(x3, 198, tx('Kalkış', 'Departs'), DateFormat('HH:mm').format(d.departure));
  field(x1, 252, tx('Varış', 'Arrives'), DateFormat('HH:mm').format(arrival));
  field(x2, 252, tx('Kapı', 'Gate'), gate(d.from, d.to));
  field(x3, 252, tx('Koltuk', 'Seat'), seat(d.from, d.to, d.departure));
  field(x1, 306, tx('Sınıf', 'Class'), tx('Odak', 'Focus'));
  field(x2, 306, tx('Kazanç', 'Earns'), '+${d.minutes} XP');

  _text(
    c,
    d.exam != null ? tx('${d.exam} hazırlığına ${d.minutes} dk yazılacak.', '${d.minutes} min will count towards ${d.exam}.') : tx('Telefonu uzağa koy, bildirimleri sustur.', 'Put your phone away and mute notifications.'),
    const Offset(20, 374),
    t(13, color: C.ink2, h: 1.35),
    maxWidth: _cw - 40,
    maxLines: 2,
  );

  // Koçan
  _text(c, tx('Koçan', 'Stub'), const Offset(20, _seamY + 18), t(11, color: C.muted));
  _text(c, '$fc → $tc', const Offset(20, _seamY + 34), t(22, w: 750, ls: -0.6, color: C.ink));
  _text(c, tx('Koltuk ${seat(d.from, d.to, d.departure)}', 'Seat ${seat(d.from, d.to, d.departure)}'), const Offset(_cw - 20, _seamY + 22), t(13, w: 650, color: C.ink), align: TextAlign.right);
  _text(c, flightNo(d.from, d.to), const Offset(_cw - 20, _seamY + 42), t(13, color: C.muted), align: TextAlign.right);
  final r = math.Random(d.departure.millisecondsSinceEpoch ~/ 60000);
  final bar = Paint()..color = C.ink;
  var x = 20.0;
  while (x < _cw - 20) {
    final w = 1.0 + r.nextInt(3);
    if (r.nextBool()) c.drawRect(Rect.fromLTWH(x, _ch - 66, w, 40), bar);
    x += w + 1;
  }

  if (stamped) {
    c.save();
    c.translate(_cw / 2, 300);
    c.rotate(-0.16);
    const box = Rect.fromLTWH(-110, -30, 220, 60);
    c.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(8)), Paint()..color = const Color(0xE6F6F4EE));
    c.drawRRect(
      RRect.fromRectAndRadius(box, const Radius.circular(8)),
      Paint()
        ..color = C.lift
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3,
    );
    _text(c, tx('Biniş tamam', 'Boarded'), const Offset(0, -17), t(28, w: 750, ls: -0.8, color: C.lift), align: TextAlign.center);
    c.restore();
  }

  _notches(c);
  c.restore();
  final pic = rec.endRecording();
  final img = await pic.toImage((_cw * _texScale).round(), (_ch * _texScale).round());
  pic.dispose();
  return img;
}

Future<ui.Image> _paintBack(_TicketData d) async {
  final rec = ui.PictureRecorder();
  final c = Canvas(rec)..scale(_texScale);
  c.saveLayer(const Rect.fromLTWH(0, 0, _cw, _ch), Paint());
  _paper(c);
  c.drawRect(const Rect.fromLTWH(0, 0, _cw, 56), Paint()..color = C.ink);
  _text(c, tx('LevelUp Odak Hatları', 'LevelUp Focus Lines'), const Offset(20, 18), t(15, w: 700, color: C.nightText));

  _text(c, tx('Bu kart bir odak sözleşmesidir.', 'This pass is a focus agreement.'), const Offset(20, 92), t(20, w: 750, ls: -0.4, h: 1.25, color: C.ink), maxWidth: _cw - 40);
  _text(
    c,
    tx('Uçuş boyunca telefon uzakta, bildirimler kapalı. Duraklatabilirsin; yarıda bırakılan uçuş deftere yazılır ama XP kazandırmaz.', "For the whole flight your phone stays away and notifications stay off. You can pause. If you abandon the flight it goes in the log, but it doesn't earn XP."),
    const Offset(20, 158),
    t(14, color: C.ink2, h: 1.45),
    maxWidth: _cw - 40,
  );
  _text(c, tx('${d.from} → ${d.to}', '${placeName(d.from)} → ${placeName(d.to)}'), const Offset(20, 290), t(15, w: 650, color: C.ink), maxWidth: _cw - 40, maxLines: 1);
  _text(c, '${flightNo(d.from, d.to)} · ${DateFormat('d MMMM y', loc).format(d.departure)}', const Offset(20, 312), t(13, color: C.muted));

  _text(c, tx('Biniş için bu kısmı kopar.', 'Tear here to board.'), const Offset(_cw / 2, _seamY + 44), t(14, w: 600, color: C.muted), align: TextAlign.center);
  _notches(c);
  c.restore();
  final pic = rec.endRecording();
  final img = await pic.toImage((_cw * _texScale).round(), (_ch * _texScale).round());
  pic.dispose();
  return img;
}
