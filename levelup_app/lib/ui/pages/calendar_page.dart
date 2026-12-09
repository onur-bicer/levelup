import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../theme.dart';
import '../forms.dart';
import '../widgets.dart';
import '../../i18n.dart';

const _cExam = C.danger;
const _cGym = C.lift;
const _cNote = C.amber;
const _cJournal = Color(0xFF2E9E5B);

class CalendarPage extends StatefulWidget {
  const CalendarPage({super.key});
  @override
  State<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends State<CalendarPage> {
  late DateTime _month;
  late String _sel;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _month = DateTime(n.year, n.month);
    _sel = dateKey(n);
  }

  void _shift(int m) => setState(() => _month = DateTime(_month.year, _month.month + m));
  void _today() {
    final n = DateTime.now();
    setState(() {
      _month = DateTime(n.year, n.month);
      _sel = dateKey(n);
    });
  }

  @override
  Widget build(BuildContext context) {
    final monthName = DateFormat('MMMM y', loc).format(_month);
    return PageFrame(
      title: tx('Takvim', 'Calendar'),
      subtitle: monthName[0].toUpperCase() + monthName.substring(1),
      actions: [
        IconButton(tooltip: tx('Önceki ay', 'Previous month'), onPressed: () => _shift(-1), icon: const Icon(Icons.chevron_left_rounded, color: C.ink)),
        Btn(tx('Bugün', 'Today'), kind: BtnKind.outline, height: 44, onTap: _today),
        IconButton(tooltip: tx('Sonraki ay', 'Next month'), onPressed: () => _shift(1), icon: const Icon(Icons.chevron_right_rounded, color: C.ink)),
      ],
      children: [
        EqualRow(children: [
          Expanded(flex: 3, child: Panel(child: _MonthGrid(month: _month, selected: _sel, onPick: (k) => setState(() => _sel = k)))),
          const SizedBox(width: 16),
          SizedBox(width: 340, child: _DayPanel(key: ValueKey(_sel), day: _sel)),
        ]),
        const SizedBox(height: 14),
        Wrap(spacing: 18, children: [
          _Key(color: _cExam, text: tx('sınav', 'exam')),
          _Key(color: _cGym, text: tx('antrenman', 'workout')),
          _Key(color: _cNote, text: tx('not / görev', 'note / task')),
          _Key(color: _cJournal, text: tx('günlük', 'journal')),
        ]),
      ],
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.color, required this.text});
  final Color color;
  final String text;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Text(text, style: t(13, color: C.muted)),
      ]);
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({required this.month, required this.selected, required this.onPick});
  final DateTime month;
  final String selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final first = DateTime(month.year, month.month);
    final start = first.subtract(Duration(days: first.weekday - 1));
    final last = DateTime(month.year, month.month + 1, 0);
    final rows = ((last.difference(start).inDays + 1) / 7).ceil();
    final today = dateKey(DateTime.now());
    final examDays = {for (final e in s.exams) e.date};
    final gymDays = {for (final w in s.workouts) w.date};
    final noteDays = {for (final n in s.notes) n.date};
    final journalDays = {for (final j in s.journal) j.date};
    final wd = [tx('Pzt', 'Mon'), tx('Sal', 'Tue'), tx('Çar', 'Wed'), tx('Per', 'Thu'), tx('Cum', 'Fri'), tx('Cmt', 'Sat'), tx('Paz', 'Sun')];
    return Column(children: [
      Row(children: [
        for (final w in wd) Expanded(child: Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(w, textAlign: TextAlign.center, style: t(13, w: 600, color: C.muted)))),
      ]),
      for (var r = 0; r < rows; r++)
        Row(children: [
          for (var c = 0; c < 7; c++)
            Builder(builder: (_) {
              final day = start.add(Duration(days: r * 7 + c));
              final key = dateKey(day);
              final inMonth = day.month == month.month;
              final sel = key == selected;
              final isToday = key == today;
              final marks = [
                if (examDays.contains(key)) _cExam,
                if (gymDays.contains(key)) _cGym,
                if (noteDays.contains(key)) _cNote,
                if (journalDays.contains(key)) _cJournal,
              ];
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(3),
                  child: InkWell(
                    onTap: () => onPick(key),
                    borderRadius: BorderRadius.circular(8),
                    child: Container(
                      height: 64,
                      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                      decoration: BoxDecoration(
                        color: sel ? C.ink : inMonth ? C.bg : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        border: isToday && !sel ? Border.all(color: C.lift, width: 2) : null,
                      ),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('${day.day}',
                            style: t(15, w: isToday ? 750 : 550, tabular: true, color: sel ? C.bg : inMonth ? C.ink : C.muted.withValues(alpha: 0.6))),
                        const Spacer(),
                        Row(children: [
                          for (final m in marks)
                            Container(
                              width: 7,
                              height: 7,
                              margin: const EdgeInsets.only(right: 4),
                              decoration: BoxDecoration(color: m, shape: BoxShape.circle, border: sel ? Border.all(color: C.bg, width: 1) : null),
                            ),
                        ]),
                      ]),
                    ),
                  ),
                ),
              );
            }),
        ]),
    ]);
  }
}

