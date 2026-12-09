import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../theme.dart';
import '../forms.dart';
import '../shell.dart';
import '../widgets.dart';
import '../../i18n.dart';

/// Harita (A: yol haritası). Bu haftanın pazartesisinden başlayan 8 haftalık şerit:
/// sınavlar, hedefler, alışkanlık temposu ve odak saati planı; altında veriden çıkan öneriler.
const _weeks = 8;
const _labelW = 150.0;

/// Tam hazırlık için varsayılan odak süresi (dk). Öneri kartındaki günlük tempo bundan hesaplanır.
const _fullPrepMin = 600;

class RoadmapPage extends StatelessWidget {
  const RoadmapPage({super.key, required this.onGo});
  final ValueChanged<AppTab> onGo;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = today.subtract(Duration(days: today.weekday - 1));
    final end = start.add(const Duration(days: _weeks * 7));
    final span = (_weeks * 7).toDouble();
    double frac(DateTime d) => (d.difference(start).inHours / 24 / span).clamp(0.0, 1.0);

    final exams = s.exams.where((e) {
      final d = parseDateKey(e.date);
      return !d.isBefore(today) && d.isBefore(end);
    }).toList()
      ..sort((a, b) => a.date.compareTo(b.date));
    final goals = s.goals.where((g) => g.value < 100).toList()..sort((a, b) => (a.deadline ?? '9999').compareTo(b.deadline ?? '9999'));

    return PageFrame(
      title: tx('Harita', 'Roadmap'),
      subtitle: tx('Önümüzdeki 8 hafta', 'The next 8 weeks'),
      children: [
        Panel(
          child: LayoutBuilder(builder: (context, c) {
            final track = c.maxWidth - _labelW;
            final todayX = _labelW + track * frac(today.add(const Duration(hours: 12)));
            return Stack(clipBehavior: Clip.none, children: [
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                _WeekHeader(start: start),
                const SizedBox(height: 14),
                _Row(
                  label: tx('Sınavlar', 'Exams'),
                  child: exams.isEmpty
                      ? _hint(tx('8 hafta içinde sınav yok', 'No exams in the next 8 weeks'))
                      : _ExamTrack(exams: exams, fracOf: (e) => frac(parseDateKey(e.date).add(const Duration(hours: 12))), onTap: () => onGo(AppTab.exams)),
                ),
                _Row(
                  label: tx('Hedefler', 'Goals'),
                  child: goals.isEmpty
                      ? _hint(tx('Süren hedef yok', 'No goals in progress'))
                      : Column(children: [
                          for (final g in goals.take(4))
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: _GoalBar(goal: g, widthFrac: g.deadline == null ? 1.0 : math.max(0.12, frac(parseDateKey(g.deadline!).add(const Duration(days: 1))))),
                            ),
                        ]),
                ),
                _Row(label: tx('Alışkanlıklar', 'Habits'), child: s.habits.isEmpty ? _hint(tx('Alışkanlık eklenmemiş', 'No habits added')) : _HabitWeeks(store: s, start: start)),
                _Row(label: tx('Odak saati', 'Focus time'), last: true, child: _FocusWeeks(store: s, start: start, exams: exams)),
                Padding(
                  padding: const EdgeInsets.only(left: _labelW, top: 12),
                  child: Text(tx('Kesik çizgili kutular plan. Mavi olanlar sınav öncesi haftalar: önerilen odak süresi daha yüksek.', 'Dashed boxes are the plan. Blue ones are the weeks before an exam, when the suggested focus time goes up.'), style: t(13, color: C.muted)),
                ),
              ]),
              // Bugün çizgisi: bütün satırları keser.
              Positioned(
                left: todayX - 1,
                top: 26,
                bottom: 34,
                child: IgnorePointer(child: Container(width: 2, color: C.lift)),
              ),
              Positioned(left: todayX + 6, top: 24, child: IgnorePointer(child: Text(tx('Bugün', 'Today'), style: t(12, w: 700, color: C.lift)))),
            ]);
          }),
        ),
        const SizedBox(height: 24),
        _Insights(store: s, exams: exams, goals: goals, start: start, onGo: onGo),
      ],
    );
  }
}

