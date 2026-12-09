import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../theme.dart';
import '../forms.dart';
import '../widgets.dart';
import '../../i18n.dart';

const _types = [...kPpl, 'Full Body', 'Kardio'];
const _diffs = ['Kolay', 'Orta', 'Ağır', 'Çok Ağır'];

class GymPage extends StatelessWidget {
  const GymPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final today = dateKey(DateTime.now());
    final history = s.workouts.toList()..sort((a, b) => b.date.compareTo(a.date));
    final year = DateTime.now().year;
    final thisYear = s.workouts.where((w) => w.date.startsWith('$year')).length;
    final missedToday = s.gymMissed.contains(today);
    final next = s.nextWorkoutType;
    final nextLast = s.lastOfType(next);
    return PageFrame(
      title: tx('Spor', 'Gym'),
      subtitle: tx('$year içinde $thisYear antrenman', '$thisYear workout${thisYear == 1 ? '' : 's'} in $year'),
      actions: [
        Btn(missedToday ? tx('Kaçırıldı işaretini kaldır', 'Unmark missed day') : tx('Bugünü kaçırdım', 'I missed today'), kind: BtnKind.outline, onTap: () => s.toggleGymMissed(today)),
        Btn(tx('Antrenman kaydet', 'Log workout'), icon: Icons.add_rounded, onTap: () => editWorkout(context, s, type: next)),
      ],
      children: [
        EqualRow(children: [
          Expanded(
            flex: 2,
            child: Panel(
              dark: true,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(tx('Sıradaki', 'Up next'), style: t(14, w: 600, color: C.inkMuted)),
                const SizedBox(height: 4),
                Text(next, style: t(40, w: 750, ls: -1.2, color: C.bg, h: 1.1)),
                const SizedBox(height: 8),
                Text(nextLast == null ? tx('Bu günü henüz hiç yapmadın', "You haven't done this one yet") : tx('Son kez ${fmtDate(nextLast.date, pattern: 'd MMMM')}${nextLast.maxWeight != null ? ', en ağır ${_kg(nextLast.maxWeight!)}' : ''}', 'Last time ${fmtDate(nextLast.date, pattern: 'd MMMM')}${nextLast.maxWeight != null ? ', top weight ${_kg(nextLast.maxWeight!)}' : ''}'),
                    style: t(15, color: C.inkMuted)),
                const SizedBox(height: 18),
                Btn(tx('$next kaydet', 'Log $next'), kind: BtnKind.light, height: 44, onTap: () => editWorkout(context, s, type: next)),
              ]),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            flex: 3,
            child: Panel(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                h2(tx('PPL döngüsü', 'PPL rotation')),
                const SizedBox(height: 14),
                Row(children: [
                  for (final (i, p) in kPpl.indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(child: Builder(builder: (_) {
                      final l = s.lastOfType(p);
                      final isNext = p == next;
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: isNext ? C.liftTint : C.surface,
                          border: Border.all(color: isNext ? C.lift : C.line),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(p, style: t(16, w: 700, color: isNext ? C.liftDeep : C.ink)),
                          Text(l == null ? tx('hiç', 'never') : fmtDate(l.date, pattern: 'd MMM'), style: t(13, color: C.muted)),
                        ]),
                      );
                    })),
                  ],
                ]),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: 16),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: h2(tx('Yıl boyunca', 'This year'))),
              _Legend(color: C.lift, text: tx('antrenman', 'workout')),
              const SizedBox(width: 16),
              _Legend(color: C.danger.withValues(alpha: 0.55), text: tx('kaçırıldı', 'missed')),
            ]),
            const SizedBox(height: 14),
            _YearMap(year: year),
          ]),
        ),
        const SizedBox(height: 24),
        h2(tx('Geçmiş', 'History')),
        const SizedBox(height: 12),
        if (history.isEmpty)
          EmptyState(text: tx('Henüz antrenman kaydı yok. İlkini kaydettiğinde burada görünecek.', "No workouts logged yet. Your first one will show up here."))
        else
          for (final w in history.take(40)) ...[_WorkoutRow(w: w), const SizedBox(height: 10)],
      ],
    );
  }
}

String _kg(double v) => '${v == v.roundToDouble() ? v.round() : v.toStringAsFixed(1)} kg';

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text});
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) => Row(children: [
        Container(width: 12, height: 12, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 6),
        Text(text, style: t(13, color: C.muted)),
      ]);
}

