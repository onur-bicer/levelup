import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../theme.dart';
import 'widgets.dart';
import '../i18n.dart';

/// Gündüz ekranlarının ortak çerçevesi: başlık + sağda eylemler + kaydırılabilir içerik.
class PageFrame extends StatelessWidget {
  PageFrame({super.key, required this.title, this.subtitle, this.actions = const [], required this.children});
  final String title;
  final String? subtitle;
  final List<Widget> actions;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(40, 36, 40, 40),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (subtitle != null) Text(subtitle!, style: t(15, color: C.muted)),
                Text(title, style: t(44, w: 750, ls: -1.3, h: 1.1)),
              ]),
            ),
            for (final a in actions) ...[const SizedBox(width: 12), a],
          ]),
          const SizedBox(height: 28),
          ...children,
        ]),
      );
}

class EmptyState extends StatelessWidget {
  EmptyState({super.key, required this.text, this.action, this.onTap});
  final String text;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Panel(
        child: Row(children: [
          Expanded(child: Text(text, style: t(16, color: C.ink2))),
          if (action != null) Btn(action!, kind: BtnKind.outline, height: 44, onTap: onTap),
        ]),
      );
}

Widget h2(String s, {Color color = C.ink}) => Text(s, style: t(20, w: 700, color: color));
Widget label(String s) => Padding(padding: EdgeInsets.only(bottom: 6), child: Text(s, style: t(14, w: 600, color: C.ink2)));

InputDecoration inputDeco({String? hint}) => InputDecoration(
      hintText: hint,
      hintStyle: t(15, color: C.muted),
      isDense: true,
      filled: true,
      fillColor: C.surface,
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: C.line)),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: C.line)),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: C.lift, width: 1.6)),
    );

class Field extends StatelessWidget {
  Field({super.key, required this.label, required this.controller, this.hint, this.maxLines = 1, this.autofocus = false, this.onSubmitted});
  final String label;
  final TextEditingController controller;
  final String? hint;
  final int maxLines;
  final bool autofocus;
  final ValueChanged<String>? onSubmitted;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(label, style: t(14, w: 600, color: C.ink2))),
        TextField(
          controller: controller,
          autofocus: autofocus,
          maxLines: maxLines,
          minLines: 1,
          style: t(15),
          onSubmitted: onSubmitted,
          decoration: inputDeco(hint: hint),
        ),
      ]);
}

/// Seçeneklerden biri: küçük düğme sırası.
class Choice<T> extends StatelessWidget {
  Choice({super.key, required this.options, required this.value, required this.onChanged, required this.labelOf});
  final List<T> options;
  final T value;
  final ValueChanged<T> onChanged;
  final String Function(T) labelOf;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: [
        for (final o in options)
          SizedBox(
            height: 40,
            child: TextButton(
              onPressed: () => onChanged(o),
              style: TextButton.styleFrom(
                backgroundColor: o == value ? C.ink : C.surface,
                side: BorderSide(color: o == value ? C.ink : C.line),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              child: Text(labelOf(o), style: t(14, w: 600, color: o == value ? C.bg : C.ink)),
            ),
          ),
      ]);
}

String fmtDate(String key, {String pattern = 'd MMMM y'}) => key.isEmpty ? '' : DateFormat(pattern, loc).format(parseDateKey(key));

/// Tarih alanı: tıklayınca takvim açılır. allowClear ile boş bırakılabilir.
class DateField extends StatelessWidget {
  DateField({super.key, required this.label, required this.value, required this.onChanged, this.allowClear = false});
  final String label;
  final String? value;
  final ValueChanged<String?> onChanged;
  final bool allowClear;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(label, style: t(14, w: 600, color: C.ink2))),
        Row(children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () async {
                final init = value == null || value!.isEmpty ? DateTime.now() : parseDateKey(value!);
                final d = await showDatePicker(context: context, initialDate: init, firstDate: DateTime(2020), lastDate: DateTime(2035), locale: Locale(loc));
                if (d != null) onChanged(dateKey(d));
              },
              child: InputDecorator(
                decoration: inputDeco(),
                child: Row(children: [
                  const Icon(Icons.calendar_today_outlined, size: 16, color: C.muted),
                  const SizedBox(width: 10),
                  Text(value == null || value!.isEmpty ? tx('Tarih seç', 'Pick a date') : fmtDate(value!), style: t(15, color: value == null ? C.muted : C.ink)),
                ]),
              ),
            ),
          ),
          if (allowClear && value != null)
            IconButton(tooltip: tx('Tarihi kaldır', 'Clear date'), onPressed: () => onChanged(null), icon: const Icon(Icons.close_rounded, size: 18, color: C.muted)),
        ]),
      ]);
}

