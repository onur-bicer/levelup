import 'dart:async';

import 'package:intl/intl.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../../data/store.dart';
import '../../services/app_services.dart';
import '../../theme.dart';
import '../../tr.dart';
import '../map/flight_map.dart';
import '../focus/boarding.dart';
import '../focus/place_field.dart';
import '../focus/ticket.dart';
import '../map/geo.dart';
import '../shell.dart';
import '../widgets.dart';
import '../../i18n.dart';

const _durations = [25, 45, 60, 90, 120];

class FocusPage extends StatefulWidget {
  const FocusPage({super.key, required this.onGo});
  final ValueChanged<AppTab> onGo;
  @override
  State<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<FocusPage> {
  Timer? _tick;

  // Plan
  int _minutes = 45;
  String? _dest;
  bool _custom = false; // varış aramayla seçildi: süre mesafeden hesaplanır
  String? _examId;
  bool _boarding = false; // biniş kartı ekranı
  bool _stubs = false; // bilet arşivi

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _onTick() {
    if (!mounted) return;
    final store = StoreScope.of(context);
    final f = store.activeFlight;
    if (f == null) return;
    if (!f.paused && f.progress() >= 1) {
      AppServices.instance.checkLanding();
    } else {
      setState(() {});
    }
  }

  List<String> _candidates(Geo geo, String from, int minutes) {
    final a = geo.at(from);
    final all = [
      for (final e in geo.featured.entries)
        if (e.key != from) (name: e.key, min: flightMinutes(a, e.value)),
    ]..sort((x, y) => (x.min - minutes).abs().compareTo((y.min - minutes).abs()));
    return all.take(6).map((e) => e.name).toList();
  }

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    return ColoredBox(
      color: C.night,
      child: FutureBuilder<Geo>(
        future: Geo.load(),
        builder: (context, snap) {
          final geo = snap.data;
          if (geo == null) return const SizedBox.expand();
          final f = store.activeFlight;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: f != null
                    ? _InFlight(geo: geo, flight: f, store: store, onGo: widget.onGo)
                    : store.justLanded != null
                    ? _Landed(geo: geo, flight: store.justLanded!, onNext: store.clearLanded, onGo: widget.onGo)
                    : _stubs
                    ? StubGallery(geo: geo, flights: store.flights, onClose: () => setState(() => _stubs = false))
                    : _plan(geo, store),
              ),
              _Logbook(store: store, activeExam: f?.examId, onStubs: f == null ? () => setState(() => _stubs = true) : null),
            ],
          );
        },
      ),
    );
  }

  Widget _plan(Geo geo, Store store) {
    final from = geo.cities.containsKey(store.location) ? store.location : 'İstanbul';
    final cands = _candidates(geo, from, _minutes);
    final dest = (_dest != null && _dest != from && geo.cities.containsKey(_dest)) ? _dest! : cands.first;
    final custom = _custom && _dest == dest;
    final minutes = custom ? flightMinutes(geo.at(from), geo.at(dest)) : _minutes;
    final upcoming = store.exams.where((e) => e.date.compareTo(dateKey(DateTime.now())) >= 0).toList()..sort((a, b) => a.date.compareTo(b.date));
    final exam = _examId == null ? null : upcoming.where((e) => e.id == _examId).firstOrNull;

    if (_boarding) {
      return BoardingStage(
        geo: geo,
        from: from,
        to: dest,
        minutes: minutes,
        examName: exam?.name,
        onBack: () => setState(() => _boarding = false),
        onBoarded: () {
          store.startFlight(to: dest, minutes: minutes, examId: exam?.id);
          AppServices.instance.chime(); // "boarding completed"
          setState(() => _boarding = false);
        },
      );
    }

    final km = NumberFormat.decimalPattern(loc).format(distanceKm(geo.at(from), geo.at(dest)).round());
    final map = ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: FlightMap(geo: geo, from: from, to: dest, candidates: custom ? const [] : cands),
    );
    // Dar pencerede alanlar esner, satırlar alta kayar; alçak pencerede harita ezilmesin diye sayfa kayar.
    return LayoutBuilder(
      builder: (context, c) {
        final pad = c.maxWidth < 640 ? 24.0 : 44.0;
        final tall = c.maxHeight >= 760;
        final children = <Widget>[
          Text(tx('Odak uçuşu', 'Focus flight'), style: t(c.maxWidth < 640 ? 34 : 44, w: 750, ls: -1.3, h: 1.1, color: C.nightText)),
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: PlaceField(
                    label: tx('Kalkış', 'From'),
                    geo: geo,
                    value: from,
                    onPicked: (p) => setState(() {
                      store.setLocation(p);
                      if (!_custom) _dest = null;
                    }),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                child: Transform.rotate(angle: 1.5708, child: const Icon(Icons.flight_rounded, color: C.nightMuted, size: 20)),
              ),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 280),
                  child: PlaceField(
                    label: tx('Varış', 'To'),
                    geo: geo,
                    value: dest,
                    onPicked: (p) => setState(() {
                      if (p == from) return;
                      _dest = p;
                      _custom = true;
                    }),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text('$km km · ${fmtMinutes(minutes)}${custom ? tx(', mesafeye göre', ', based on distance') : ''}', style: t(14, color: C.nightMuted, tabular: true)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(tx('Süre', 'Length'), style: t(15, w: 600, color: C.nightMuted)),
              ),
              for (final m in _durations)
                _Chip(
                  label: tx('$m dk', '$m min'),
                  selected: !custom && m == _minutes,
                  onTap: () => setState(() {
                    _minutes = m;
                    _dest = null;
                    _custom = false;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (tall) Expanded(child: map) else SizedBox(height: 280, child: map),
          const SizedBox(height: 16),
          Text(custom ? tx('Bu süreye uygun öneriler', 'Suggestions for this length') : tx('Bu süreye uygun varış noktaları', 'Destinations that fit this length'), style: t(15, w: 600, color: C.nightMuted)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in cands)
                _Chip(
                  label: tx('$c, ${distanceKm(geo.at(from), geo.at(c)).round()} km', '${placeName(c)}, ${distanceKm(geo.at(from), geo.at(c)).round()} km'),
                  selected: !custom && c == dest,
                  onTap: () => setState(() {
                    _dest = c;
                    _custom = false;
                  }),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 16,
            runSpacing: 12,
            children: [
              if (upcoming.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(tx('Bağla', 'Link'), style: t(15, w: 600, color: C.nightMuted)),
                    const SizedBox(width: 12),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: (c.maxWidth - pad * 2 - 60).clamp(160.0, 320.0)),
                      child: _ExamPicker(exams: upcoming, value: exam?.id, onChanged: (v) => setState(() => _examId = v)),
                    ),
                  ],
                ),
              Btn(tx('Biniş kartını al', 'Get boarding pass'), kind: BtnKind.light, height: 52, icon: Icons.confirmation_number_outlined, onTap: () => setState(() => _boarding = true)),
            ],
          ),
        ];
        final body = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
        final padding = EdgeInsets.fromLTRB(pad, 36, pad, 36);
        return tall ? Padding(padding: padding, child: body) : SingleChildScrollView(padding: padding, child: body);
      },
    );
  }
}