Widget _hint(String s) => Align(alignment: Alignment.centerLeft, child: Text(s, style: t(14, color: C.muted)));

class _WeekHeader extends StatelessWidget {
  const _WeekHeader({required this.start});
  final DateTime start;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: _labelW),
        child: Row(children: [
          for (var w = 0; w < _weeks; w++)
            Expanded(child: Text(fmtDate(dateKey(start.add(Duration(days: w * 7))), pattern: 'd MMM'), style: t(13, color: C.muted, w: w == 0 ? 650 : 400))),
        ]),
      );
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.child, this.last = false});
  final String label;
  final Widget child;
  final bool last;
  @override
  Widget build(BuildContext context) => Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: C.lineSoft))),
        child: Row(children: [
          SizedBox(width: _labelW, child: Text(label, style: t(15, w: 650))),
          Expanded(child: child),
        ]),
      );
}

/// Sınav noktaları; birbirine yakın etiketler ikinci satıra iner.
class _ExamTrack extends StatelessWidget {
  const _ExamTrack({required this.exams, required this.fracOf, required this.onTap});
  final List<Exam> exams;
  final double Function(Exam) fracOf;
  final VoidCallback onTap;

  static const _weeks = 8, _maxNames = 3;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, c) {
        final w = c.maxWidth, colW = w / _weeks;
        // Noktalar gerçek günlerinde; aynı güne düşenler yan yana kayar.
        final perDay = <String, int>{};
        final dots = <(Exam, double)>[];
        final perWeek = List.generate(_weeks, (_) => <Exam>[]);
        for (final e in exams) {
          final f = fracOf(e);
          final n = perDay[e.date] = (perDay[e.date] ?? -1) + 1;
          dots.add((e, w * f - 6 + n * 7));
          perWeek[(f * _weeks).floor().clamp(0, _weeks - 1)].add(e);
        }
        final lines = perWeek.map((l) => l.length > _maxNames ? _maxNames + 1 : l.length).fold(0, math.max);
        String tip(Exam e) => '${e.name} · ${fmtDate(e.date, pattern: 'd MMMM EEEE')} · ${countdown(daysUntil(e.date))} · ${tx('hazırlık %${e.progress}', '${e.progress}% ready')}';
        return SizedBox(
          height: 22 + lines * 20.0,
          child: Stack(clipBehavior: Clip.none, children: [
            for (final (e, x) in dots)
              Positioned(
                left: x,
                top: 0,
                child: Tooltip(
                  message: tip(e),
                  child: Container(width: 12, height: 12, decoration: BoxDecoration(color: C.danger, shape: BoxShape.circle, border: Border.all(color: C.surface, width: 1.5))),
                ),
              ),
            // Adlar hafta sütunlarına hizalı: en çok üç ad, fazlası "+N sınav".
            for (var i = 0; i < _weeks; i++)
              if (perWeek[i].isNotEmpty)
                Positioned(
                  left: i * colW,
                  top: 20,
                  width: colW - 10,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    for (final e in perWeek[i].take(perWeek[i].length > _maxNames ? _maxNames - 1 : _maxNames))
                      Tooltip(
                        message: tip(e),
                        child: InkWell(
                          onTap: onTap,
                          child: SizedBox(height: 20, child: Text(e.name, style: t(13, w: 600), maxLines: 1, overflow: TextOverflow.ellipsis)),
                        ),
                      ),
                    if (perWeek[i].length > _maxNames)
                      Tooltip(
                        message: perWeek[i].skip(_maxNames - 1).map(tip).join('\n'),
                        child: InkWell(
                          onTap: onTap,
                          child: SizedBox(
                            height: 20,
                            child: Text(tx('+${perWeek[i].length - (_maxNames - 1)} sınav daha', '+${perWeek[i].length - (_maxNames - 1)} more'), style: t(13, w: 600, color: C.danger)),
                          ),
                        ),
                      ),
                  ]),
                ),
          ]),
        );
      });
}

