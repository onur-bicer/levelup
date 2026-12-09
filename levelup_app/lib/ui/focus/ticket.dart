import 'dart:math' as math;

import 'package:intl/intl.dart' hide TextDirection;
import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../theme.dart';
import '../map/geo.dart';
import '../../i18n.dart';

// ── Bilet bilgileri ──────────────────────────────
// Hepsi rota ve tarihten türetilir; ayrıca kayıt tutulmaz, böylece eski uçuşlar da bilet olur.

const _ascii = {'ç': 'c', 'ğ': 'g', 'ı': 'i', 'i': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u', 'â': 'a', 'Ç': 'c', 'Ğ': 'g', 'İ': 'i', 'I': 'i', 'Ö': 'o', 'Ş': 's', 'Ü': 'u'};

/// "İstanbul" → "IST", "Bükreş" → "BUK".
String cityCode(String name) {
  final s = placeName(name).split('').map((c) => _ascii[c] ?? c.toLowerCase()).where((c) => RegExp('[a-z]').hasMatch(c)).join();
  return (s.length >= 3 ? s.substring(0, 3) : s.padRight(3, 'x')).toUpperCase();
}

int _hash(String s) => s.codeUnits.fold(17, (a, c) => (a * 31 + c) & 0x7fffffff);

/// Aynı rota hep aynı sefer numarasını alır, gerçek havayollarındaki gibi.
String flightNo(String from, String to) => 'LU ${100 + _hash('$from>$to') % 900}';

String gate(String from, String to) {
  final h = _hash('$to<$from');
  return '${'ABCDE'[h % 5]}${1 + (h ~/ 5) % 24}';
}

String seat(String from, String to, DateTime day) {
  final h = _hash('$from$to${DateFormat('yMd').format(day)}');
  return '${4 + h % 26}${'ACDF'[(h ~/ 26) % 4]}';
}

// ── Biniş kartı ──────────────────────────────────

class BoardingPass extends StatelessWidget {
  const BoardingPass({
    super.key,
    required this.geo,
    required this.from,
    required this.to,
    required this.minutes,
    required this.departure,
    this.examName,
  });
  final Geo geo;
  final String from, to;
  final int minutes;
  final DateTime departure;
  final String? examName;

  @override
  Widget build(BuildContext context) {
    final km = distanceKm(geo.at(from), geo.at(to)).round();
    final arrival = departure.add(Duration(minutes: minutes));
    return Semantics(
      label: tx('Biniş kartı: $from - $to, $minutes dakika, koltuk ${seat(from, to, departure)}', 'Boarding pass: ${placeName(from)} - ${placeName(to)}, $minutes minutes, seat ${seat(from, to, departure)}'),
      child: Container(
        width: 600,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: C.nightText, borderRadius: BorderRadius.circular(14)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            color: C.ink,
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
            child: Row(children: [
              Text(tx('LevelUp Odak Hatları', 'LevelUp Focus Lines'), style: t(15, w: 700, color: C.nightText)),
              const Spacer(),
              Text(tx('Biniş kartı', 'Boarding pass'), style: t(14, color: C.nightMuted)),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 24, 28, 20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _Code(code: cityCode(from), city: from),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 14, left: 16, right: 16),
                    child: Column(children: [
                      Row(children: [
                        const Expanded(child: _Dashes()),
                        Transform.rotate(angle: math.pi / 2, child: const Icon(Icons.flight_rounded, size: 22, color: C.ink)),
                        const Expanded(child: _Dashes()),
                      ]),
                      const SizedBox(height: 4),
                      Text(tx('$minutes dk · $km km', '$minutes min · $km km'), style: t(13, color: C.muted)),
                    ]),
                  ),
                ),
                _Code(code: cityCode(to), city: to, end: true),
              ]),
              const SizedBox(height: 22),
              Row(children: [
                _Field(tx('Sefer', 'Flight'), flightNo(from, to)),
                _Field(tx('Tarih', 'Date'), DateFormat('d MMM', loc).format(departure)),
                _Field(tx('Kalkış', 'Departs'), DateFormat('HH:mm').format(departure)),
                _Field(tx('Varış', 'Arrives'), DateFormat('HH:mm').format(arrival)),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                _Field(tx('Kapı', 'Gate'), gate(from, to)),
                _Field(tx('Koltuk', 'Seat'), seat(from, to, departure)),
                _Field(tx('Sınıf', 'Class'), tx('Odak', 'Focus')),
                _Field(tx('Kazanç', 'Earns'), '+$minutes XP'),
              ]),
            ]),
          ),
          const _Perforation(),
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 16, 28, 20),
            child: Row(children: [
              Expanded(
                child: Text(
                  examName != null ? tx('$examName hazırlığına $minutes dk yazılacak.', '$minutes min will count towards $examName.') : tx('Telefonu uzağa koy, bildirimleri sustur.', 'Put your phone away and mute notifications.'),
                  style: t(14, color: C.ink2),
                ),
              ),
              const SizedBox(width: 16),
              SizedBox(width: 150, height: 36, child: CustomPaint(painter: _Barcode(_hash('$from$to$departure')))),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Code extends StatelessWidget {
  const _Code({required this.code, required this.city, this.end = false});
  final String code, city;
  final bool end;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: end ? CrossAxisAlignment.end : CrossAxisAlignment.start, children: [
        Text(code, style: t(48, w: 750, ls: -1.5, h: 1, color: C.ink)),
        const SizedBox(height: 4),
        Text(city, style: t(14, color: C.muted)),
      ]);
}

class _Field extends StatelessWidget {
  const _Field(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: t(12, color: C.muted)),
          Text(value, style: t(17, w: 700, color: C.ink, tabular: true)),
        ]),
      );
}

