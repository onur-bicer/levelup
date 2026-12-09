import 'package:file_selector/file_selector.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../theme.dart';
import '../shell.dart';
import '../widgets.dart';
import '../../i18n.dart';

Map<String, String> get _muscles => {
  'Push 1': tx('Göğüs, omuz, triceps', 'Chest, shoulders, triceps'),
  'Push 2': tx('Göğüs, omuz, triceps', 'Chest, shoulders, triceps'),
  'Pull 1': tx('Sırt, biceps', 'Back, biceps'),
  'Pull 2': tx('Sırt, biceps', 'Back, biceps'),
  'Leg': tx('Bacak, kalça', 'Legs, glutes'),
};

class TodayPage extends StatelessWidget {
  const TodayPage({super.key, required this.onGo});
  final ValueChanged<AppTab> onGo;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final now = DateTime.now();
    final day = dateKey(now);
    final dateLabel = toBeginningOfSentenceCase(DateFormat('EEEE, d MMMM', loc).format(now));

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(40, 36, 40, 36),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(dateLabel, style: t(15, color: C.muted)),
              Text(tx('Bugün', 'Today'), style: t(44, w: 750, ls: -1.3, h: 1.1)),
            ]),
          ),
          if (store.moduleOn(AppTab.focus.name))
            Btn(store.activeFlight != null ? tx('Uçuşa dön', 'Back to your flight') : tx('Odak uçuşu başlat', 'Start a focus flight'), icon: Icons.flight_takeoff_rounded, onTap: () => onGo(AppTab.focus)),
        ]),
        const SizedBox(height: 28),
        if (store.isEmpty) ...[const _ImportBanner(), const SizedBox(height: 24)],
        // İki satır, her satırda kartlar aynı boyda; üç sütunluk ortak ızgara, sağ sütun iki satırda aynı hizada.
        LayoutBuilder(builder: (context, c) {
          const gap = 24.0;
          // Ayarlar'da gizlenen bölümlerin kartları da çıkar; kalanlar satırı eşit paylaşır.
          bool on(AppTab t) => store.moduleOn(t.name);
          final focusCard = on(AppTab.report)
              ? TapCard(label: tx('Rapora git', 'Open report'), onTap: () => onGo(AppTab.report), child: _WeekFocusPanel(store: store))
              : _WeekFocusPanel(store: store);
          final narrow = c.maxWidth < 900;
          final top = <Widget>[
            if (on(AppTab.habits)) _HabitsPanel(store: store, day: day, onGo: onGo),
            if (on(AppTab.focus)) focusCard,
          ];
          final bottom = <Widget>[
            if (on(AppTab.exams)) TapCard(label: tx('Sınavlara git', 'Open exams'), onTap: () => onGo(AppTab.exams), child: _ExamPanel(store: store, onGo: onGo)),
            if (on(AppTab.gym)) narrow ? SizedBox(height: 230, child: _WorkoutPanel(store: store, onGo: onGo)) : _WorkoutPanel(store: store, onGo: onGo),
            if (on(AppTab.journal)) _MoodPanel(store: store, day: day, onGo: onGo),
          ];
          if (top.isEmpty && bottom.isEmpty) {
            return Text(tx('Bütün bölümler gizli. Ayarlar > Bölümler\'den istediğini açabilirsin.', 'All sections are hidden. Turn some back on in Settings > Sections.'), style: t(15, color: C.muted));
          }
          // Dar pencerede kartlar alt alta: üç sütuna sığmayan içerik taşmasın.
          if (narrow) {
            final cards = [...top, ...bottom];
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (var i = 0; i < cards.length; i++) ...[if (i > 0) const SizedBox(height: gap), cards[i]],
            ]);
          }
          final col = (c.maxWidth - gap * 2) / 3;
          Widget row(List<Widget> items, List<double> widths) => EqualRow(children: [
                for (var i = 0; i < items.length; i++) ...[if (i > 0) const SizedBox(width: gap), SizedBox(width: widths[i], child: items[i])],
              ]);
          // Üst satır üç sütunluk ızgarada 2 + 1; alt satır kaç kart varsa eşit böler (üçü de açıksa aynı ızgara).
          final topW = top.length == 2 ? [col * 2 + gap, col] : [c.maxWidth];
          final botW = List.filled(bottom.length, bottom.isEmpty ? 0.0 : (c.maxWidth - gap * (bottom.length - 1)) / bottom.length);
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (top.isNotEmpty) row(top, topW),
            if (top.isNotEmpty && bottom.isNotEmpty) const SizedBox(height: gap),
            if (bottom.isNotEmpty) row(bottom, botW),
          ]);
        }),
      ]),
    );
  }
}

