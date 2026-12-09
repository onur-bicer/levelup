import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../theme.dart';
import '../forms.dart';
import '../widgets.dart';
import '../../i18n.dart';

/// Haftalık / aylık rapor. Her şey mevcut kayıtlardan hesaplanır; ayrıca bir şey saklanmaz.
class ReportPage extends StatefulWidget {
  const ReportPage({super.key});
  @override
  State<ReportPage> createState() => _ReportPageState();
}

enum _Span { week, month }

/// [start, end) aralığı; end hariç.
class _Period {
  _Period(this.start, this.end);
  final DateTime start, end;
  int get days => end.difference(start).inDays;
  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(end);
  bool containsKey(String k) => k.compareTo(dateKey(start)) >= 0 && k.compareTo(dateKey(end)) < 0;
  Iterable<DateTime> get dayList sync* {
    for (var i = 0; i < days; i++) {
      yield start.add(Duration(days: i));
    }
  }
}

DateTime _today() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

_Period _periodFor(_Span span, int offset) {
  final t = _today();
  if (span == _Span.week) {
    final monday = t.subtract(Duration(days: t.weekday - 1)).add(Duration(days: 7 * offset));
    return _Period(monday, monday.add(const Duration(days: 7)));
  }
  final first = DateTime(t.year, t.month + offset);
  return _Period(first, DateTime(first.year, first.month + 1));
}

/// Bir dönemin sayıları.
class _Stats {
  _Stats(Store s, _Period p) {
    final today = _today();
    // Sürmekte olan dönemde yalnızca bugüne kadarki günler beklenir.
    final elapsed = p.end.isAfter(today) ? math.max(0, today.difference(p.start).inDays + 1) : p.days;
    elapsedDays = math.min(elapsed, p.days);

    dailyFocus = List.filled(p.days, 0);
    for (final f in s.flights) {
      final d = DateTime(f.start.year, f.start.month, f.start.day);
      if (!p.contains(d)) continue;
      if (f.status == FlightStatus.done) {
        focus += f.actualMin;
        dailyFocus[d.difference(p.start).inDays] += f.actualMin;
        flightsDone++;
        longest = math.max(longest, f.actualMin);
        cities[f.to] = (cities[f.to] ?? 0) + 1;
      } else {
        flightsAborted++;
      }
    }

    for (final h in s.habits) {
      final logs = s.habitLogs[h.id] ?? const {};
      var done = 0, missed = 0;
      logs.forEach((k, v) {
        if (!p.containsKey(k)) return;
        if (v == 'done') done++;
        if (v == 'missed') missed++;
      });
      final expected = h.freq * elapsedDays / 7;
      habits.add((h, done, missed, expected));
      habitDone += done;
      habitExpected += expected;
    }

    workouts = s.workouts.where((w) => p.containsKey(w.date)).length;
    gymMissed = s.gymMissed.where(p.containsKey).length;
    journal = s.journal.where((j) => p.containsKey(j.date)).toList()..sort((a, b) => a.date.compareTo(b.date));
    tasksDone = s.notes.where((n) => n.isTask && n.done && p.containsKey(n.date)).length;
    exams = s.exams.where((e) => p.containsKey(e.date)).toList()..sort((a, b) => a.date.compareTo(b.date));

    // Seviye XP'siyle aynı kurallar; hedef/sınav ilerlemesinin tarihi tutulmadığı için onlar dahil değil.
    xp = habitDone * 10 + workouts * 25 + focus + journal.length * 5 + tasksDone * 5;
  }

  int elapsedDays = 0;
  int focus = 0, flightsDone = 0, flightsAborted = 0, longest = 0;
  late List<int> dailyFocus;
  final cities = <String, int>{};
  final habits = <(Habit, int, int, double)>[];
  int habitDone = 0;
  double habitExpected = 0;
  int workouts = 0, gymMissed = 0, tasksDone = 0, xp = 0;
  late List<JournalEntry> journal;
  late List<Exam> exams;

  double get habitRate => habitExpected == 0 ? 0 : (habitDone / habitExpected).clamp(0.0, 1.0);
  double? get moodAvg => journal.isEmpty ? null : journal.fold(0, (a, j) => a + j.mood) / journal.length;
}