class _GoalBar extends StatelessWidget {
  const _GoalBar({required this.goal, required this.widthFrac});
  final Goal goal;
  final double widthFrac;
  @override
  Widget build(BuildContext context) {
    final p = goal.value / 100;
    return Align(
      alignment: Alignment.centerLeft,
      child: FractionallySizedBox(
        widthFactor: widthFrac,
        child: Tooltip(
          message: goal.deadline == null ? tx('Son tarih yok', 'No deadline') : tx('Son tarih ${fmtDate(goal.deadline!)} · ${countdown(daysUntil(goal.deadline!))}', 'Due ${fmtDate(goal.deadline!)} · ${countdown(daysUntil(goal.deadline!))}'),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 28,
              child: Stack(children: [
                // Koyu yazılı açık katman, üstünde dolgu kadar kırpılmış beyaz yazılı mavi katman:
                // yazı nerede olursa olsun okunur.
                Positioned.fill(child: _goalLabel(goal, bg: C.liftTint, fg: C.liftDeep, pctFg: C.liftDeep)),
                Positioned.fill(child: ClipRect(clipper: _LeftClip(p.clamp(0.0, 1.0)), child: _goalLabel(goal, bg: C.lift, fg: Colors.white, pctFg: Colors.white))),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

Widget _goalLabel(Goal g, {required Color bg, required Color fg, required Color pctFg}) => ColoredBox(
      color: bg,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(children: [
          Expanded(child: Text(g.name, overflow: TextOverflow.ellipsis, style: t(13, w: 650, color: fg))),
          Text(pct(g.value), style: t(13, w: 650, color: pctFg, tabular: true)),
        ]),
      ),
    );

class _LeftClip extends CustomClipper<Rect> {
  _LeftClip(this.f);
  final double f;
  @override
  Rect getClip(Size size) => Rect.fromLTWH(0, 0, size.width * f, size.height);
  @override
  bool shouldReclip(_LeftClip o) => o.f != f;
}

/// Haftalık alışkanlık temposu: geçen/bu hafta oran kadar dolu, gelecek haftalar kesik çizgi.
class _HabitWeeks extends StatelessWidget {
  const _HabitWeeks({required this.store, required this.start});
  final Store store;
  final DateTime start;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return Row(children: [
      for (var w = 0; w < _weeks; w++)
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(left: w == 0 ? 0 : 6),
            child: Builder(builder: (_) {
              final ws = start.add(Duration(days: w * 7));
              if (ws.isAfter(today)) return const _Dashed(height: 28, color: Color(0xFFC9CCC4));
              final elapsed = math.min(7, today.difference(ws).inDays + 1);
              var done = 0;
              var expected = 0.0;
              for (final h in store.habits) {
                for (var d = 0; d < elapsed; d++) {
                  if (store.habitDone(h.id, dateKey(ws.add(Duration(days: d))))) done++;
                }
                expected += h.freq * elapsed / 7;
              }
              final rate = expected == 0 ? 0.0 : (done / expected).clamp(0.0, 1.0);
              return Tooltip(
                message: tx('Bu hafta $done tamamlandı · beklenenin %${(rate * 100).round()}\'i', '$done done this week · ${(rate * 100).round()}% of the target'),
                child: Container(
                  height: 28,
                  decoration: BoxDecoration(
                    color: rate == 0 ? C.lineSoft : Color.lerp(const Color(0xFFFBE3B5), C.amber, rate),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
              );
            }),
          ),
        ),
    ]);
  }
}

/// Haftalık odak: bu hafta gerçek (koyu), sonraki haftalar plan (kesik). Sınav öncesi haftalar mavi ve daha yüksek.
class _FocusWeeks extends StatelessWidget {
  const _FocusWeeks({required this.store, required this.start, required this.exams});
  final Store store;
  final DateTime start;
  final List<Exam> exams;
  @override
  Widget build(BuildContext context) {
    // Plan tabanı: son 4 haftanın ortalaması, hiç uçuş yoksa haftada 2 saat.
    var past = 0;
    final from = start.subtract(const Duration(days: 28));
    for (final f in store.flights) {
      if (f.status == FlightStatus.done && !f.start.isBefore(from) && f.start.isBefore(start)) past += f.actualMin;
    }
    final base = past == 0 ? 120.0 : past / 4;
    final actual = store.weekFocus().fold(0, (a, b) => a + b);
    final examWeeks = <int>{};
    for (final e in exams) {
      final w = parseDateKey(e.date).difference(start).inDays ~/ 7;
      examWeeks..add(w)..add(w - 1); // sınav haftası ve bir önceki
    }
    final values = [
      for (var w = 0; w < _weeks; w++)
        w == 0 ? math.max(actual.toDouble(), 1) : (examWeeks.contains(w) ? base * 1.5 : base),
    ];
    final plan0 = examWeeks.contains(0) ? base * 1.5 : base;
    final maxV = [...values, plan0].reduce(math.max);
    const h = 48.0;
    return SizedBox(
      height: h + 26,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var w = 0; w < _weeks; w++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(left: w == 0 ? 0 : 6),
              child: Column(mainAxisAlignment: MainAxisAlignment.end, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(w == 0 ? fmtMinutes(actual) : '~${fmtMinutes(values[w].round())}', style: t(12, color: w == 0 ? C.ink : C.muted, tabular: true)),
                const SizedBox(height: 4),
                Tooltip(
                  message: w == 0 ? tx('Bu hafta ${fmtMinutes(actual)} odak · plan ~${fmtMinutes(plan0.round())}', '${fmtMinutes(actual)} of focus this week · plan ~${fmtMinutes(plan0.round())}') : (examWeeks.contains(w) ? tx('Sınav haftası: önerilen ~${fmtMinutes(values[w].round())}', 'Exam week: aim for ~${fmtMinutes(values[w].round())}') : tx('Plan ~${fmtMinutes(values[w].round())}', 'Plan ~${fmtMinutes(values[w].round())}')),
                  child: w == 0
                      ? Stack(alignment: Alignment.bottomCenter, fit: StackFit.passthrough, children: [
                          _Dashed(height: math.max(6, h * plan0 / maxV), color: examWeeks.contains(0) ? C.lift : const Color(0xFFC9CCC4)),
                          Container(height: math.max(3, h * values[0] / maxV), decoration: BoxDecoration(color: C.ink, borderRadius: BorderRadius.circular(3))),
                        ])
                      : _Dashed(height: math.max(6, h * values[w] / maxV), color: examWeeks.contains(w) ? C.lift : const Color(0xFFC9CCC4)),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _Dashed extends StatelessWidget {
  const _Dashed({required this.height, required this.color});
  final double height;
  final Color color;
  @override
  Widget build(BuildContext context) => SizedBox(height: height, child: CustomPaint(painter: _DashPainter(color)));
}

class _DashPainter extends CustomPainter {
  _DashPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4)).deflate(0.75);
    final path = Path()..addRRect(r);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 7) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4, m.length)), p);
      }
    }
  }

  @override
  bool shouldRepaint(_DashPainter o) => o.color != color;
}

/// Veriden çıkan en fazla üç öneri.
class _Insights extends StatelessWidget {
  const _Insights({required this.store, required this.exams, required this.goals, required this.start, required this.onGo});
  final Store store;
  final List<Exam> exams;
  final List<Goal> goals;
  final DateTime start;
  final ValueChanged<AppTab> onGo;

