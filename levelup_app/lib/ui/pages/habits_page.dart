import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../theme.dart';
import '../forms.dart';
import '../widgets.dart';
import '../../i18n.dart';

const _freqs = [7, 5, 3, 1];
String _freqLabel(int f) => switch (f) {
  7 => tx('Her gün', 'Every day'),
  5 => tx('Hafta içi (5/7)', 'Weekdays (5/7)'),
  3 => tx('Haftada 3', '3 times a week'),
  1 => tx('Haftada 1', 'Once a week'),
  _ => tx('Haftada $f', '$f times a week'),
};

class HabitsPage extends StatelessWidget {
  const HabitsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final today = dateKey(DateTime.now());
    final doneToday = s.habits.where((h) => s.habitDone(h.id, today)).length;
    return PageFrame(
      title: tx('Alışkanlıklar', 'Habits'),
      subtitle: s.habits.isEmpty ? tx('Küçük, tekrar eden adımlar', 'Small steps, repeated') : tx('Bugün ${s.habits.length} alışkanlıktan $doneToday tanesi tamam', '$doneToday of ${s.habits.length} done today'),
      actions: [Btn(tx('Alışkanlık ekle', 'Add habit'), icon: Icons.add_rounded, onTap: () => editHabit(context, s))],
      children: [
        if (s.habits.isEmpty)
          EmptyState(text: tx('Henüz alışkanlık eklemedin. Her gün yapmak istediğin küçük bir şeyle başla.', "You haven't added a habit yet. Start with something small you want to do every day."), action: tx('İlkini ekle', 'Add the first one'), onTap: () => editHabit(context, s))
        else
          for (final h in s.habits) ...[_HabitCard(habit: h), const SizedBox(height: 14)],
      ],
    );
  }
}

void editHabit(BuildContext context, Store s, [Habit? h]) {
  final name = TextEditingController(text: h?.name ?? '');
  var color = h?.color ?? kSwatches.first;
  var freq = h?.freq ?? 7;
  if (!_freqs.contains(freq)) freq = 7;
  showFormDialog(
    context,
    title: h == null ? tx('Yeni alışkanlık', 'New habit') : tx('Alışkanlığı düzenle', 'Edit habit'),
    body: (set) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Field(label: tx('Ad', 'Name'), controller: name, hint: tx('Örn. 20 sayfa kitap', 'e.g. Read 20 pages'), autofocus: true),
        const SizedBox(height: 18),
        label(tx('Renk', 'Colour')),
        SwatchPicker(value: color, onChanged: (c) => set(() => color = c)),
        const SizedBox(height: 18),
        label(tx('Sıklık', 'How often')),
        Choice<int>(options: _freqs, value: freq, labelOf: _freqLabel, onChanged: (f) => set(() => freq = f)),
      ],
    ),
    onSave: () {
      final n = name.text.trim();
      if (n.isEmpty) return false;
      s.saveHabit(Habit(id: h?.id ?? newId(), name: n, color: color, freq: freq));
      return true;
    },
  );
}