class _ReportPageState extends State<ReportPage> {
  _Span _span = _Span.week;
  int _offset = 0; // 0 = bu dönem, -1 = önceki...

  String _title(_Period p) {
    if (_span == _Span.month) {
      final s = DateFormat('MMMM y', loc).format(p.start);
      return s[0].toUpperCase() + s.substring(1);
    }
    final last = p.end.subtract(const Duration(days: 1));
    final sameMonth = p.start.month == last.month;
    return sameMonth
        ? '${p.start.day}–${DateFormat('d MMMM', loc).format(last)}'
        : '${DateFormat('d MMM', loc).format(p.start)} – ${DateFormat('d MMM', loc).format(last)}';
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final p = _periodFor(_span, _offset);
    final prev = _periodFor(_span, _offset - 1);
    final cur = _Stats(s, p);
    final old = _Stats(s, prev);
    final word = _span == _Span.week ? tx('hafta', 'week') : tx('ay', 'month');
    final isNow = _offset == 0;
    // Ayarlar'da gizlenen bölümler rapordan da çıkar.
    final focusOn = s.moduleOn('focus'), habitsOn = s.moduleOn('habits'), gymOn = s.moduleOn('gym'), journalOn = s.moduleOn('journal');
    Widget row(List<(int, Widget)> items) => EqualRow(children: [
          for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(width: 16), Expanded(flex: items[i].$1, child: items[i].$2)],
        ]);

    return PageFrame(
      title: tx('Rapor', 'Report'),
      subtitle: '${_title(p)}${isNow ? tx(' · bu $word', ' · this $word') : ''}',
      actions: [
        _Segmented(
          value: _span,
          onChanged: (v) => setState(() {
            _span = v;
            _offset = 0;
          }),
        ),
        IconButton(tooltip: tx('Önceki $word', 'Previous $word'), onPressed: () => setState(() => _offset--), icon: const Icon(Icons.chevron_left_rounded, color: C.ink)),
        IconButton(
          tooltip: tx('Sonraki $word', 'Next $word'),
          onPressed: isNow ? null : () => setState(() => _offset++),
          icon: Icon(Icons.chevron_right_rounded, color: isNow ? C.line : C.ink),
        ),
      ],
      children: [
        row([
          if (focusOn) (1, _Kpi(label: tx('Odak', 'Focus'), value: fmtMinutes(cur.focus), delta: _deltaMin(cur.focus, old.focus, word))),
          if (habitsOn)
            (
              1,
              _Kpi(
                label: tx('Alışkanlık', 'Habits'),
                value: cur.habits.isEmpty ? '—' : pct((cur.habitRate * 100).round()),
                delta: cur.habits.isEmpty ? null : _deltaPct(cur.habitRate, old.habitRate, word),
              ),
            ),
          if (gymOn) (1, _Kpi(label: tx('Antrenman', 'Workouts'), value: '${cur.workouts}', delta: _deltaCount(cur.workouts, old.workouts, word))),
          (1, _Kpi(label: tx('Kazanılan XP', 'XP earned'), value: fmtNum(cur.xp), delta: _deltaCount(cur.xp, old.xp, word), dark: true)),
        ]),
        const SizedBox(height: 16),
        if (focusOn) ...[
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: h2(tx('Günlük odak', 'Daily focus'))),
              if (cur.focus > 0) Text(tx('Günde ortalama ${fmtMinutes((cur.focus / math.max(1, cur.elapsedDays)).round())}', '${fmtMinutes((cur.focus / math.max(1, cur.elapsedDays)).round())} a day on average'), style: t(14, color: C.muted)),
            ]),
            const SizedBox(height: 16),
            _FocusChart(period: p, values: cur.dailyFocus, span: _span),
          ]),
        ),
        const SizedBox(height: 16),
        ],
        if (habitsOn || journalOn) ...[
          row([
            if (habitsOn) (3, _HabitTable(stats: cur)),
            if (journalOn) (2, _MoodCard(stats: cur, period: p)),
          ]),
          const SizedBox(height: 16),
        ],
        row([
          if (focusOn) (1, _FlightsCard(stats: cur)),
          (1, _Highlights(stats: cur, period: p, word: word)),
        ]),
      ],
    );
  }
}