class _InFlight extends StatelessWidget {
  const _InFlight({required this.geo, required this.flight, required this.store, required this.onGo});
  final Geo geo;
  final ActiveFlight flight;
  final Store store;
  final ValueChanged<AppTab> onGo;

  Future<void> _end(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: C.nightPanel,
        title: Text(tx('Uçuş yarıda kalsın mı?', 'Abandon this flight?'), style: t(20, w: 700, color: C.nightText)),
        content: Text(tx('Henüz inmedin. Yarıda kalan uçuş deftere yazılır ama XP kazandırmaz.', "You haven't landed yet. An abandoned flight goes in the log but doesn't earn XP."), style: t(15, color: C.nightMuted)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(tx('Uçmaya devam', 'Keep flying'), style: t(15, w: 650, color: C.route)),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(tx('Yarıda bırak', 'Abandon'), style: t(15, w: 650, color: C.warn)),
          ),
        ],
      ),
    );
    if (ok == true) store.endFlight();
  }

  @override
  Widget build(BuildContext context) {
    final remaining = flight.planned - flight.elapsed();
    final h = remaining.inHours, m = remaining.inMinutes % 60, s = remaining.inSeconds % 60;
    final clock = h > 0
        ? '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
        : '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
    final exam = flight.examId == null ? null : store.exams.where((e) => e.id == flight.examId).firstOrNull;
    final window = store.setting('focusView') == 'window';
    final a = geo.cities[flight.from], b = geo.cities[flight.to];
    final kmLeft = a == null || b == null ? null : (distanceKm(a, b) * (1 - flight.progress())).round();
    return Padding(
      padding: const EdgeInsets.fromLTRB(44, 36, 44, 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              TextButton.icon(
                onPressed: () => onGo(AppTab.today),
                icon: const Icon(Icons.chevron_left_rounded, color: C.nightMuted),
                label: Text(tx('Bugün', 'Today'), style: t(15, w: 600, color: C.nightMuted)),
                style: TextButton.styleFrom(minimumSize: const Size(0, 44)),
              ),
              const Spacer(),
              if (exam != null) ...[Text(tx('Bağlı: ${exam.name}', 'Linked: ${exam.name}'), style: t(14, color: C.nightMuted)), const SizedBox(width: 20)],
              _CabinNoise(store: store),
              const SizedBox(width: 12),
              ViewToggle(window: window, onChanged: (w) => store.setSetting('focusView', w ? 'window' : 'map')),
            ],
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              child: window
                  ? WindowView(key: const ValueKey('w'), progress: flight.progress())
                  : FlightMap(key: const ValueKey('m'), geo: geo, from: flight.from, to: flight.to, progress: flight.progress(), flying: true),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(flight.paused ? tx('Duraklatıldı', 'Paused') : tx('${dative(flight.to)} inişe kalan', 'Time to landing in ${placeName(flight.to)}'), style: t(16, color: flight.paused ? C.gold : C.nightMuted)),
                    Text(clock, style: t(112, w: 700, ls: -4.5, h: 1, color: C.nightText, tabular: true)),
                    const SizedBox(height: 8),
                    Text(
                      tx('${flightNo(flight.from, flight.to)} · ${flight.plannedMin} dakikalık uçuş, ${DateFormat('HH:mm').format(flight.startedAt)} kalktı', '${flightNo(flight.from, flight.to)} · ${flight.plannedMin}-minute flight, took off at ${DateFormat('HH:mm').format(flight.startedAt)}') +
                          '${kmLeft == null ? '' : tx(' · ${NumberFormat.decimalPattern(loc).format(kmLeft)} km kaldı', ' · ${NumberFormat.decimalPattern(loc).format(kmLeft)} km to go')}',
                      style: t(15, color: C.nightMuted),
                    ),
                  ],
                ),
              ),
              Btn(flight.paused ? tx('Devam et', 'Resume') : tx('Duraklat', 'Pause'), kind: BtnKind.ghostNight, height: 52, onTap: store.togglePause),
              const SizedBox(width: 12),
              Btn(tx('Uçuşu bitir', 'End flight'), kind: BtnKind.light, height: 52, onTap: () => _end(context)),
            ],
          ),
          const SizedBox(height: 28),
          Bar(value: flight.progress(), color: C.route, track: C.nightLine, height: 4),
        ],
      ),
    );
  }
}

