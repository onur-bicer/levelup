import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../theme.dart';
import '../forms.dart';
import '../widgets.dart';
import '../../i18n.dart';

class ExamsPage extends StatelessWidget {
  const ExamsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final today = dateKey(DateTime.now());
    final upcoming = s.exams.where((e) => e.date.compareTo(today) >= 0).toList()
      ..sort((a, b) => '${a.date}${a.timeStart ?? ''}'.compareTo('${b.date}${b.timeStart ?? ''}'));
    final past = s.exams.where((e) => e.date.compareTo(today) < 0).toList()..sort((a, b) => b.date.compareTo(a.date));

    // Tarihe göre grupla
    final groups = <String, List<Exam>>{};
    for (final e in upcoming) {
      groups.putIfAbsent(e.date, () => []).add(e);
    }

    return PageFrame(
      title: tx('Sınavlar', 'Exams'),
      subtitle: upcoming.isEmpty ? tx('Yaklaşan sınav yok', 'No exams coming up') : tx('Sıradaki: ${upcoming.first.name}, ${countdown(daysUntil(upcoming.first.date)).toLowerCase()}', 'Next: ${upcoming.first.name}, ${countdown(daysUntil(upcoming.first.date)).toLowerCase()}'),
      actions: [Btn(tx('Sınav ekle', 'Add exam'), icon: Icons.add_rounded, onTap: () => editExam(context, s))],
      children: [
        if (s.exams.isEmpty)
          EmptyState(text: tx('Henüz sınav eklemedin. Tarihini girersen geri sayım başlar.', "You haven't added an exam yet. Enter its date and the countdown starts."), action: tx('İlk sınavı ekle', 'Add your first exam'), onTap: () => editExam(context, s)),
        for (final entry in groups.entries) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 10, top: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
              Text(fmtDate(entry.key, pattern: 'd MMMM EEEE'), style: t(20, w: 700)),
              const SizedBox(width: 12),
              Text(countdown(daysUntil(entry.key)), style: t(15, w: 600, color: daysUntil(entry.key) <= 3 ? C.danger : C.lift)),
            ]),
          ),
          for (final e in entry.value) ...[_ExamCard(key: ValueKey(e.id), exam: e), const SizedBox(height: 14)],
          const SizedBox(height: 10),
        ],
        if (past.isNotEmpty) ...[
          const SizedBox(height: 8),
          h2(tx('Geçmiş sınavlar', 'Past exams'), color: C.ink2),
          const SizedBox(height: 12),
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
            child: Column(children: [
              for (final e in past)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(children: [
                    SizedBox(width: 130, child: Text(fmtDate(e.date, pattern: 'd MMM y'), style: t(14, color: C.muted, tabular: true))),
                    Expanded(child: Text(e.subject.isEmpty ? e.name : '${e.name} · ${e.subject}', style: t(15))),
                    Text(pct(e.progress), style: t(15, w: 650, tabular: true)),
                    ItemMenu(
                      onEdit: () => editExam(context, s, e),
                      onDelete: () async {
                        if (await confirmDelete(context, '"${e.name}"')) s.deleteExam(e.id);
                      },
                    ),
                  ]),
                ),
            ]),
          ),
        ],
      ],
    );
  }
}

void editExam(BuildContext context, Store s, [Exam? e]) {
  final name = TextEditingController(text: e?.name ?? '');
  final subject = TextEditingController(text: e?.subject ?? '');
  var date = e?.date ?? dateKey(DateTime.now().add(const Duration(days: 7)));
  String? ts = e?.timeStart, te = e?.timeEnd;
  showFormDialog(
    context,
    title: e == null ? tx('Yeni sınav', 'New exam') : tx('Sınavı düzenle', 'Edit exam'),
    body: (set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Field(label: tx('Sınav', 'Exam'), controller: name, hint: tx('Örn. Diferansiyel Denklemler vizesi', 'e.g. Linear Algebra midterm'), autofocus: true),
      const SizedBox(height: 16),
      Field(label: tx('Konu (isteğe bağlı)', 'Topic (optional)'), controller: subject, hint: tx('Örn. 1–4. bölümler', 'e.g. Chapters 1–4')),
      const SizedBox(height: 16),
      DateField(label: tx('Tarih', 'Date'), value: date, onChanged: (d) => set(() => date = d ?? date)),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: TimeField(label: tx('Başlangıç', 'Starts'), value: ts, onChanged: (v) => set(() => ts = v))),
        const SizedBox(width: 12),
        Expanded(child: TimeField(label: tx('Bitiş', 'Ends'), value: te, onChanged: (v) => set(() => te = v))),
      ]),
    ]),
    onSave: () {
      final n = name.text.trim();
      if (n.isEmpty) return false;
      if (e == null) {
        s.saveExam(Exam(id: newId(), name: n, subject: subject.text.trim(), date: date, timeStart: ts, timeEnd: te));
      } else {
        e
          ..name = n
          ..subject = subject.text.trim()
          ..date = date
          ..timeStart = ts
          ..timeEnd = te;
        s.saveExam(e);
      }
      return true;
    },
  );
}

