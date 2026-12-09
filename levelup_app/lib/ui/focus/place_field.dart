import 'package:material_ui/material_ui.dart';

import '../../theme.dart';
import '../map/geo.dart';
import '../../i18n.dart';

/// Gece temalı şehir arama kutusu. Yazdıkça dünya dizininden öneri getirir.
class PlaceField extends StatefulWidget {
  const PlaceField({super.key, required this.label, required this.geo, required this.value, required this.onPicked});
  final String label;
  final Geo geo;
  final String value;
  final ValueChanged<String> onPicked;
  @override
  State<PlaceField> createState() => _PlaceFieldState();
}

class _PlaceFieldState extends State<PlaceField> {
  late final _ctl = TextEditingController(text: placeName(widget.value));
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (_focus.hasFocus) {
        _ctl.selection = TextSelection(baseOffset: 0, extentOffset: _ctl.text.length);
      } else {
        _ctl.text = placeName(widget.value); // seçilmeden çıkılırsa eski değere dön
      }
    });
  }

  @override
  void didUpdateWidget(PlaceField old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && !_focus.hasFocus) _ctl.text = placeName(widget.value);
  }

  @override
  void dispose() {
    _ctl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const border = OutlineInputBorder(borderSide: BorderSide(color: Color(0xFF3A4A66), width: 1.5), borderRadius: BorderRadius.all(Radius.circular(8)));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(widget.label, style: t(13, w: 600, color: C.nightMuted)),
      const SizedBox(height: 6),
      RawAutocomplete<({String name, String country})>(
        textEditingController: _ctl,
        focusNode: _focus,
        displayStringForOption: (o) => placeName(o.name),
        optionsBuilder: (v) => v.text == placeName(widget.value) ? const [] : widget.geo.search(v.text),
        onSelected: (o) {
          widget.onPicked(o.name);
          _focus.unfocus();
        },
        fieldViewBuilder: (context, ctl, focus, submit) => TextField(
          controller: ctl,
          focusNode: focus,
          onSubmitted: (_) => submit(),
          style: t(16, w: 600, color: C.nightText),
          cursorColor: C.route,
          decoration: InputDecoration(
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            prefixIcon: const Icon(Icons.search_rounded, size: 18, color: C.nightMuted),
            prefixIconConstraints: const BoxConstraints(minWidth: 40),
            hintText: tx('Şehir ara', 'Search for a city'),
            hintStyle: t(15, color: C.nightMuted),
            enabledBorder: border,
            focusedBorder: border.copyWith(borderSide: const BorderSide(color: C.route, width: 1.5)),
          ),
        ),
        optionsViewBuilder: (context, onSelected, options) => Align(
          alignment: Alignment.topLeft,
          child: Container(
            width: 340,
            margin: const EdgeInsets.only(top: 6),
            constraints: const BoxConstraints(maxHeight: 360),
            decoration: BoxDecoration(color: C.nightPanel, borderRadius: BorderRadius.circular(8), border: Border.all(color: const Color(0xFF3A4A66))),
            child: Material(
              type: MaterialType.transparency,
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                shrinkWrap: true,
                children: [
                  for (final (i, o) in options.indexed)
                    Builder(builder: (context) {
                      final active = AutocompleteHighlightedOption.of(context) == i;
                      return InkWell(
                        onTap: () => onSelected(o),
                        child: Container(
                          color: active ? C.nightLine : null,
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Row(children: [
                            Expanded(child: Text(placeName(o.name), style: t(15, w: 600, color: C.nightText), overflow: TextOverflow.ellipsis)),
                            if (o.country.isNotEmpty) ...[
                              const SizedBox(width: 10),
                              Text(o.country, style: t(13, color: C.nightMuted)),
                            ],
                          ]),
                        ),
                      );
                    }),
                ],
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Uçuş sırasında Harita / Pencere geçişi.
class ViewToggle extends StatelessWidget {
  const ViewToggle({super.key, required this.window, required this.onChanged});
  final bool window;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(border: Border.all(color: const Color(0xFF3A4A66), width: 1.5), borderRadius: BorderRadius.circular(9)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (w, l, icon) in [(false, tx('Harita', 'Map'), Icons.map_outlined), (true, tx('Pencere', 'Window'), Icons.crop_portrait_rounded)])
            Semantics(
              selected: w == window,
              button: true,
              child: InkWell(
                onTap: () => onChanged(w),
                borderRadius: BorderRadius.circular(6),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(color: w == window ? C.nightText : Colors.transparent, borderRadius: BorderRadius.circular(6)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(icon, size: 16, color: w == window ? C.night : C.nightMuted),
                    const SizedBox(width: 6),
                    Text(l, style: t(14, w: 600, color: w == window ? C.night : C.nightText)),
                  ]),
                ),
              ),
            ),
        ]),
      );
}