class _Landed extends StatelessWidget {
  const _Landed({required this.geo, required this.flight, required this.onNext, required this.onGo});
  final Geo geo;
  final Flight flight;
  final VoidCallback onNext;
  final ValueChanged<AppTab> onGo;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(44, 36, 44, 36),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(tx('İniş yapıldı', 'Landed'), style: t(16, color: C.nightMuted)),
        Text(youAreIn(flight.to), style: t(44, w: 750, ls: -1.3, h: 1.1, color: C.nightText)),
        Expanded(
          child: FlightMap(geo: geo, from: flight.from, to: flight.to, progress: 1),
        ),
        Row(
          children: [
            Text('+${flight.actualMin} XP', style: t(40, w: 750, ls: -1.2, color: C.gold)),
            const SizedBox(width: 16),
            Text(tx('${flight.actualMin} dakika odaklandın', 'You focused for ${flight.actualMin} minutes'), style: t(16, color: C.nightMuted)),
            const Spacer(),
            Btn(tx('Bugün\'e dön', 'Back to Today'), kind: BtnKind.ghostNight, height: 52, onTap: () => onGo(AppTab.today)),
            const SizedBox(width: 12),
            Btn(tx('Yeni uçuş planla', 'Plan a new flight'), kind: BtnKind.light, height: 52, onTap: onNext),
          ],
        ),
      ],
    ),
  );
}

class _Logbook extends StatelessWidget {
  const _Logbook({required this.store, this.activeExam, this.onStubs});
  final Store store;
  final String? activeExam;
  final VoidCallback? onStubs;