Widget _h2(String s, {Color color = C.ink}) => Text(s, style: t(20, w: 700, color: color));

class _ImportBanner extends StatelessWidget {
  const _ImportBanner();

  Future<void> _pick(BuildContext context) async {
    final store = StoreScope.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final file = await openFile(acceptedTypeGroups: [XTypeGroup(label: tx('LevelUp yedeği', 'LevelUp backup'), extensions: ['json'])]);
    if (file == null) return;
    try {
      final counts = store.importLegacy(await file.readAsString());
      final summary = counts.entries.where((e) => e.value > 0).map((e) => '${e.value} ${e.key.toLowerCase()}').join(', ');
      messenger.showSnackBar(SnackBar(content: Text(tx('Aktarıldı: $summary', 'Imported: $summary'))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(tx('Bu dosya okunamadı. Eski uygulamadaki "Yedekle" ile alınan .json dosyasını seç.', 'Couldn\'t read this file. Pick the .json you saved with "Yedekle" in the old app.'))));
    }
  }

  @override
  Widget build(BuildContext context) => Panel(
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _h2(tx('Eski verilerini getir', 'Bring your old data')),
              const SizedBox(height: 4),
              Text(tx('Tarayıcıdaki LevelUp\'ta "Yedekle" ile aldığın .json dosyasını seç. Alışkanlıkların, sınavların ve günlüğün buraya taşınır.', 'Pick the .json you saved with "Yedekle" in the browser version of LevelUp. Your habits, exams and journal move over.'),
                  style: t(15, color: C.ink2)),
            ]),
          ),
          const SizedBox(width: 24),
          Btn(tx('Yedek dosyasını seç', 'Choose backup file'), kind: BtnKind.outline, onTap: () => _pick(context)),
        ]),
      );
}

class _HabitsPanel extends StatelessWidget {
  const _HabitsPanel({required this.store, required this.day, required this.onGo});
  final Store store;
  final String day;
  final ValueChanged<AppTab> onGo;

  @override
  Widget build(BuildContext context) {
    final habits = store.habits;
    final done = habits.where((h) => store.habitDone(h.id, day)).length;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          _h2(tx('Alışkanlıklar', 'Habits')),
          const Spacer(),
          if (habits.isNotEmpty) Text(tx('$done / ${habits.length} tamamlandı', '$done / ${habits.length} done'), style: t(14, color: C.muted)),
        ]),
        const SizedBox(height: 8),
        if (habits.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(children: [
              Expanded(child: Text(tx('Her gün işaretleyeceğin ilk alışkanlığı ekle.', "Add the first habit you'll tick off every day."), style: t(15, color: C.ink2))),
              Btn(tx('Alışkanlık ekle', 'Add habit'), kind: BtnKind.outline, height: 44, onTap: () => onGo(AppTab.habits)),
            ]),
          ),
        for (var i = 0; i < habits.length; i++)
          _HabitRow(store: store, habit: habits[i], day: day, last: i == habits.length - 1),
      ]),
    );
  }
}

