import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/store.dart';
import '../theme.dart';
import 'pages/focus_page.dart';
import 'pages/calendar_page.dart';
import 'pages/exams_page.dart';
import 'pages/goals_page.dart';
import 'pages/gym_page.dart';
import 'pages/habits_page.dart';
import 'pages/journal_page.dart';
import 'pages/report_page.dart';
import 'pages/roadmap_page.dart';
import 'pages/today_page.dart';
import 'settings_panel.dart';
import 'title_bar.dart';
import 'tour.dart';
import 'widgets.dart';
import '../i18n.dart';

enum AppTab {
  today('Bugün', 'Today', Icons.wb_sunny_outlined),
  calendar('Takvim', 'Calendar', Icons.calendar_today_outlined),
  habits('Alışkanlıklar', 'Habits', Icons.check_rounded),
  goals('Hedefler', 'Goals', Icons.adjust_rounded),
  exams('Sınavlar', 'Exams', Icons.menu_book_outlined),
  gym('Spor', 'Gym', Icons.fitness_center_rounded),
  journal('Günlük', 'Journal', Icons.edit_note_rounded),
  focus('Odak', 'Focus', Icons.flight_takeoff_rounded),
  map('Harita', 'Roadmap', Icons.map_outlined),
  report('Rapor', 'Report', Icons.bar_chart_rounded);

  const AppTab(this._tr, this._en, this.icon);
  final String _tr, _en;
  final IconData icon;
  String get label => tx(_tr, _en);
}