class _Dashes extends StatelessWidget {
  const _Dashes();
  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size(double.infinity, 2), painter: _DashPainter(C.muted));
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, 1), Offset(math.min(x + 4, size.width), 1), p);
    }
  }

  @override
  bool shouldRepaint(_DashPainter o) => o.color != color;
}

/// Kartın koparılacak yeri: iki yanda yarım daire çentik, ortada kesik çizgi.
class _Perforation extends StatelessWidget {
  const _Perforation();
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 24,
        child: Row(children: [
          Container(width: 12, height: 24, decoration: const BoxDecoration(color: C.night, borderRadius: BorderRadius.horizontal(right: Radius.circular(12)))),
          const Expanded(child: Padding(padding: EdgeInsets.symmetric(horizontal: 8), child: _Dashes())),
          Container(width: 12, height: 24, decoration: const BoxDecoration(color: C.night, borderRadius: BorderRadius.horizontal(left: Radius.circular(12)))),
        ]),
      );
}

class _Barcode extends CustomPainter {
  _Barcode(this.seed);
  final int seed;
  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(seed);
    final p = Paint()..color = C.ink;
    var x = 0.0;
    while (x < size.width) {
      final w = 1.0 + r.nextInt(3);
      if (r.nextBool()) canvas.drawRect(Rect.fromLTWH(x, 0, w, size.height), p);
      x += w + 1;
    }
  }

  @override
  bool shouldRepaint(_Barcode o) => o.seed != seed;
}

// ── Uçak penceresi ───────────────────────────────

/// Uçuş sırasında haritanın yerine geçebilen sakin görünüm: pencereden gökyüzü.
/// Gökyüzünün rengi gerçek saate göre, bulutlar çok yavaş kayar (hareket azaltılmışsa durur).
class WindowView extends StatefulWidget {
  const WindowView({super.key, required this.progress});
  final double progress;
  @override
  State<WindowView> createState() => _WindowViewState();
}

class _WindowViewState extends State<WindowView> with SingleTickerProviderStateMixin {
  late final AnimationController _drift = AnimationController(vsync: this, duration: const Duration(seconds: 120));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _drift.stop();
    } else if (!_drift.isAnimating) {
      _drift.repeat();
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final h = math.min(c.maxHeight * 0.92, 520.0);
        final w = h * 0.7;
        return Center(
          child: ExcludeSemantics(
            child: SizedBox(
              width: w,
              height: h,
              child: CustomPaint(painter: _WindowPainter(drift: _drift, hour: DateTime.now().hour + DateTime.now().minute / 60)),
            ),
          ),
        );
      });
}

class _WindowPainter extends CustomPainter {
  _WindowPainter({required this.drift, required this.hour}) : super(repaint: drift);
  final Animation<double> drift;
  final double hour;