class _HabitRow extends StatelessWidget {
  const _HabitRow({required this.store, required this.habit, required this.day, required this.last});
  final Store store;
  final Habit habit;
  final String day;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final checked = store.habitDone(habit.id, day);
    final daily = habit.freq >= 7;
    final right = daily ? tx('${store.streak(habit.id)} gün seri', '${store.streak(habit.id)}-day streak') : '${store.doneThisWeek(habit.id)} / ${habit.freq}';
    return InkWell(
      onTap: () => store.toggleHabit(habit.id, day),
      child: Container(
        height: 52,
        decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: C.lineSoft))),
        child: Row(children: [
          Checkbox(value: checked, onChanged: (_) => store.toggleHabit(habit.id, day)),
          const SizedBox(width: 4),
          Container(width: 8, height: 8, decoration: BoxDecoration(color: Color(habit.color), shape: BoxShape.circle)),
          const SizedBox(width: 10),
          Expanded(child: Text(habit.name, style: t(16, w: 600))),
          Text(daily ? tx('Her gün', 'Every day') : tx('Haftada ${habit.freq}', '${habit.freq}× a week'), style: t(14, color: C.muted)),
          SizedBox(width: 96, child: Text(right, textAlign: TextAlign.right, style: t(14, w: 650))),
        ]),
      ),
    );
  }
}

class _ExamPanel extends StatelessWidget {
  const _ExamPanel({required this.store, required this.onGo});
  final Store store;
  final ValueChanged<AppTab> onGo;
  @override
  Widget build(BuildContext context) {
    final e = store.nextExam;
    if (e == null) {
      return Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _h2(tx('Sıradaki sınav', 'Next exam')),
          const SizedBox(height: 8),
          Text(tx('Yaklaşan sınav yok. Takvime ekle, geri sayım burada başlasın.', 'No exams coming up. Add one and the countdown starts here.'), style: t(15, color: C.ink2)),
          const SizedBox(height: 16),
          Btn(tx('Sınav ekle', 'Add exam'), kind: BtnKind.outline, height: 44, onTap: () => onGo(AppTab.exams)),
        ]),
      );
    }
    final today = DateTime.now();
    final days = parseDateKey(e.date).difference(DateTime(today.year, today.month, today.day)).inDays;
    final when = DateFormat('d MMMM', loc).format(parseDateKey(e.date)) + (e.timeStart != null && e.timeStart!.isNotEmpty ? ', ${e.timeStart}' : '');
    final focus = store.focusMinutesFor(e.id);
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _h2(tx('Sıradaki sınav', 'Next exam')),
        const SizedBox(height: 10),
        Text(e.name, style: t(17, w: 600)),
        Text(when, style: t(14, color: C.muted)),
        const SizedBox(height: 14),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(days == 0 ? tx('Bugün', 'Today') : '$days', style: t(40, w: 750, ls: -1.2, h: 1)),
          const SizedBox(width: 8),
          if (days > 0) Text(tx('gün kaldı', 'days left'), style: t(15, color: C.muted)),
        ]),
        const SizedBox(height: 12),
        Bar(value: e.progress / 100),
        const SizedBox(height: 8),
        Text(tx('Hazırlık %${e.progress}${focus > 0 ? ', ${fmtMinutes(focus)} odak' : ''}', '${e.progress}% ready${focus > 0 ? ', ${fmtMinutes(focus)} of focus' : ''}'), style: t(13, color: C.muted)),
      ]),
    );
  }
}

class _WorkoutPanel extends StatelessWidget {
  const _WorkoutPanel({required this.store, required this.onGo});
  final Store store;
  final ValueChanged<AppTab> onGo;
  @override
  Widget build(BuildContext context) {
    final type = store.nextWorkoutType;
    final last = store.lastOfType(type);
    final lastLine = last == null
        ? tx('Bu programla henüz kayıt yok.', 'Nothing logged for this one yet.')
        : '${tx('Son', 'Last')}: ${last.notes.split('\n').first.isEmpty ? DateFormat('d MMMM', loc).format(parseDateKey(last.date)) : last.notes.split('\n').first}';
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _h2(tx('Antrenman', 'Workout')),
        const SizedBox(height: 10),
        Text(type, style: t(17, w: 600)),
        Text(_muscles[type] ?? '', style: t(14, color: C.muted)),
        const SizedBox(height: 8),
        Text(lastLine, style: t(14, color: C.ink2), maxLines: 2, overflow: TextOverflow.ellipsis),
        const Spacer(),
        const SizedBox(height: 16),
        Btn(tx('Antrenmanı kaydet', 'Log workout'), kind: BtnKind.outline, height: 44, expand: true, onTap: () => onGo(AppTab.gym)),
      ]),
    );
  }
}