/// Kenar çubuğunda görünen sekmeler: Bugün her zaman, diğerleri Ayarlar > Bölümler'e göre.
List<AppTab> visibleTabs(Store s) => [for (final t in AppTab.values) if (t == AppTab.today || s.moduleOn(t.name)) t];

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  AppTab tab = AppTab.today;
  bool _touring = false;
  final _navKeys = {for (final t in AppTab.values) t: GlobalKey()};
  final _levelKey = GlobalKey(), _settingsKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    tourRequest.addListener(_startTour);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final store = StoreScope.of(context);
      // Süren bir uçuş varsa doğrudan oraya aç; yoksa ilk açılışta tanıtım turu.
      if (store.activeFlight != null) {
        setState(() => tab = AppTab.focus);
      } else if (!store.flag(_tourDone, def: false)) {
        _startTour();
      }
    });
  }

  static const _tourDone = 'tourDone';

  @override
  void dispose() {
    tourRequest.removeListener(_startTour);
    super.dispose();
  }

  void _startTour() {
    final store = StoreScope.of(context);
    if (store.sidebarCollapsed) store.toggleSidebar();
    setState(() => _touring = true);
  }

  void _endTour() {
    StoreScope.of(context).setFlag(_tourDone, true);
    setState(() {
      _touring = false;
      tab = AppTab.today;
    });
  }

  static Map<AppTab, String> get _tourText => {
    AppTab.today: tx('Güne buradan başla. Alışkanlıklarını işaretle, sıradaki sınava kaç gün kaldığına bak, akşam da günü puanla.', 'Start your day here. Tick off habits, see how long until the next exam, and rate the day in the evening.'),
    AppTab.calendar: tx('Bir güne tıklarsan o güne not ya da görev ekleyebilir, alışkanlıklarını işaretleyebilirsin.', 'Click a day to add a note or a task, or to tick off that day\'s habits.'),
    AppTab.habits: tx('Takip etmek istediğin şeyler burada. Bir günü unuttuysan ızgaradaki kutusuna tıklayıp düzeltebilirsin.', 'The things you want to keep up with. Forgot a day? Click its box in the grid to fix it.'),
    AppTab.goals: tx('Bitmesi haftalar süren işler için. Son tarihi gir, ilerledikçe yüzdeyi güncelle.', 'For things that take weeks. Set a deadline and move the percentage as you go.'),
    AppTab.exams: tx('Sınavlarını tarihleriyle gir. Ne kadar hazır olduğunu yüzdeyle işaretle, çalışırken aklına gelenleri not al.', 'Add your exams with their dates. Mark how ready you are and jot down notes while you study.'),
    AppTab.gym: tx('Push, Pull, Leg sırayla gider. Bir antrenmanı kaydedince sıradaki kendiliğinden gelir.', 'Push, Pull and Legs take turns. Log a workout and the next one comes up on its own.'),
    AppTab.journal: tx('Akşam günü 1 ile 5 arasında puanla, istersen bir iki cümle yaz. Ruh halinin nasıl değiştiğini grafikte görürsün.', 'Rate the day from 1 to 5 in the evening and add a line if you like. The chart shows how your mood moves.'),
    AppTab.focus: tx('Çalışma süreni bir uçuş gibi başlat. Nereye gideceğini seç, biniş kartını yırt, uçak inene kadar telefona dokunma.', "Start a study session like a flight. Pick where you're going, tear the boarding pass, and leave your phone alone until you land."),
    AppTab.map: tx('Önümüzdeki 8 haftaya toplu bakış. Sınavların hangi haftaya yığıldığını buradan görürsün.', 'The next 8 weeks at a glance. You can see which weeks your exams pile up in.'),
    AppTab.report: tx('Haftanın ya da ayın dökümü. Ne kadar odaklandığını, hangi alışkanlıkta aksadığını buradan görürsün.', 'Your week or month in numbers: how much you focused and which habit slipped.'),
  };

  List<TourStep> get _tourSteps => [
    TourStep(
      title: tx("LevelUp'a hoş geldin", 'Welcome to LevelUp'),
      body: tx('Birkaç adımda bölümleri gezelim. Esc\'ye basarsan tur kapanır, sonra istersen Ayarlar\'dan tekrar açarsın.', "A quick walk through the sections. Press Esc to close the tour; you can open it again from Settings."),
      onEnter: () => go(AppTab.today),
    ),
    for (final t in visibleTabs(StoreScope.of(context))) TourStep(title: t.label, body: _tourText[t]!, target: _navKeys[t], onEnter: () => go(t)),
    TourStep(
      title: tx('Seviye', 'Level'),
      body: tx('Alışkanlık işaretlemek, antrenman yapmak, odaklandığın her dakika ve günlük yazmak XP getirir. XP biriktikçe seviyen yükselir.', 'Ticking off habits, working out, every minute of focus and every journal entry earn XP. Collect enough and you level up.'),
      target: _levelKey,
      onEnter: () => go(AppTab.today),
    ),
    TourStep(
      title: tx('Ayarlar', 'Settings'),
      body: tx('Yedek almak, kullanmadığın bölümleri gizlemek, bildirimleri ve sesleri ayarlamak için buraya gel. Bu arada kenar çubuğunu Ctrl+B ile gizleyebilirsin.', "Come here to back up, hide sections you don't use, and set up notifications and sounds. Ctrl+B hides the sidebar."),
      target: _settingsKey,
    ),
  ];

  void go(AppTab t) => setState(() => tab = t);

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    // Açık sekme Ayarlar'dan gizlendiyse Bugün'e düş.
    final tab = visibleTabs(store).contains(this.tab) ? this.tab : AppTab.today;
    final page = switch (tab) {
      AppTab.today => TodayPage(onGo: go),
      AppTab.focus => FocusPage(onGo: go),
      AppTab.habits => const HabitsPage(),
      AppTab.goals => const GoalsPage(),
      AppTab.exams => const ExamsPage(),
      AppTab.gym => const GymPage(),
      AppTab.calendar => const CalendarPage(),
      AppTab.journal => const JournalPage(),
      AppTab.map => RoadmapPage(onGo: go),
      AppTab.report => const ReportPage(),
    };
    final collapsed = store.sidebarCollapsed;
    // Hareket kuralı: kısa, yaylanmasız, yavaşlayarak biten; "animasyonları azalt" açıksa anında.
    final reduce = MediaQuery.disableAnimationsOf(context);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.keyB, control: true): store.toggleSidebar},
      child: Focus(
        autofocus: true,
        child: Stack(
          children: [
            Scaffold(
              body: TweenAnimationBuilder<double>(
                tween: Tween(end: collapsed ? 0 : kSidebarWidth),
                duration: reduce ? Duration.zero : const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                builder: (context, w, _) => Column(
                  children: [
                    TitleBar(
                      sidebarWidth: w,
                      collapsed: collapsed,
                      onToggleSidebar: store.toggleSidebar,
                      onSettings: () => showSettings(context),
                      dark: tab == AppTab.focus,
                      settingsKey: _settingsKey,
                    ),
                    Expanded(
                      child: Row(
                        children: [
                          // Menü küçülmez, sola kayarak çıkar: içerik hep tam genişlikte çizilir, görünen kısım kırpılır.
                          if (w > 0.5)
                            ClipRect(
                              child: Align(
                                alignment: Alignment.centerRight,
                                widthFactor: w / kSidebarWidth,
                                child: _Sidebar(current: tab, onGo: go, navKeys: _navKeys, levelKey: _levelKey),
                              ),
                            ),
                          Expanded(child: _content(tab, page)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_touring)
              Positioned.fill(
                child: TourOverlay(steps: _tourSteps, onClose: _endTour),
              ),
          ],
        ),
      ),
    );
  }

  Widget _content(AppTab tab, Widget page) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 180),
    // Varsayılan düzen içeriği ortalıyor; sayfalar her zaman tüm alanı kaplasın.
    layoutBuilder: (cur, prev) => Stack(fit: StackFit.expand, children: [...prev, ?cur]),
    child: KeyedSubtree(
      key: ValueKey(tab),
      // Tam ekranda satırlar okunamayacak kadar uzamasın; odak uçuşu haritası ise kenardan kenara.
      child: tab == AppTab.focus
          ? page
          : Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1360), child: page),
            ),
    ),
  );
}