  @override
  Widget build(BuildContext context) {
    final done = store.flights.where((f) => f.status == FlightStatus.done).toList();
    final totalMin = done.fold(0, (s, f) => s + f.actualMin);
    final f = store.activeFlight;
    return Container(
      width: 320,
      padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
      decoration: const BoxDecoration(
        color: C.nightPanel,
        border: Border(left: BorderSide(color: C.nightLine)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(tx('Uçuş defteri', 'Flight log'), style: t(20, w: 700, color: C.nightText)),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: _Stat(value: totalMin >= 60 ? tx('${totalMin ~/ 60} sa', '${totalMin ~/ 60} h') : tx('$totalMin dk', '$totalMin min'), label: tx('Toplam odak', 'Total focus')),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Stat(value: '${done.length}', label: tx('Tamamlanan uçuş', 'Flights completed')),
              ),
            ],
          ),
          const SizedBox(height: 26),
          Row(
            children: [
              Expanded(
                child: Text(tx('Son uçuşlar', 'Recent flights'), style: t(15, w: 650, color: C.nightMuted)),
              ),
              if (onStubs != null)
                TextButton(
                  onPressed: onStubs,
                  style: TextButton.styleFrom(minimumSize: const Size(0, 36)),
                  child: Text(tx('Bilet arşivi', 'Ticket archive'), style: t(14, w: 650, color: C.route)),
                ),
            ],
          ),
          const SizedBox(height: 4),
          if (store.flights.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(tx('İlk uçuşun buraya yazılacak. 25 dakikayla başlamak iyi bir fikir.', 'Your first flight will show up here. 25 minutes is a good place to start.'), style: t(14, color: C.nightMuted)),
            ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final fl in store.flights.take(12))
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: const BoxDecoration(
                      border: Border(bottom: BorderSide(color: C.nightLine)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            tx('${fl.from} → ${fl.to}', '${placeName(fl.from)} → ${placeName(fl.to)}'),
                            style: t(15, color: C.nightText),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Text(
                          fl.status == FlightStatus.done ? tx('${fl.actualMin} dk', '${fl.actualMin} min') : tx('Yarıda bırakıldı', 'Abandoned'),
                          style: t(14, color: fl.status == FlightStatus.done ? C.nightMuted : C.warn),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          if (f != null)
            Container(
              margin: const EdgeInsets.only(top: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: C.nightLine, borderRadius: BorderRadius.circular(8)),
              child: Text.rich(
                TextSpan(
                  style: t(14, color: const Color(0xFFD5DBE4)),
                  children: [
                    TextSpan(text: tx('Bu uçuş bitince ', 'Finish this flight and you earn ')),
                    TextSpan(
                      text: '+${f.plannedMin} XP',
                      style: t(14, w: 700, color: C.gold),
                    ),
                    TextSpan(text: activeExam != null ? tx(' ve bağlı sınavın hazırlığına ${f.plannedMin} dk eklenir.', ', and ${f.plannedMin} min goes to the linked exam.') : tx(' kazanırsın.', '.')),
                  ],
                ),
              ),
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
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      border: Border.all(color: C.nightLine),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(value, style: t(26, w: 700, h: 1.1, color: C.nightText)),
        const SizedBox(height: 2),
        Text(label, style: t(13, color: C.nightMuted)),
      ],
    ),
  );
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: const Duration(milliseconds: 160),
    height: 40,
    decoration: BoxDecoration(
      color: selected ? C.nightText : Colors.transparent,
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: selected ? C.nightText : const Color(0xFF3A4A66), width: 1.5),
    ),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: Center(
          widthFactor: 1,
          child: Text(label, style: t(14, w: 600, color: selected ? C.night : C.nightText)),
        ),
      ),
    ),
  );
}

