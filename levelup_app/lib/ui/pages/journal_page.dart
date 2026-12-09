import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../theme.dart';
import '../forms.dart';
import '../widgets.dart';
import '../../i18n.dart';

class JournalPage extends StatefulWidget {
  const JournalPage({super.key});
  @override
  State<JournalPage> createState() => _JournalPageState();
}

class _JournalPageState extends State<JournalPage> {
  late String _day;
  int? _mood;
  final _text = TextEditingController();
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _day = dateKey(DateTime.now());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      _loaded = true;
      _load(StoreScope.of(context), _day);
    }
  }

  void _load(Store s, String day) {
    final e = s.journalFor(day);
    _day = day;
    _mood = e?.mood;
    _text.text = e?.text ?? '';
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final entries = s.journal.toList()..sort((a, b) => b.date.compareTo(a.date));
    final isToday = _day == dateKey(DateTime.now());
    return PageFrame(
      title: tx('Günlük', 'Journal'),
      subtitle: entries.isEmpty ? tx('Günün nasıl geçti?', 'How did your day go?') : tx('${entries.length} kayıt', '${entries.length} entr${entries.length == 1 ? 'y' : 'ies'}'),
      children: [
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(child: h2(isToday ? tx('Bugün nasıldı?', 'How was today?') : tx('${fmtDate(_day, pattern: 'd MMMM EEEE')} nasıldı?', 'How was ${fmtDate(_day, pattern: 'EEEE, d MMMM')}?'))),
              if (!isToday) TextButton(onPressed: () => setState(() => _load(s, dateKey(DateTime.now()))), child: Text(tx('Bugüne dön', 'Back to today'), style: t(14, w: 650, color: C.lift))),
            ]),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (var m = 1; m <= 5; m++)
                SizedBox(
                  height: 44,
                  child: TextButton(
                    onPressed: () => setState(() => _mood = m),
                    style: TextButton.styleFrom(
                      backgroundColor: _mood == m ? C.lift : C.surface,
                      side: BorderSide(color: _mood == m ? C.lift : C.line),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    child: Text('$m · ${moodName(m)}', style: t(15, w: 650, color: _mood == m ? Colors.white : C.ink)),
                  ),
                ),
            ]),
            const SizedBox(height: 14),
            TextField(controller: _text, minLines: 4, maxLines: 10, style: t(16, h: 1.5), decoration: inputDeco(hint: tx('Birkaç cümle yeter.', 'A couple of sentences is plenty.'))),
            const SizedBox(height: 14),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              Btn(tx('Kaydet', 'Save'), onTap: _mood == null
                  ? null
                  : () {
                      s.saveJournal(_day, _mood!, _text.text.trim());
                      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tx('Kaydedildi', 'Saved'), style: t(15, color: C.bg)), backgroundColor: C.ink, duration: const Duration(seconds: 2), behavior: SnackBarBehavior.floating, width: 220, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))));
                    }),
            ]),
          ]),
        ),
        const SizedBox(height: 16),
        Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            h2(tx('Son 30 gün', 'Last 30 days')),
            const SizedBox(height: 14),
            _MoodChart(store: s),
          ]),
        ),
        const SizedBox(height: 24),
        h2(tx('Kayıtlar', 'Entries')),
        const SizedBox(height: 12),
        if (entries.isEmpty) EmptyState(text: tx('Henüz yazı yok. İlkini yukarıdan yazabilirsin.', 'Nothing written yet. Start with the box above.')),
        for (final e in entries) ...[
          Panel(
            padding: const EdgeInsets.fromLTRB(22, 16, 10, 16),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                width: 120,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(fmtDate(e.date, pattern: 'd MMM y'), style: t(15, w: 650, tabular: true)),
                  Text(moodName(e.mood), style: t(14, color: C.lift, w: 600)),
                ]),
              ),
              Expanded(child: Text(e.text.isEmpty ? tx('Yalnızca ruh hali işaretlendi.', 'Only the mood was logged.') : e.text, style: t(15, h: 1.5, color: e.text.isEmpty ? C.muted : C.ink))),
              ItemMenu(
                onEdit: () => setState(() => _load(s, e.date)),
                onDelete: () async {
                  if (await confirmDelete(context, tx('${fmtDate(e.date, pattern: 'd MMM')} kaydı', 'the ${fmtDate(e.date, pattern: 'd MMM')} entry'))) {
                    s.deleteJournal(e.id);
                    if (e.date == _day) setState(() => _load(s, _day));
                  }
                },
              ),
            ]),
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

/// 30 günlük ruh hali: her gün bir sütun, boş günler soluk çizgi.
class _MoodChart extends StatelessWidget {
  const _MoodChart({required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = [for (var i = 29; i >= 0; i--) today.subtract(Duration(days: i))];
    const h = 120.0;
    return Column(children: [
      SizedBox(
        height: h,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (final d in days)
            Expanded(
              child: Builder(builder: (_) {
                final e = store.journalFor(dateKey(d));
                return Tooltip(
                  message: '${fmtDate(dateKey(d), pattern: 'd MMM')}${e == null ? '' : ' · ${moodName(e.mood)}'}',
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    height: e == null ? 3 : h * e.mood / 5,
                    decoration: BoxDecoration(
                      color: e == null ? C.lineSoft : e.mood >= 4 ? C.lift : e.mood == 3 ? const Color(0xFF8FA6FF) : C.amber,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                );
              }),
            ),
        ]),
      ),
      const SizedBox(height: 8),
      Row(children: [
        Text(fmtDate(dateKey(days.first), pattern: 'd MMM'), style: t(13, color: C.muted)),
        const Spacer(),
        Text(tx('bugün', 'today'), style: t(13, color: C.muted)),
      ]),
    ]);
  }
}