const kSidebarWidth = 232.0;

class _Sidebar extends StatelessWidget {
  const _Sidebar({required this.current, required this.onGo, required this.navKeys, required this.levelKey});
  final Map<AppTab, GlobalKey> navKeys;
  final GlobalKey levelKey;
  final AppTab current;
  final ValueChanged<AppTab> onGo;

  @override
  Widget build(BuildContext context) {
    final store = StoreScope.of(context);
    final xp = store.xp, lvl = store.level;
    final start = Store.levelStart(lvl), next = Store.levelStart(lvl + 1);
    return Container(
      width: kSidebarWidth,
      decoration: const BoxDecoration(
        border: Border(right: BorderSide(color: C.line)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(12, 0, 12, 24),
            child: Align(alignment: Alignment.centerLeft, child: Wordmark()),
          ),
          for (final t in visibleTabs(store)) _NavItem(key: navKeys[t], tab: t, active: t == current, onTap: () => onGo(t)),
          const Spacer(),
          Container(
            key: levelKey,
            padding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: C.line)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(tx('Seviye $lvl', 'Level $lvl'), style: t(17, w: 700)),
                    const Spacer(),
                    // Yalnızca toplam: büyük sayılarda iki yazı yan yana sığmıyordu; kalan XP alt satırda.
                    Text('${fmtNum(xp)} XP', style: t(13, color: C.muted)),
                  ],
                ),
                const SizedBox(height: 8),
                Bar(value: (xp - start) / (next - start), color: C.amber, track: C.line, height: 8),
                const SizedBox(height: 8),
                Text(tx('Seviye ${lvl + 1}\'e ${fmtNum(next - xp)} XP kaldı', '${fmtNum(next - xp)} XP to level ${lvl + 1}'), style: t(13, color: C.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({super.key, required this.tab, required this.active, required this.onTap});
  final AppTab tab;
  final bool active;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final fg = active ? C.bg : C.ink2;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: active ? C.ink : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          hoverColor: active ? Colors.transparent : C.tray,
          child: SizedBox(
            height: 44,
            child: Row(
              children: [
                const SizedBox(width: 12),
                Icon(tab.icon, size: 19, color: fg),
                const SizedBox(width: 12),
                Text(
                  tab.label,
                  style: t(15, w: active ? 600 : 450, color: fg),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