class _YearMap extends StatelessWidget {
  const _YearMap({required this.year});
  final int year;
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final days = {for (final w in s.workouts) w.date: w.type};
    final jan1 = DateTime(year);
    final start = jan1.subtract(Duration(days: jan1.weekday - 1));
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    const weeks = 53;
    return LayoutBuilder(builder: (context, c) {
      final gap = 3.0;
      final cell = ((c.maxWidth - gap * (weeks - 1)) / weeks).clamp(6.0, 22.0);
      return Row(children: [
        for (var w = 0; w < weeks; w++)
          Padding(
            padding: EdgeInsets.only(left: w == 0 ? 0 : gap),
            child: Column(children: [
              for (var d = 0; d < 7; d++)
                Builder(builder: (_) {
                  final day = start.add(Duration(days: w * 7 + d));
                  final key = dateKey(day);
                  final inYear = day.year == year;
                  final color = !inYear
                      ? Colors.transparent
                      : days.containsKey(key)
                          ? C.lift
                          : s.gymMissed.contains(key)
                              ? C.danger.withValues(alpha: 0.55)
                              : day.isAfter(today)
                                  ? C.bg
                                  : C.lineSoft;
                  final box = Container(
                    width: cell,
                    height: cell,
                    margin: EdgeInsets.only(top: d == 0 ? 0 : gap),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(2),
                      border: day == today ? Border.all(color: C.ink, width: 1.5) : null,
                    ),
                  );
                  if (!inYear) return box;
                  final done = days[key];
                  final missed = s.gymMissed.contains(key);
                  // Antrenmansız geçmiş bir güne tıklamak "kaçırıldı" işaretini açar/kapatır.
                  final canMark = done == null && !day.isAfter(today);
                  return Tooltip(
                    message: '${fmtDate(key, pattern: 'd MMM EEE')}${done != null ? ' · ${dataLabel(done)}' : missed ? tx(' · kaçırıldı', ' · missed') : ''}'
                        '${canMark ? (missed ? tx(' · tıkla: işareti kaldır', ' · click to unmark') : tx(' · tıkla: kaçırıldı say', ' · click to mark as missed')) : ''}',
                    waitDuration: const Duration(milliseconds: 300),
                    child: canMark
                        ? MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(onTap: () => s.toggleGymMissed(key), child: box),
                          )
                        : box,
                  );
                }),
            ]),
          ),
      ]);
    });
  }
}

class _WorkoutRow extends StatelessWidget {
  const _WorkoutRow({required this.w});
  final Workout w;
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final meta = [
      if (w.duration != null) tx('${w.duration} dk', '${w.duration} min'),
      if (w.maxWeight != null) tx('en ağır ${_kg(w.maxWeight!)}', 'top weight ${_kg(w.maxWeight!)}'),
      if (w.difficulty.isNotEmpty) dataLabel(w.difficulty),
    ].join(' · ');
    return Panel(
      padding: const EdgeInsets.fromLTRB(22, 14, 10, 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
          width: 110,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(fmtDate(w.date, pattern: 'd MMM'), style: t(16, w: 650, tabular: true)),
            Text(fmtDate(w.date, pattern: 'EEEE'), style: t(13, color: C.muted)),
          ]),
        ),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(w.type, style: t(17, w: 700)),
            if (meta.isNotEmpty) Text(meta, style: t(14, color: C.muted)),
            if (w.notes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(w.notes, style: t(15, color: C.ink2))),
            if (w.sessionNotes.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(w.sessionNotes, style: t(14, color: C.muted))),
          ]),
        ),
        ItemMenu(
          onEdit: () => editWorkout(context, s, existing: w),
          onDelete: () async {
            if (await confirmDelete(context, tx('${fmtDate(w.date, pattern: 'd MMM')} antrenmanı', 'the ${fmtDate(w.date, pattern: 'd MMM')} workout'))) s.deleteWorkout(w.id);
          },
        ),
      ]),
    );
  }
}

void editWorkout(BuildContext context, Store s, {Workout? existing, String? type}) {
  final w = existing;
  var date = w?.date ?? dateKey(DateTime.now());
  var ty = w?.type ?? type ?? kPpl.first;
  if (!_types.contains(ty)) ty = _types.first;
  String? diff = _diffs.contains(w?.difficulty) ? w!.difficulty : null;
  final weight = TextEditingController(text: w?.maxWeight == null ? '' : _kg(w!.maxWeight!).replaceAll(' kg', ''));
  final dur = TextEditingController(text: w?.duration?.toString() ?? '');
  final ex = TextEditingController(text: w?.notes ?? '');
  final sess = TextEditingController(text: w?.sessionNotes ?? '');
  showFormDialog(
    context,
    title: w == null ? tx('Antrenman kaydet', 'Log workout') : tx('Antrenmanı düzenle', 'Edit workout'),
    body: (set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DateField(label: tx('Tarih', 'Date'), value: date, onChanged: (d) => set(() => date = d ?? date)),
      const SizedBox(height: 16),
      label(tx('Tür', 'Type')),
      Choice<String>(options: _types, value: ty, labelOf: dataLabel, onChanged: (x) => set(() => ty = x)),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: Field(label: tx('En ağır (kg)', 'Top weight (kg)'), controller: weight, hint: tx('Örn. 80', 'e.g. 80'))),
        const SizedBox(width: 12),
        Expanded(child: Field(label: tx('Süre (dk)', 'Duration (min)'), controller: dur, hint: tx('Örn. 60', 'e.g. 60'))),
      ]),
      const SizedBox(height: 16),
      Field(label: tx('Hareketler', 'Exercises'), controller: ex, hint: 'Bench 4×8, OHP 3×10…', maxLines: 4),
      const SizedBox(height: 16),
      Field(label: tx('Seans notu', 'Session note'), controller: sess, hint: tx('Nasıl geçti?', 'How did it go?'), maxLines: 3),
      const SizedBox(height: 16),
      label(tx('Zorluk', 'Difficulty')),
      Choice<String?>(options: [null, ..._diffs], value: diff, labelOf: (x) => x == null ? tx('Belirtme', 'Skip') : dataLabel(x), onChanged: (x) => set(() => diff = x)),
    ]),
    onSave: () {
      final kg = double.tryParse(weight.text.trim().replaceAll(',', '.'));
      final mins = int.tryParse(dur.text.trim());
      s.saveWorkout(Workout(
        id: w?.id ?? newId(),
        date: date,
        type: ty,
        notes: ex.text.trim(),
        sessionNotes: sess.text.trim(),
        difficulty: diff ?? '',
        duration: mins,
        maxWeight: kg,
      ));
      return true;
    },
  );
}