// ── Önceki döneme göre fark metinleri ──────────
(String, bool?) _deltaMin(int a, int b, String word) {
  if (a == b) return (tx('geçen $word ile aynı', 'same as last $word'), null);
  final up = a > b;
  return (tx('${up ? '+' : '−'}${fmtMinutes((a - b).abs())} geçen ${word}a göre', '${up ? '+' : '−'}${fmtMinutes((a - b).abs())} vs last $word'), up);
}

(String, bool?) _deltaCount(int a, int b, String word) {
  if (a == b) return (tx('geçen $word ile aynı', 'same as last $word'), null);
  final up = a > b;
  return (tx('${up ? '+' : '−'}${fmtNum((a - b).abs())} geçen ${word}a göre', '${up ? '+' : '−'}${fmtNum((a - b).abs())} vs last $word'), up);
}

(String, bool?) _deltaPct(double a, double b, String word) {
  final d = ((a - b) * 100).round();
  if (d == 0) return (tx('geçen $word ile aynı', 'same as last $word'), null);
  return (tx('${d > 0 ? '+' : '−'}${d.abs()} puan geçen ${word}a göre', '${d > 0 ? '+' : '−'}${d.abs()} points vs last $word'), d > 0);
}

class _Segmented extends StatelessWidget {
  const _Segmented({required this.value, required this.onChanged});
  final _Span value;
  final ValueChanged<_Span> onChanged;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: C.tray, borderRadius: BorderRadius.circular(10)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (v, l) in [(_Span.week, tx('Hafta', 'Week')), (_Span.month, tx('Ay', 'Month'))])
            Semantics(
              selected: v == value,
              button: true,
              child: InkWell(
                onTap: () => onChanged(v),
                borderRadius: BorderRadius.circular(7),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: v == value ? C.ink : Colors.transparent, borderRadius: BorderRadius.circular(7)),
                  child: Text(l, style: t(15, w: 650, color: v == value ? C.bg : C.ink2)),
                ),
              ),
            ),
        ]),
      );
}

class _Kpi extends StatelessWidget {
  const _Kpi({required this.label, required this.value, this.delta, this.dark = false});
  final String label, value;
  final (String, bool?)? delta;
  final bool dark;
  @override
  Widget build(BuildContext context) {
    final up = delta?.$2;
    final dc = up == true ? (dark ? C.route : C.lift) : (dark ? C.inkMuted : C.muted);
    return Panel(
      dark: dark,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: t(14, w: 600, color: dark ? C.inkMuted : C.muted)),
        const SizedBox(height: 4),
        Text(value, style: t(34, w: 750, ls: -1, tabular: true, h: 1.1, color: dark ? C.bg : C.ink)),
        const SizedBox(height: 6),
        Text(delta?.$1 ?? ' ', style: t(13, color: dc, w: up == true ? 600 : 400)),
      ]),
    );
  }
}

class _FocusChart extends StatelessWidget {
  const _FocusChart({required this.period, required this.values, required this.span});
  final _Period period;
  final List<int> values;
  final _Span span;
  @override
  Widget build(BuildContext context) {
    final today = _today();
    final maxV = math.max(30, values.fold(0, math.max)).toDouble();
    final nonZero = values.where((v) => v > 0).toList();
    final avg = nonZero.isEmpty ? 0.0 : values.fold(0, (a, b) => a + b) / values.length;
    const h = 150.0;
    final days = period.dayList.toList();
    final gap = span == _Span.week ? 14.0 : 4.0;
    return Column(children: [
      SizedBox(
        height: h,
        child: Stack(children: [
          // Ortalama çizgisi
          if (avg > 0)
            Positioned(
              left: 0,
              right: 0,
              bottom: h * avg / maxV,
              child: Row(children: [
                Expanded(child: CustomPaint(size: const Size(double.infinity, 1), painter: _DashLine())),
                const SizedBox(width: 6),
                Text(tx('ort.', 'avg'), style: t(11, color: C.muted)),
              ]),
            ),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < days.length; i++)
              Expanded(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: gap / 2),
                  child: Tooltip(
                    message: '${DateFormat('d MMMM EEEE', loc).format(days[i])} · ${values[i] == 0 ? tx('odak yok', 'no focus') : fmtMinutes(values[i])}',
                    child: Container(
                      height: values[i] == 0 ? 3 : math.max(4, h * values[i] / maxV),
                      decoration: BoxDecoration(
                        color: values[i] == 0
                            ? C.lineSoft
                            : days[i] == today
                                ? C.lift
                                : C.ink,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ]),
      ),
      const SizedBox(height: 8),
      Row(children: [
        for (var i = 0; i < days.length; i++)
          Expanded(
            child: Text(
              span == _Span.week
                  ? DateFormat('EEE', loc).format(days[i])
                  : (days[i].day == 1 || days[i].day % 5 == 0 ? '${days[i].day}' : ''),
              textAlign: TextAlign.center,
              style: t(12, color: days[i] == today ? C.lift : C.muted, w: days[i] == today ? 700 : 400),
            ),
          ),
      ]),
    ]);
  }
}

class _DashLine extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = C.muted
      ..strokeWidth = 1;
    for (var x = 0.0; x < size.width; x += 7) {
      canvas.drawLine(Offset(x, 0), Offset(math.min(x + 4, size.width), 0), p);
    }
  }