  @override
  Widget build(BuildContext context) {
    final cards = <Widget>[];

    // 1) En yakın sınav için günlük tempo
    final next = exams.where((e) => e.progress < 100).firstOrNull;
    if (next != null) {
      final d = math.max(1, daysUntil(next.date));
      final need = ((100 - next.progress) / 100 * _fullPrepMin / d).ceil();
      cards.add(_Card(
        title: tx('${next.name} için tempo', 'Pace for ${next.name}'),
        body: [
          TextSpan(text: tx('Hazırlık %${next.progress}, ${countdown(daysUntil(next.date)).toLowerCase()}. Yetişmesi için günde ', '${next.progress}% ready, ${countdown(daysUntil(next.date)).toLowerCase()}. To make it you need ')),
          TextSpan(text: fmtMinutes(need), style: t(14, w: 700)),
          TextSpan(text: tx(' odak gerekiyor.', ' of focus a day.')),
        ],
        action: tx('Bugünkü uçuşu planla', "Plan today's flight"),
        onTap: () => onGo(AppTab.focus),
      ));
    }

    // 2) En yoğun hafta (en çok sınav)
    final perWeek = <int, List<Exam>>{};
    for (final e in exams) {
      perWeek.putIfAbsent(parseDateKey(e.date).difference(start).inDays ~/ 7, () => []).add(e);
    }
    final busiest = perWeek.entries.where((e) => e.value.length >= 2).fold<MapEntry<int, List<Exam>>?>(null, (a, b) => a == null || b.value.length > a.value.length ? b : a);
    if (busiest != null) {
      final ws = dateKey(start.add(Duration(days: busiest.key * 7)));
      cards.add(_Card(
        title: tx('Yoğun hafta: ${fmtDate(ws, pattern: 'd MMMM')}', 'Busy week: ${fmtDate(ws, pattern: 'd MMMM')}'),
        body: [
          TextSpan(
            text: tx(
                '${busiest.value.length} sınav aynı haftada: ${busiest.value.take(3).map((e) => e.name).join(', ')}'
                    '${busiest.value.length > 3 ? ' ve ${busiest.value.length - 3} sınav daha' : ''}. Hazırlığı önceki haftaya yaymak iyi olur.',
                '${busiest.value.length} exams in the same week: ${busiest.value.take(3).map((e) => e.name).join(', ')}'
                    '${busiest.value.length > 3 ? ' and ${busiest.value.length - 3} more' : ''}. Spreading the prep into the week before helps.'),
          ),
        ],
        action: tx('Takvimde gör', 'See in calendar'),
        onTap: () => onGo(AppTab.calendar),
      ));
    }

    // 3) Son tarihi en yakın hedef için haftalık tempo
    final g = goals.where((g) => g.deadline != null && daysUntil(g.deadline!) >= 0).firstOrNull;
    if (g != null) {
      final weeksLeft = math.max(1.0, daysUntil(g.deadline!) / 7);
      final perWeek = ((100 - g.value) / weeksLeft).ceil();
      cards.add(_Card(
        title: g.name,
        body: [
          TextSpan(text: tx('Son tarihe ${countdown(daysUntil(g.deadline!)).toLowerCase()}. Yetişmek için her hafta ', 'Deadline ${countdown(daysUntil(g.deadline!)).toLowerCase()}. To make it you need ')),
          TextSpan(text: pct(perWeek), style: t(14, w: 700)),
          TextSpan(text: tx(' ilerleme gerekiyor.', ' progress every week.')),
        ],
        action: tx('Hedefi gör', 'See goal'),
        onTap: () => onGo(AppTab.goals),
      ));
    }

    if (cards.isEmpty) {
      return EmptyState(text: tx('Öneriler için bir sınav ya da son tarihli bir hedef ekle.', 'Add an exam or a goal with a deadline to get suggestions.'), action: tx('Sınav ekle', 'Add exam'), onTap: () => onGo(AppTab.exams));
    }
    return EqualRow(children: [
      for (var i = 0; i < 3; i++) ...[
        if (i > 0) const SizedBox(width: 24),
        Expanded(child: i < cards.length ? cards[i] : const SizedBox.shrink()),
      ],
    ]);
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.body, required this.action, required this.onTap});
  final String title;
  final List<InlineSpan> body;
  final String action;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Panel(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: t(17, w: 700)),
          const SizedBox(height: 6),
          Text.rich(TextSpan(style: t(14, color: C.ink2, h: 1.45), children: body)),
          const Spacer(),
          TextButton(
            onPressed: onTap,
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 44), alignment: Alignment.centerLeft),
            child: Text(action, style: t(15, w: 650, color: C.lift)),
          ),
        ]),
      );
}