  /// Saate göre gökyüzü: üst, orta, ufuk.
  List<Color> _sky() {
    if (hour < 5 || hour >= 21) return const [Color(0xFF060B16), Color(0xFF0E1A2E), Color(0xFF1C2C45)];
    if (hour < 7.5) return const [Color(0xFF1D3557), Color(0xFF5C7FA8), Color(0xFFF2B27A)];
    if (hour < 17) return const [Color(0xFF2F6FC8), Color(0xFF6FA6E2), Color(0xFFCFE3F5)];
    if (hour < 19.5) return const [Color(0xFF24497A), Color(0xFFE08B5A), Color(0xFFF6C98A)];
    return const [Color(0xFF0F1D35), Color(0xFF2A4166), Color(0xFFB8735A)];
  }

  bool get _night => hour < 5 || hour >= 21;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(size.width / 2));
    // Kabin duvarı çerçevesi
    canvas.drawRRect(outer, Paint()..color = const Color(0xFF2A3445));
    final bezel = outer.deflate(size.width * 0.07);
    canvas.drawRRect(bezel, Paint()..color = const Color(0xFF1A2230));
    final glass = bezel.deflate(size.width * 0.045);

    canvas.save();
    canvas.clipRRect(glass);
    final g = glass.outerRect;
    final sky = _sky();
    canvas.drawRect(
      g,
      Paint()
        ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: sky, stops: const [0, 0.55, 0.78]).createShader(g),
    );

    if (_night) {
      final r = math.Random(7);
      final star = Paint()..color = const Color(0xCCFFFFFF);
      for (var i = 0; i < 40; i++) {
        canvas.drawCircle(Offset(g.left + r.nextDouble() * g.width, g.top + r.nextDouble() * g.height * 0.6), r.nextDouble() * 1.2 + 0.3, star);
      }
    }

    // Bulut denizi: ufkun altında üç katman, her biri farklı hızda kayar.
    final cloud = _night ? const Color(0xFF33445E) : Colors.white;
    for (var layer = 0; layer < 3; layer++) {
      final speed = 0.4 + layer * 0.5;
      final y = g.top + g.height * (0.74 + layer * 0.08);
      final paint = Paint()
        ..color = cloud.withValues(alpha: _night ? 0.55 + layer * 0.1 : 0.55 + layer * 0.15)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 10.0 - layer * 2);
      final r = math.Random(layer + 1);
      final step = g.width / 3;
      final shift = (drift.value * speed * g.width * 2) % (step * 6);
      for (var i = -2; i < 8; i++) {
        final x = g.left + i * step - shift + r.nextDouble() * step * 0.6;
        final cw = step * (1.3 + r.nextDouble() * 0.7);
        final ch = g.height * (0.06 + r.nextDouble() * 0.05 + layer * 0.02);
        canvas.drawOval(Rect.fromCenter(center: Offset(x, y), width: cw, height: ch), paint);
      }
      canvas.drawRect(Rect.fromLTRB(g.left, y, g.right, g.bottom), Paint()..color = cloud.withValues(alpha: _night ? 0.6 : 0.85));
    }

    // Camdaki hafif yansıma
    canvas.drawRect(
      g,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white.withValues(alpha: 0.10), Colors.transparent, Colors.transparent],
          stops: const [0, 0.35, 1],
        ).createShader(g),
    );
    canvas.restore();

    // Yarı inik perde
    final shadeH = glass.outerRect.height * 0.16;
    canvas.save();
    canvas.clipRRect(glass);
    canvas.drawRect(Rect.fromLTWH(g.left, g.top, g.width, shadeH), Paint()..color = const Color(0xFFDDE2E8));
    canvas.drawRect(Rect.fromLTWH(g.left, g.top + shadeH - 3, g.width, 3), Paint()..color = const Color(0xFFB9C0C9));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WindowPainter o) => o.hour != hour;
}

// ── Bilet arşivi ─────────────────────────────────

enum StubFilter { all, month, lastMonth }

class StubGallery extends StatefulWidget {
  const StubGallery({super.key, required this.geo, required this.flights, required this.onClose});
  final Geo geo;
  final List<Flight> flights;
  final VoidCallback onClose;
  @override
  State<StubGallery> createState() => _StubGalleryState();
}