  @override
  bool shouldRepaint(_DashLine o) => false;
}

class _HabitTable extends StatelessWidget {
  const _HabitTable({required this.stats});
  final _Stats stats;
  @override
  Widget build(BuildContext context) => Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          h2(tx('Alışkanlıklar', 'Habits')),
          const SizedBox(height: 12),
          if (stats.habits.isEmpty) Text(tx('Alışkanlık eklenmemiş.', 'No habits added.'), style: t(15, color: C.muted)),
          for (final (h, done, missed, expected) in stats.habits)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Container(width: 10, height: 10, decoration: BoxDecoration(color: Color(h.color), shape: BoxShape.circle)),
                const SizedBox(width: 10),
                SizedBox(width: 170, child: Text(h.name, style: t(15, w: 600), overflow: TextOverflow.ellipsis)),
                Expanded(child: Bar(value: expected == 0 ? 0 : done / expected, color: Color(h.color), height: 8)),
                const SizedBox(width: 14),
                SizedBox(
                  width: 110,
                  child: Text(
                    '$done / ${expected.round()}${missed > 0 ? tx(' · $missed atlandı', ' · $missed skipped') : ''}',
                    textAlign: TextAlign.right,
                    style: t(13, color: C.ink2, tabular: true),
                  ),
                ),
              ]),
            ),
        ]),
      );
}

class _MoodCard extends StatelessWidget {
  const _MoodCard({required this.stats, required this.period});
  final _Stats stats;
  final _Period period;
  @override
  Widget build(BuildContext context) {
    final avg = stats.moodAvg;
    final counts = List.filled(5, 0);
    for (final j in stats.journal) {
      counts[(j.mood - 1).clamp(0, 4)]++;
    }
    final maxC = math.max(1, counts.reduce(math.max));
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        h2(tx('Ruh hali', 'Mood')),
        const SizedBox(height: 4),
        Text(
          avg == null ? tx('Bu dönemde günlük kaydı yok.', 'No journal entries in this period.') : tx('Ortalama ${avg.toStringAsFixed(1)} · ${moodName(avg.round())} · ${stats.journal.length} gün yazıldı', 'Average ${avg.toStringAsFixed(1)} · ${moodName(avg.round())} · ${stats.journal.length} day${stats.journal.length == 1 ? '' : 's'} written'),
          style: t(14, color: C.muted),
        ),
        const SizedBox(height: 14),
        for (var m = 5; m >= 1; m--)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(children: [
              SizedBox(width: 88, child: Text(moodName(m), style: t(13, color: C.ink2))),
              Expanded(child: Bar(value: counts[m - 1] / maxC, color: m >= 4 ? C.lift : (m == 3 ? C.route : C.amber), height: 8)),
              SizedBox(width: 28, child: Text('${counts[m - 1]}', textAlign: TextAlign.right, style: t(13, tabular: true))),
            ]),
          ),
      ]),
    );
  }
}