class _WeekFocusPanel extends StatelessWidget {
  const _WeekFocusPanel({required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) {
    final week = store.weekFocus();
    final total = week.fold(0, (a, b) => a + b);
    final maxV = week.fold(1, (a, b) => a > b ? a : b);
    final todayIdx = DateTime.now().weekday - 1;
    final now = DateTime.now();
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    final weekFlights = store.flights.where((f) => !f.start.isBefore(monday)).toList();
    final doneFlights = weekFlights.where((f) => f.status == FlightStatus.done).toList();
    final longest = doneFlights.fold(0, (a, f) => f.actualMin > a ? f.actualMin : a);
    final days = [tx('Pzt', 'Mon'), tx('Sal', 'Tue'), tx('Çar', 'Wed'), tx('Per', 'Thu'), tx('Cum', 'Fri'), tx('Cmt', 'Sat'), tx('Paz', 'Sun')];
    return Panel(
      dark: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _h2(tx('Bu hafta odak', 'Focus this week'), color: C.bg),
        const SizedBox(height: 12),
        Text(total == 0 ? tx('0 dk', '0 min') : fmtMinutes(total), style: t(40, w: 750, ls: -1.2, h: 1, color: C.bg)),
        const SizedBox(height: 14),
        SizedBox(
          height: 56,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < 7; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: week[i] == 0 ? 0.08 : (week[i] / maxV).clamp(0.08, 1.0)),
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutCubic,
                  builder: (_, v, _) => FractionallySizedBox(
                    heightFactor: v,
                    child: DecoratedBox(
                      decoration: BoxDecoration(color: i == todayIdx ? C.lift : C.inkLine, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                ),
              ),
            ],
          ]),
        ),
        const SizedBox(height: 8),
        Row(children: [for (final d in days) Expanded(child: Text(d, textAlign: TextAlign.center, style: t(12, color: C.inkMuted)))]),
        const SizedBox(height: 12),
        Text(
          doneFlights.isEmpty ? tx('Bu hafta henüz uçuş yok.', 'No flights this week yet.') : tx('${doneFlights.length} uçuş, en uzunu ${fmtMinutes(longest)}', '${doneFlights.length} flight${doneFlights.length == 1 ? '' : 's'}, longest ${fmtMinutes(longest)}'),
          style: t(14, color: C.inkMuted),
        ),
      ]),
    );
  }
}

class _MoodPanel extends StatelessWidget {
  const _MoodPanel({required this.store, required this.day, required this.onGo});
  final Store store;
  final String day;
  final ValueChanged<AppTab> onGo;
  @override
  Widget build(BuildContext context) {
    final mood = store.journalFor(day)?.mood;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _h2(tx('Bugün nasıl geçti?', 'How was today?')),
        const SizedBox(height: 12),
        Row(children: [
          for (var m = 1; m <= 5; m++) ...[
            if (m > 1) const SizedBox(width: 6),
            Expanded(
              child: Semantics(
                button: true,
                selected: mood == m,
                label: tx('Ruh hali $m', 'Mood $m'),
                child: SizedBox(
                  height: 44,
                  child: TextButton(
                    onPressed: () => store.setMood(day, m),
                    style: TextButton.styleFrom(
                      backgroundColor: mood == m ? C.lift : C.surface,
                      side: BorderSide(color: mood == m ? C.lift : C.line),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: EdgeInsets.zero,
                    ),
                    child: Text('$m', style: t(15, w: 650, color: mood == m ? Colors.white : C.ink)),
                  ),
                ),
              ),
            ),
          ],
        ]),
        const SizedBox(height: 8),
        Row(children: [Text(tx('Kötü', 'Bad'), style: t(12, color: C.muted)), const Spacer(), Text(tx('Harika', 'Great'), style: t(12, color: C.muted))]),
        const SizedBox(height: 6),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => onGo(AppTab.journal),
            style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: const Size(0, 44)),
            child: Text(tx('Günlüğe not yaz', 'Write in your journal'), style: t(14, w: 600, color: C.lift)),
          ),
        ),
      ]),
    );
  }
}