/// Form penceresi. [body] her setState'te yeniden kurulur; [onSave] false dönerse pencere kapanmaz.
Future<void> showFormDialog(BuildContext context,
    {required String title, required Widget Function(StateSetter setState) body, required bool Function() onSave, String? saveLabel}) {
  return showDialog(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, setState) => Dialog(
        backgroundColor: C.bg,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, style: t(24, w: 750, ls: -0.5)),
              const SizedBox(height: 20),
              Flexible(child: SingleChildScrollView(child: body(setState))),
              const SizedBox(height: 24),
              Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                Btn(tx('Vazgeç', 'Cancel'), kind: BtnKind.outline, height: 44, onTap: () => Navigator.pop(c)),
                const SizedBox(width: 10),
                Btn(saveLabel ?? tx('Kaydet', 'Save'), height: 44, onTap: () {
                  if (onSave()) Navigator.pop(c);
                }),
              ]),
            ]),
          ),
        ),
      ),
    ),
  );
}

Future<bool> confirmDelete(BuildContext context, String what) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      backgroundColor: C.bg,
      title: Text(tx('$what silinsin mi?', 'Delete $what?'), style: t(20, w: 700)),
      content: Text(tx('Bu işlem geri alınamaz.', "This can't be undone."), style: t(15, color: C.ink2)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tx('Vazgeç', 'Cancel'), style: t(15, w: 650, color: C.ink))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(tx('Sil', 'Delete'), style: t(15, w: 650, color: C.danger))),
      ],
    ),
  );
  return ok == true;
}

/// Kartların sağ üstündeki "düzenle / sil" menüsü.
class ItemMenu extends StatelessWidget {
  const ItemMenu({super.key, required this.onEdit, required this.onDelete});
  final VoidCallback onEdit, onDelete;
  @override
  Widget build(BuildContext context) => PopupMenuButton<int>(
        tooltip: tx('Seçenekler', 'Options'),
        icon: const Icon(Icons.more_horiz_rounded, color: C.muted),
        color: C.surface,
        onSelected: (v) => v == 0 ? onEdit() : onDelete(),
        itemBuilder: (_) => [
          PopupMenuItem(value: 0, child: Text(tx('Düzenle', 'Edit'), style: t(15))),
          PopupMenuItem(value: 1, child: Text(tx('Sil', 'Delete'), style: t(15, color: C.danger))),
        ],
      );
}

/// Alışkanlık renkleri (mor yok).
const kSwatches = [0xFF2850F0, 0xFF2E9E5B, 0xFFF2A20C, 0xFFD9472B, 0xFF1F9AA8, 0xFFD6457A, 0xFF15171A, 0xFF7A8B2E];

class SwatchPicker extends StatelessWidget {
  const SwatchPicker({super.key, required this.value, required this.onChanged});
  final int value;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => Wrap(spacing: 10, children: [
        for (final c in kSwatches)
          Semantics(
            button: true,
            selected: c == value,
            label: tx('Renk', 'Colour'),
            child: InkWell(
              onTap: () => onChanged(c),
              customBorder: const CircleBorder(),
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Color(c),
                  shape: BoxShape.circle,
                  border: Border.all(color: c == value ? C.ink : Colors.transparent, width: 3, strokeAlign: BorderSide.strokeAlignOutside),
                ),
              ),
            ),
          ),
      ]);
}

int daysUntil(String key) {
  final n = DateTime.now();
  return parseDateKey(key).difference(DateTime(n.year, n.month, n.day)).inDays;
}

String countdown(int d) => d == 0 ? tx('Bugün', 'Today') : d == 1 ? tx('Yarın', 'Tomorrow') : d > 0 ? tx('$d gün kaldı', 'in $d days') : tx('${-d} gün önce', '${-d} days ago');

List<String> get kMoods => [tx('Kötü', 'Bad'), tx('İdare eder', 'Meh'), tx('Orta', 'Okay'), tx('İyi', 'Good'), tx('Harika', 'Great')];
String moodName(int m) => kMoods[(m - 1).clamp(0, 4)];