class _FlightsCard extends StatelessWidget {
  const _FlightsCard({required this.stats});
  final _Stats stats;
  @override
  Widget build(BuildContext context) {
    final top = stats.cities.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        h2(tx('Odak uçuşları', 'Focus flights')),
        const SizedBox(height: 14),
        Row(children: [
          _Mini(value: '${stats.flightsDone}', label: tx('tamamlanan', 'completed')),
          const SizedBox(width: 28),
          _Mini(value: '${stats.flightsAborted}', label: tx('yarıda kalan', 'abandoned')),
          const SizedBox(width: 28),
          _Mini(value: stats.longest == 0 ? '—' : fmtMinutes(stats.longest), label: tx('en uzun', 'longest')),
        ]),
        const SizedBox(height: 14),
        Text(
          top.isEmpty ? tx('Bu dönemde iniş yok.', 'No landings in this period.') : tx('En çok inilen: ${top.take(3).map((e) => '${e.key} (${e.value})').join(', ')}', 'Most visited: ${top.take(3).map((e) => '${placeName(e.key)} (${e.value})').join(', ')}'),
          style: t(14, color: C.ink2),
        ),
      ]),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.value, required this.label});
  final String value, label;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value, style: t(24, w: 750, ls: -0.5, tabular: true, h: 1.1)),
        Text(label, style: t(13, color: C.muted)),
      ]);
}

/// Dönemin dikkat çeken birkaç gerçeği; uydurma yorum yok, yalnızca sayılar.
class _Highlights extends StatelessWidget {
  const _Highlights({required this.stats, required this.period, required this.word});
  final _Stats stats;
  final _Period period;
  final String word;
  @override
  Widget build(BuildContext context) {
    final lines = <String>[];
    final f = stats.dailyFocus;
    if (stats.focus > 0 && StoreScope.of(context).moduleOn('focus')) {
      var best = 0;
      for (var i = 1; i < f.length; i++) {
        if (f[i] > f[best]) best = i;
      }
      lines.add(tx('En verimli gün ${DateFormat('d MMMM EEEE', loc).format(period.start.add(Duration(days: best)))}: ${fmtMinutes(f[best])} odak.', 'Best day: ${DateFormat('EEEE, d MMMM', loc).format(period.start.add(Duration(days: best)))}, ${fmtMinutes(f[best])} of focus.'));
    }
    final h = stats.habits.where((x) => x.$4 > 0).toList()..sort((a, b) => (b.$2 / b.$4).compareTo(a.$2 / a.$4));
    if (h.isNotEmpty && h.first.$2 > 0 && StoreScope.of(context).moduleOn('habits')) lines.add(tx('En istikrarlı alışkanlık: ${h.first.$1.name} (${h.first.$2} kez).', 'Most consistent habit: ${h.first.$1.name} (${h.first.$2} times).'));
    if (stats.tasksDone > 0) lines.add(tx('${stats.tasksDone} görev tamamlandı.', '${stats.tasksDone} task${stats.tasksDone == 1 ? '' : 's'} done.'));
    final store = StoreScope.of(context);
    if (stats.gymMissed > 0 && store.moduleOn('gym')) lines.add(tx('${stats.gymMissed} antrenman günü kaçırıldı.', '${stats.gymMissed} workout day${stats.gymMissed == 1 ? '' : 's'} missed.'));
    for (final e in store.moduleOn('exams') ? stats.exams : const <Exam>[]) {
      lines.add(tx('${e.name}: ${fmtDate(e.date, pattern: 'd MMMM')} · hazırlık %${e.progress}.', '${e.name}: ${fmtDate(e.date, pattern: 'd MMMM')} · ${e.progress}% ready.'));
    }
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        h2(tx('Öne çıkanlar', 'Highlights')),
        const SizedBox(height: 12),
        if (lines.isEmpty) Text(tx('Bu $word için henüz yeterli kayıt yok.', 'Not enough records for this $word yet.'), style: t(15, color: C.muted)),
        for (final l in lines.take(6))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(padding: const EdgeInsets.only(top: 7), child: Container(width: 5, height: 5, decoration: const BoxDecoration(color: C.lift, shape: BoxShape.circle))),
              const SizedBox(width: 10),
              Expanded(child: Text(l, style: t(15, color: C.ink2, h: 1.4))),
            ]),
          ),
      ]),
    );
  }
}