class _HabitCard extends StatelessWidget {
  const _HabitCard({required this.habit});
  final Habit habit;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final h = habit;
    final color = Color(h.color);
    final today = dateKey(DateTime.now());
    final status = s.habitLogs[h.id]?[today];
    final streak = s.streak(h.id);
    final week = s.doneThisWeek(h.id);
    return Panel(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(h.name, style: t(20, w: 700), overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(_freqLabel(h.freq), style: t(14, color: C.muted)),
                const SizedBox(height: 18),
                Row(
                  children: [
                    _Stat(value: '$streak', label: tx('gün seri', 'day streak')),
                    const SizedBox(width: 28),
                    _Stat(value: '$week/${h.freq}', label: tx('bu hafta', 'this week')),
                  ],
                ),
                const SizedBox(height: 14),
                SizedBox(
                  width: 220,
                  child: Bar(value: week / h.freq, color: color),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    _DayBtn(label: tx('Yapıldı', 'Done'), icon: Icons.check_rounded, on: status == 'done', color: color, onTap: () => s.setHabitDay(h.id, today, 'done')),
                    const SizedBox(width: 8),
                    _DayBtn(
                      label: tx('Atlandı', 'Skipped'),
                      icon: Icons.close_rounded,
                      on: status == 'missed',
                      color: C.ink2,
                      onTap: () => s.setHabitDay(h.id, today, 'missed'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 20),
          _Heatmap(habitId: h.id, color: color),
          ItemMenu(
            onEdit: () => editHabit(context, s, h),
            onDelete: () async {
              if (await confirmDelete(context, '"${h.name}"')) s.deleteHabit(h.id);
            },
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});
  final String value, label;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(value, style: t(28, w: 750, ls: -0.6, tabular: true, h: 1.1)),
      Text(label, style: t(13, color: C.muted)),
    ],
  );
}

class _DayBtn extends StatelessWidget {
  const _DayBtn({required this.label, required this.icon, required this.on, required this.color, required this.onTap});
  final String label;
  final IconData icon;
  final bool on;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 38,
    child: TextButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 16, color: on ? Colors.white : C.ink2),
      label: Text(label, style: t(14, w: 650, color: on ? Colors.white : C.ink)),
      style: TextButton.styleFrom(
        backgroundColor: on ? color : C.surface,
        side: BorderSide(color: on ? color : C.line),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        padding: const EdgeInsets.symmetric(horizontal: 14),
      ),
    ),
  );
}

/// Son 8 haftanın ızgarası: sütunlar haftalar (Pzt üstte), sağ sütun bu hafta.
class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.habitId, required this.color});
  final String habitId;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final logs = s.habitLogs[habitId] ?? const {};
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final start = monday.subtract(const Duration(days: 7 * 7));
    const cell = 18.0, gap = 4.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(tx('Son 8 hafta', 'Last 8 weeks'), style: t(13, color: C.muted)),
        const SizedBox(height: 8),
        Row(
          children: [
            for (var w = 0; w < 8; w++)
              Padding(
                padding: EdgeInsets.only(left: w == 0 ? 0 : gap),
                child: Column(
                  children: [
                    for (var d = 0; d < 7; d++)
                      Builder(
                        builder: (_) {
                          final day = start.add(Duration(days: w * 7 + d));
                          final key = dateKey(day);
                          final st = logs[key];
                          final future = day.isAfter(today);
                          final isToday = day == today;
                          return Tooltip(
                            message:
                                '${fmtDate(key, pattern: 'd MMM EEE')}${st == 'done'
                                    ? tx(' · yapıldı', ' · done')
                                    : st == 'missed'
                                    ? tx(' · atlandı', ' · skipped')
                                    : ''}${future ? '' : tx(' · tıkla: değiştir', ' · click to change')}',
                            child: GestureDetector(
                              onTap: future
                                  ? null
                                  : () => s.setHabitDay(
                                      habitId,
                                      key,
                                      st == null
                                          ? 'done'
                                          : st == 'done'
                                          ? 'missed'
                                          : null,
                                    ),
                              child: MouseRegion(
                                cursor: future ? MouseCursor.defer : SystemMouseCursors.click,
                                child: Container(
                                  width: cell,
                                  height: cell,
                                  margin: EdgeInsets.only(top: d == 0 ? 0 : gap),
                                  decoration: BoxDecoration(
                                    color: future
                                        ? Colors.transparent
                                        : st == 'done'
                                        ? color
                                        : st == 'missed'
                                        ? C.tray
                                        : C.lineSoft,
                                    borderRadius: BorderRadius.circular(3),
                                    border: isToday
                                        ? Border.all(color: C.ink, width: 1.5)
                                        : future
                                        ? Border.all(color: C.lineSoft)
                                        : null,
                                  ),
                                  child: st == 'missed' ? const Icon(Icons.close_rounded, size: 11, color: C.muted) : null,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