class _StubGalleryState extends State<StubGallery> {
  StubFilter _filter = StubFilter.all;

  bool _match(Flight f) {
    final n = DateTime.now();
    return switch (_filter) {
      StubFilter.all => true,
      StubFilter.month => f.start.year == n.year && f.start.month == n.month,
      StubFilter.lastMonth => DateTime(f.start.year, f.start.month) == DateTime(n.year, n.month - 1),
    };
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.flights.where((f) => f.status == FlightStatus.done && widget.geo.cities.containsKey(f.from) && widget.geo.cities.containsKey(f.to)).toList();
    final shown = all.where(_match).toList();
    final min = shown.fold(0, (a, f) => a + f.actualMin);
    final km = shown.fold(0.0, (a, f) => a + distanceKm(widget.geo.at(f.from), widget.geo.at(f.to)));
    return Padding(
      padding: const EdgeInsets.fromLTRB(44, 28, 44, 28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: widget.onClose,
            icon: const Icon(Icons.chevron_left_rounded, color: C.nightMuted),
            label: Text(tx('Uçuş planı', 'Flight plan'), style: t(15, w: 600, color: C.nightMuted)),
            style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
          ),
        ),
        Text(tx('Bilet arşivi', 'Ticket archive'), style: t(44, w: 750, ls: -1.3, h: 1.1, color: C.nightText)),
        const SizedBox(height: 6),
        Text(
          shown.isEmpty ? tx('Her iniş bir bilet olarak burada saklanır.', 'Every landing is kept here as a ticket.') : tx('${shown.length} iniş · ${min >= 60 ? '${min ~/ 60} sa ${min % 60} dk' : '$min dk'} odak · ${NumberFormat.decimalPattern(loc).format(km.round())} km', '${shown.length} landing${shown.length == 1 ? '' : 's'} · ${min >= 60 ? '${min ~/ 60} h ${min % 60} min' : '$min min'} of focus · ${NumberFormat.decimalPattern(loc).format(km.round())} km'),
          style: t(16, color: C.nightMuted),
        ),
        const SizedBox(height: 18),
        Row(children: [
          for (final (f, l) in [(StubFilter.all, tx('Tümü', 'All')), (StubFilter.month, tx('Bu ay', 'This month')), (StubFilter.lastMonth, tx('Geçen ay', 'Last month'))]) ...[
            _FilterChip(label: l, selected: f == _filter, onTap: () => setState(() => _filter = f)),
            const SizedBox(width: 8),
          ],
        ]),
        const SizedBox(height: 20),
        Expanded(
          child: shown.isEmpty
              ? Center(child: Text(all.isEmpty ? tx('Henüz iniş yok. İlk uçuşunu tamamlayınca biletin burada olacak.', 'No landings yet. Finish your first flight and its ticket will be here.') : tx('Bu dönemde iniş yok.', 'No landings in this period.'), style: t(16, color: C.nightMuted)))
              : GridView.builder(
                  padding: EdgeInsets.zero,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 300, mainAxisSpacing: 16, crossAxisSpacing: 16, mainAxisExtent: 268),
                  itemCount: shown.length,
                  itemBuilder: (c, i) => _Stub(geo: widget.geo, flight: shown[i]),
                ),
        ),
      ]),
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        button: true,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          height: 40,
          decoration: BoxDecoration(
            color: selected ? C.nightText : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: selected ? C.nightText : const Color(0xFF3A4A66), width: 1.5),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(widthFactor: 1, child: Text(label, style: t(14, w: 600, color: selected ? C.night : C.nightText))),
            ),
          ),
        ),
      );
}