class _ExamPicker extends StatelessWidget {
  const _ExamPicker({required this.exams, required this.value, required this.onChanged});
  final List<Exam> exams;
  final String? value;
  final ValueChanged<String?> onChanged;
  @override
  Widget build(BuildContext context) => Container(
    height: 44,
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(
      border: Border.all(color: const Color(0xFF3A4A66), width: 1.5),
      borderRadius: BorderRadius.circular(8),
    ),
    child: Theme(
      data: Theme.of(context).copyWith(focusColor: C.nightLine, highlightColor: C.nightLine, hoverColor: C.nightLine),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String?>(
          value: value,
          isExpanded: true,
          dropdownColor: C.nightPanel,
          iconEnabledColor: C.nightMuted,
          style: t(14, color: C.nightText),
          hint: Text(tx('Sınava bağlama', 'No exam'), style: t(14, color: C.nightMuted)),
          items: [
            DropdownMenuItem(
              value: null,
              child: Text(tx('Sınava bağlama', 'No exam'), style: t(14, color: C.nightMuted)),
            ),
            for (final e in exams)
              DropdownMenuItem(
                value: e.id,
                child: Text(
                  e.name,
                  style: t(14, color: C.nightText),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: onChanged,
        ),
      ),
    ),
  );
}

/// Uçuş ekranında kabin uğultusu: aç/kapa düğmesi ve ses seviyesi. Seçim hatırlanır.
class _CabinNoise extends StatelessWidget {
  const _CabinNoise({required this.store});
  final Store store;
  @override
  Widget build(BuildContext context) {
    final on = store.flag(Keys.cabinNoise, def: false);
    final vol = AppServices.instance.cabinVolume;
    return Container(
      height: 44,
      padding: const EdgeInsets.only(left: 3, right: 6),
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFF3A4A66), width: 1.5),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            toggled: on,
            button: true,
            label: tx('Kabin uğultusu', 'Cabin noise'),
            child: InkWell(
              onTap: () => store.setFlag(Keys.cabinNoise, !on),
              borderRadius: BorderRadius.circular(6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(color: on ? C.nightText : Colors.transparent, borderRadius: BorderRadius.circular(6)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(on ? Icons.volume_up_rounded : Icons.volume_off_rounded, size: 16, color: on ? C.night : C.nightMuted),
                    const SizedBox(width: 6),
                    Text(tx('Kabin uğultusu', 'Cabin noise'), style: t(14, w: 600, color: on ? C.night : C.nightText)),
                  ],
                ),
              ),
            ),
          ),
          if (on)
            Padding(
              padding: const EdgeInsets.only(left: 12, right: 6),
              child: _VolumeBar(value: (vol - 50) / 950, onChanged: (f) => store.setSetting(Keys.cabinVolume, '${(50 + f * 950).round()}')),
            ),
        ],
      ),
    );
  }
}

/// Küçük ses seviyesi çubuğu: tıkla ya da sürükle; ok tuşlarıyla %10 adım.
class _VolumeBar extends StatelessWidget {
  const _VolumeBar({required this.value, required this.onChanged});
  final double value; // 0..1
  final ValueChanged<double> onChanged;
  static const _w = 110.0;

  void _set(double dx) => onChanged((dx / _w).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => Semantics(
    slider: true,
    label: tx('Uğultu sesi', 'Cabin noise volume'),
    value: pct((value * 100).round()),
    increasedValue: pct(((value + 0.1).clamp(0.0, 1.0) * 100).round()),
    decreasedValue: pct(((value - 0.1).clamp(0.0, 1.0) * 100).round()),
    onIncrease: () => onChanged((value + 0.1).clamp(0.0, 1.0)),
    onDecrease: () => onChanged((value - 0.1).clamp(0.0, 1.0)),
    child: Focus(
      onKeyEvent: (_, e) {
        if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
        if (e.logicalKey == LogicalKeyboardKey.arrowRight) {
          onChanged((value + 0.1).clamp(0.0, 1.0));
          return KeyEventResult.handled;
        }
        if (e.logicalKey == LogicalKeyboardKey.arrowLeft) {
          onChanged((value - 0.1).clamp(0.0, 1.0));
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (d) => _set(d.localPosition.dx),
          onHorizontalDragUpdate: (d) => _set(d.localPosition.dx),
          child: SizedBox(
            width: _w,
            height: 36,
            child: CustomPaint(painter: _VolumePainter(value)),
          ),
        ),
      ),
    ),
  );
}

class _VolumePainter extends CustomPainter {
  _VolumePainter(this.v);
  final double v;
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final track = Paint()
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(3, y), Offset(size.width - 3, y), track..color = C.nightLine);
    final x = 3 + (size.width - 6) * v;
    canvas.drawLine(Offset(3, y), Offset(x, y), track..color = C.route);
    canvas.drawCircle(Offset(x, y), 7, Paint()..color = C.nightText);
  }

  @override
  bool shouldRepaint(_VolumePainter o) => o.v != v;
}