class TimeField extends StatelessWidget {
  const TimeField({super.key, required this.label, required this.value, required this.onChanged});
  final String label;
  final String? value; // "HH:MM"
  final ValueChanged<String?> onChanged;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(label, style: t(14, w: 600, color: C.ink2))),
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () async {
            final p = value?.split(':');
            final init = p != null && p.length == 2 ? TimeOfDay(hour: int.tryParse(p[0]) ?? 9, minute: int.tryParse(p[1]) ?? 0) : const TimeOfDay(hour: 9, minute: 0);
            final r = await showTimePicker(
              context: context,
              initialTime: init,
              builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true), child: child!),
            );
            if (r != null) onChanged('${r.hour.toString().padLeft(2, '0')}:${r.minute.toString().padLeft(2, '0')}');
          },
          child: InputDecorator(
            decoration: inputDeco(),
            child: Row(children: [
              const Icon(Icons.schedule_rounded, size: 16, color: C.muted),
              const SizedBox(width: 10),
              Expanded(child: Text(value ?? tx('Saat', 'Time'), style: t(15, color: value == null ? C.muted : C.ink, tabular: true))),
              if (value != null)
                InkWell(onTap: () => onChanged(null), child: const Icon(Icons.close_rounded, size: 16, color: C.muted)),
            ]),
          ),
        ),
      ]);
}

class _ExamCard extends StatefulWidget {
  const _ExamCard({super.key, required this.exam});
  final Exam exam;
  @override
  State<_ExamCard> createState() => _ExamCardState();
}

class _ExamCardState extends State<_ExamCard> {
  double? _drag;
  final _note = TextEditingController();

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final e = widget.exam;
    final v = _drag ?? e.progress.toDouble();
    final focus = s.focusMinutesFor(e.id);
    final time = [e.timeStart, e.timeEnd].whereType<String>().join('–');
    final notes = e.studyNotes.reversed.take(3).toList();
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.name, style: t(20, w: 700)),
              const SizedBox(height: 2),
              Text(
                [if (e.subject.isNotEmpty) e.subject, if (time.isNotEmpty) time, if (focus > 0) tx('${fmtMinutes(focus)} odak uçuşu', '${fmtMinutes(focus)} of focus flights')].join(' · '),
                style: t(14, color: C.muted),
              ),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(pct(v.round()), style: t(30, w: 750, ls: -0.8, tabular: true, h: 1.1)),
            Text(tx('hazırlık', 'ready'), style: t(13, color: C.muted)),
          ]),
          ItemMenu(
            onEdit: () => editExam(context, s, e),
            onDelete: () async {
              if (await confirmDelete(context, '"${e.name}"')) s.deleteExam(e.id);
            },
          ),
        ]),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(activeTrackColor: C.lift, inactiveTrackColor: C.lineSoft, thumbColor: C.lift, overlayColor: C.liftTint, trackHeight: 6),
          child: Slider(
            value: v.clamp(0, 100),
            max: 100,
            onChanged: (x) => setState(() => _drag = x),
            onChangeEnd: (x) {
              e.progress = x.round();
              s.saveExam(e);
              setState(() => _drag = null);
            },
          ),
        ),
        if (notes.isNotEmpty) ...[
          const SizedBox(height: 4),
          for (final n in notes)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 74, child: Text(fmtDate(n.date, pattern: 'd MMM'), style: t(14, color: C.muted, tabular: true))),
                Expanded(child: Text(n.text, style: t(15, color: C.ink2))),
              ]),
            ),
        ],
        const SizedBox(height: 8),
        TextField(
          controller: _note,
          style: t(15),
          decoration: inputDeco(hint: tx('Çalışma notu ekle ve Enter’a bas', 'Add a study note and press Enter')),
          onSubmitted: (txt) {
            final x = txt.trim();
            if (x.isEmpty) return;
            s.addExamNote(e, x);
            _note.clear();
          },
        ),
      ]),
    );
  }
}