class _Stub extends StatelessWidget {
  const _Stub({required this.geo, required this.flight});
  final Geo geo;
  final Flight flight;
  @override
  Widget build(BuildContext context) {
    final f = flight;
    return Semantics(
      label: tx('${f.from} - ${f.to}, ${DateFormat('d MMMM y', loc).format(f.start)}, ${f.actualMin} dakika', '${placeName(f.from)} - ${placeName(f.to)}, ${DateFormat('d MMMM y', loc).format(f.start)}, ${f.actualMin} minutes'),
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: C.nightText, borderRadius: BorderRadius.circular(12)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 112,
            child: ColoredBox(
              color: C.nightPanel,
              child: CustomPaint(painter: _RoutePainter(a: geo.at(f.from), b: geo.at(f.to), from: cityCode(f.from), to: cityCode(f.to))),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Row(children: [
              Expanded(child: Text(cityCode(f.from), style: t(26, w: 750, ls: -0.8, h: 1.1, color: C.ink))),
              Transform.rotate(angle: math.pi / 2, child: const Icon(Icons.flight_rounded, size: 16, color: C.muted)),
              Expanded(child: Text(cityCode(f.to), textAlign: TextAlign.right, style: t(26, w: 750, ls: -0.8, h: 1.1, color: C.ink))),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(children: [
              Expanded(child: Text(placeName(f.from), style: t(12, color: C.muted), overflow: TextOverflow.ellipsis)),
              Expanded(child: Text(placeName(f.to), textAlign: TextAlign.right, style: t(12, color: C.muted), overflow: TextOverflow.ellipsis)),
            ]),
          ),
          const Spacer(),
          const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: _Dashes()),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Row(children: [
              _Small(tx('Tarih', 'Date'), DateFormat('d MMM', loc).format(f.start)),
              _Small(tx('Sefer', 'Flight'), flightNo(f.from, f.to)),
              _Small(tx('Koltuk', 'Seat'), seat(f.from, f.to, f.start)),
              _Small(tx('Süre', 'Length'), tx('${f.actualMin} dk', '${f.actualMin} min')),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Small extends StatelessWidget {
  const _Small(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: t(11, color: C.muted)),
          Text(value, style: t(13, w: 700, color: C.ink, tabular: true), overflow: TextOverflow.ellipsis),
        ]),
      );
}

/// Bilet üstündeki küçük rota: iki şehir arası yay, uçlarda kodlar.
class _RoutePainter extends CustomPainter {
  _RoutePainter({required this.a, required this.b, required this.from, required this.to});
  final Offset a, b; // (boylam, enlem)
  final String from, to;

  @override
  void paint(Canvas canvas, Size size) {
    // Arka planda soluk enlem/boylam ızgarası
    final grid = Paint()
      ..color = C.nightLine
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 24) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += 24) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }

    // Eşdikdörtgen izdüşüm, enleme göre düzeltilmiş; iki nokta kutuya sığdırılır.
    final k = math.cos((a.dy + b.dy) / 2 * math.pi / 180);
    Offset proj(Offset p) => Offset(p.dx * k, -p.dy);
    final pa = proj(a), pb = proj(b);
    final box = Rect.fromPoints(pa, pb);
    const pad = 40.0;
    final avail = Size(size.width - pad * 2, size.height - pad * 1.4);
    final span = math.max(box.width / avail.width, box.height / avail.height);
    final s = span == 0 ? 1.0 : 1 / span;
    final center = size.center(Offset.zero);
    Offset toCanvas(Offset p) => center + (p - box.center) * s;
    final A = toCanvas(pa), B = toCanvas(pb);

    final mid = (A + B) / 2;
    final d = B - A;
    final normal = Offset(-d.dy, d.dx) / math.max(1, d.distance);
    final ctrl = mid + normal * (d.distance * 0.25) * (normal.dy > 0 ? -1 : 1);
    final path = Path()
      ..moveTo(A.dx, A.dy)
      ..quadraticBezierTo(ctrl.dx, ctrl.dy, B.dx, B.dy);
    canvas.drawPath(
      path,
      Paint()
        ..color = C.route
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    for (final (p, fill) in [(A, C.night), (B, C.route)]) {
      canvas.drawCircle(p, 5, Paint()..color = fill);
      canvas.drawCircle(
        p,
        5,
        Paint()
          ..color = C.route
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
    void label(String s, Offset p) {
      final tp = TextPainter(text: TextSpan(text: s, style: t(11, w: 700, color: C.nightMuted)), textDirection: TextDirection.ltr)..layout();
      final below = p.dy < size.height / 2;
      tp.paint(canvas, Offset((p.dx - tp.width / 2).clamp(4, size.width - tp.width - 4), below ? p.dy + 9 : p.dy - 9 - tp.height));
    }

    label(from, A);
    label(to, B);
  }

  @override
  bool shouldRepaint(_RoutePainter o) => o.a != a || o.b != b;
}
