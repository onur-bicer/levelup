import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../theme.dart';
import '../forms.dart';
import '../widgets.dart';
import '../../i18n.dart';

const kGoalCats = ['Eğitim', 'Kariyer', 'Sağlık', 'Kişisel', 'Proje', 'Fitness'];

class GoalsPage extends StatelessWidget {
  const GoalsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final active = s.goals.where((g) => g.value < 100).toList()
      ..sort((a, b) => (a.deadline ?? '9999').compareTo(b.deadline ?? '9999'));
    final done = s.goals.where((g) => g.value >= 100).toList();
    return PageFrame(
      title: tx('Hedefler', 'Goals'),
      subtitle: s.goals.isEmpty ? tx('Uzun soluklu işler', 'Things that take a while') : tx('${active.length} sürüyor, ${done.length} tamamlandı', '${active.length} in progress, ${done.length} done'),
      actions: [Btn(tx('Hedef ekle', 'Add goal'), icon: Icons.add_rounded, onTap: () => editGoal(context, s))],
      children: [
        if (s.goals.isEmpty)
          EmptyState(text: tx('Henüz hedef yok. Bir son tarih koy, ilerledikçe yüzdeyi güncelle.', 'No goals yet. Set a deadline and move the percentage as you go.'), action: tx('İlk hedefi ekle', 'Add your first goal'), onTap: () => editGoal(context, s))
        else ...[
          for (final g in active) ...[_GoalCard(key: ValueKey(g.id), goal: g), const SizedBox(height: 14)],
          if (done.isNotEmpty) ...[
            const SizedBox(height: 18),
            h2(tx('Tamamlananlar', 'Done')),
            const SizedBox(height: 12),
            for (final g in done) ...[_GoalCard(key: ValueKey(g.id), goal: g), const SizedBox(height: 14)],
          ],
        ],
      ],
    );
  }
}

void editGoal(BuildContext context, Store s, [Goal? g]) {
  final name = TextEditingController(text: g?.name ?? '');
  var cat = g == null || !kGoalCats.contains(g.category) ? kGoalCats.first : g.category;
  String? deadline = g?.deadline;
  showFormDialog(
    context,
    title: g == null ? tx('Yeni hedef', 'New goal') : tx('Hedefi düzenle', 'Edit goal'),
    body: (set) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Field(label: tx('Hedef', 'Goal'), controller: name, hint: tx('Örn. B2 İngilizce', 'e.g. Run a half marathon'), autofocus: true),
      const SizedBox(height: 18),
      label(tx('Kategori', 'Category')),
      Choice<String>(options: kGoalCats, value: cat, labelOf: dataLabel, onChanged: (c) => set(() => cat = c)),
      const SizedBox(height: 18),
      DateField(label: tx('Son tarih (isteğe bağlı)', 'Deadline (optional)'), value: deadline, allowClear: true, onChanged: (d) => set(() => deadline = d)),
    ]),
    onSave: () {
      final n = name.text.trim();
      if (n.isEmpty) return false;
      s.saveGoal(Goal(id: g?.id ?? newId(), name: n, category: cat, value: g?.value ?? 0, deadline: deadline));
      return true;
    },
  );
}

class _GoalCard extends StatefulWidget {
  const _GoalCard({super.key, required this.goal});
  final Goal goal;
  @override
  State<_GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends State<_GoalCard> {
  double? _drag; // sürüklerken yerel değer; bırakınca kaydedilir

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final g = widget.goal;
    final v = _drag ?? g.value.toDouble();
    final dl = g.deadline;
    final left = dl == null ? null : daysUntil(dl);
    final late = left != null && left < 0 && g.value < 100;
    return Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (g.category.isNotEmpty) Text(dataLabel(g.category), style: t(14, w: 600, color: C.lift)),
              Text(g.name, style: t(20, w: 700)),
              if (dl != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('${fmtDate(dl)} · ${countdown(left!)}', style: t(14, color: late ? C.danger : C.muted)),
                ),
            ]),
          ),
          Text(pct(v.round()), style: t(32, w: 750, ls: -0.8, tabular: true, color: v >= 100 ? C.lift : C.ink)),
          const SizedBox(width: 4),
          ItemMenu(
            onEdit: () => editGoal(context, s, g),
            onDelete: () async {
              if (await confirmDelete(context, '"${g.name}"')) s.deleteGoal(g.id);
            },
          ),
        ]),
        const SizedBox(height: 6),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            activeTrackColor: C.lift,
            inactiveTrackColor: C.lineSoft,
            thumbColor: C.lift,
            overlayColor: C.liftTint,
            trackHeight: 6,
          ),
          child: Slider(
            value: v.clamp(0, 100),
            max: 100,
            onChanged: (x) => setState(() => _drag = x),
            onChangeEnd: (x) {
              g.value = x.round();
              s.saveGoal(g);
              setState(() => _drag = null);
            },
          ),
        ),
      ]),
    );
  }
}