class _DayPanel extends StatefulWidget {
  const _DayPanel({super.key, required this.day});
  final String day;
  @override
  State<_DayPanel> createState() => _DayPanelState();
}

class _DayPanelState extends State<_DayPanel> {
  final _text = TextEditingController();
  bool _task = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _add(Store s) {
    final x = _text.text.trim();
    if (x.isEmpty) return;
    s.addNote(widget.day, x, isTask: _task);
    _text.clear();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final day = widget.day;
    final exams = s.exams.where((e) => e.date == day).toList();
    final gym = s.workouts.where((w) => w.date == day).toList();
    final notes = s.notesFor(day);
    final j = s.journalFor(day);
    final isPast = day.compareTo(dateKey(DateTime.now())) <= 0;
    final title = fmtDate(day, pattern: 'd MMMM EEEE');

    Widget section(String name, List<Widget> rows) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const SizedBox(height: 16),
          Text(name, style: t(14, w: 650, color: C.muted)),
          const SizedBox(height: 6),
          ...rows,
        ]);

    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: t(22, w: 750, ls: -0.4)),
        Text(countdown(daysUntil(day)), style: t(14, color: C.muted)),
        if (exams.isNotEmpty)
          section(tx('Sınav', 'Exam'), [
            for (final e in exams)
              _Line(color: _cExam, text: e.name, trailing: [e.timeStart, e.timeEnd].whereType<String>().join('–')),
          ]),
        if (gym.isNotEmpty)
          section(tx('Antrenman', 'Workout'), [
            for (final w in gym) _Line(color: _cGym, text: w.type, trailing: w.duration == null ? '' : tx('${w.duration} dk', '${w.duration} min')),
          ]),
        if (isPast && s.habits.isNotEmpty)
          section(tx('Alışkanlıklar', 'Habits'), [
            for (final h in s.habits)
              Builder(builder: (_) {
                final st = s.habitLogs[h.id]?[day];
                return InkWell(
                  onTap: () => s.setHabitDay(h.id, day, 'done'),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(children: [
                      Icon(
                        st == 'done' ? Icons.check_circle_rounded : st == 'missed' ? Icons.cancel_outlined : Icons.radio_button_unchecked_rounded,
                        size: 18,
                        color: st == 'done' ? Color(h.color) : C.muted,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(h.name, style: t(15, color: st == 'missed' ? C.muted : C.ink))),
                    ]),
                  ),
                );
              }),
          ]),
        if (j != null)
          section(tx('Günlük', 'Journal'), [
            _Line(color: _cJournal, text: j.text.isEmpty ? tx('Ruh hali: ${kMoods[(j.mood - 1).clamp(0, 4)]}', 'Mood: ${kMoods[(j.mood - 1).clamp(0, 4)]}') : j.text, trailing: kMoods[(j.mood - 1).clamp(0, 4)]),
          ]),
        section(tx('Notlar ve görevler', 'Notes and tasks'), [
          if (notes.isEmpty) Text(tx('Bu gün için not yok.', 'No notes for this day.'), style: t(15, color: C.muted)),
          for (final n in notes)
            Row(children: [
              if (n.isTask)
                Checkbox(value: n.done, onChanged: (_) => s.toggleNote(n), visualDensity: VisualDensity.compact)
              else
                const Padding(padding: EdgeInsets.fromLTRB(8, 0, 14, 0), child: Icon(Icons.notes_rounded, size: 16, color: C.muted)),
              Expanded(
                child: Text(n.text,
                    style: t(15, color: n.done ? C.muted : C.ink).copyWith(decoration: n.done ? TextDecoration.lineThrough : null)),
              ),
              IconButton(tooltip: tx('Sil', 'Delete'), onPressed: () => s.deleteNote(n.id), icon: const Icon(Icons.close_rounded, size: 16, color: C.muted)),
            ]),
          const SizedBox(height: 10),
          TextField(
            controller: _text,
            style: t(15),
            decoration: inputDeco(hint: _task ? tx('Görev ekle', 'Add a task') : tx('Not ekle', 'Add a note')),
            onSubmitted: (_) => _add(s),
          ),
          const SizedBox(height: 8),
          Row(children: [
            Checkbox(value: _task, onChanged: (v) => setState(() => _task = v ?? false), visualDensity: VisualDensity.compact),
            Text(tx('Görev olarak ekle', 'Add as a task'), style: t(14, color: C.ink2)),
            const Spacer(),
            Btn(tx('Ekle', 'Add'), height: 38, onTap: () => _add(s)),
          ]),
        ]),
      ]),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.color, required this.text, this.trailing = ''});
  final Color color;
  final String text, trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 6), child: Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle))),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: t(15), maxLines: 3, overflow: TextOverflow.ellipsis)),
          if (trailing.isNotEmpty) Text(trailing, style: t(14, color: C.muted, tabular: true)),
        ]),
      );
}

