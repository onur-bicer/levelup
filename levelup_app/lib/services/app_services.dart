import 'dart:async';
import 'dart:io';

import 'package:launch_at_startup/legacy.dart';
import 'package:local_notifier/local_notifier.dart';
// ignore_for_file: deprecated_member_use
// tray_manager / launch_at_startup'ın 0.5 uyumlu API'si: basit ve yeterli; yeni nativeapi sürümüne geçince değiştir.
import 'package:tray_manager/legacy.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../tr.dart';
import 'win.dart';
import '../i18n.dart';

/// Ayar anahtarları (Store.setting / flag ile okunur).
class Keys {
  static const notify = 'notify'; // bütün bildirimler
  static const daily = 'notify.daily'; // akşam hatırlatması
  static const dailyTime = 'notify.dailyTime'; // "HH:MM"
  static const exams = 'notify.exams';
  static const landing = 'notify.landing';
  static const closeToTray = 'closeToTray';
  static const flightSound = 'flightSound'; // kalkış/iniş sesi
  static const cabinNoise = 'cabinNoise'; // uçuş sırasında kabin uğultusu (uçuş ekranındaki düğme)
  static const cabinVolume = 'cabinVolume'; // 0–1000
  static const motionAlways = 'motionAlways'; // Windows animasyonları kapalı olsa da animasyonlar açık
}

const kDefaultDailyTime = '21:00';

/// Bildirimler, sistem tepsisi ve Windows ile başlatma. Uygulama açıkken (tepside de) çalışır:
/// dakikada bir bakar, zamanı gelen hatırlatmayı bir kez gönderir.
class AppServices with TrayListener {
  AppServices._(this.store);
  final Store store;
  static AppServices? _i;
  static AppServices get instance => _i!;

  Timer? _timer;
  bool _trayOn = false;

  static Future<void> init(Store store) async {
    final s = _i = AppServices._(store);
    launchAtStartup.setup(appName: 'LevelUp', appPath: Platform.resolvedExecutable);
    await s.applyWindowSettings();
    store.addListener(s._syncCabin);
    s._syncCabin();
    s._timer = Timer.periodic(const Duration(minutes: 1), (_) => s.tick());
    // İniş: Odak sayfası açık olmasa da (başka sekme, tepside) uçuş zamanında biter ve bildirim gelir.
    Timer.periodic(const Duration(seconds: 2), (_) => s.checkLanding());
    // Açılışta hemen bakma: kullanıcı önce uygulamayı görsün.
    Timer(const Duration(seconds: 20), s.tick);
  }

  // ── Bildirimler ──────────────────────────────
  bool get _enabled => store.flag(Keys.notify);

  /// Tıklanınca uygulamayı öne getiren bildirim.
  Future<void> send(String title, String body) async {
    final n = LocalNotification(title: title, body: body);
    n.onClick = Win.show;
    await n.show();
  }

  // ── Kabin uğultusu ──────────────────────────
  bool _cabinOn = false;
  int _cabinVol = -1;

  int get cabinVolume => int.tryParse(store.setting(Keys.cabinVolume) ?? '') ?? 450;

  /// Uçuş sürüyorsa, duraklatılmamışsa ve düğme açıksa uğultu çalar; değilse susar.
  void _syncCabin() {
    final f = store.activeFlight;
    final want = f != null && !f.paused && store.flag(Keys.cabinNoise, def: false);
    final vol = cabinVolume;
    if (want && !_cabinOn) {
      Win.loopAsset('assets/sounds/cabin_noise.wav', vol);
    } else if (!want && _cabinOn) {
      Win.loopStop();
    } else if (want && vol != _cabinVol) {
      Win.loopVolume(vol);
    }
    _cabinOn = want;
    _cabinVol = vol;
  }

  /// Kalkış sesi: kalkışta ve inişte (ayarlardan kapatılabilir).
  void chime() {
    if (store.flag(Keys.flightSound)) Win.playAsset('assets/sounds/boarding_chime.mp3');
  }

  /// Süresi dolan uçuşu indirir: ses + bildirim. Hem bu servis hem Odak sayfası çağırır; iki kez inmez.
  void checkLanding() {
    final done = store.landIfDue();
    if (done == null) return;
    chime();
    if (_enabled && store.flag(Keys.landing)) {
      send(tx('${dative(done.to)} indin', 'You landed ${toPlace(done.to)}'), tx('${done.plannedMin} dakikalık odak tamamlandı, +${done.actualMin} XP', '${done.plannedMin} minutes of focus done, +${done.actualMin} XP'));
    }
  }

  void tick([DateTime? at]) {
    if (!_enabled) return;
    final now = at ?? DateTime.now();
    final today = dateKey(now);

    if (store.flag(Keys.daily)) {
      final p = (store.setting(Keys.dailyTime) ?? kDefaultDailyTime).split(':');
      final due = DateTime(now.year, now.month, now.day, int.tryParse(p[0]) ?? 21, int.tryParse(p.length > 1 ? p[1] : '0') ?? 0);
      if (!now.isBefore(due)) {
        // Gizlenen bölümler için hatırlatma gelmez.
        final open = store.moduleOn('habits') ? store.habits.where((h) => store.habitLogs[h.id]?[today] == null).length : 0;
        final noJournal = store.moduleOn('journal') && store.journalFor(today) == null;
        if ((open > 0 || noJournal) && store.markSent('daily.$today')) {
          final parts = [
            if (open > 0) tx('$open alışkanlık işaretlenmedi', '$open habit${open == 1 ? '' : 's'} not checked yet'),
            if (noJournal) tx('günlük boş', 'no journal entry yet'),
          ];
          final body = parts.join(', ');
          send(tx('Günü kapatmadan önce', 'Before you call it a day'), '${body[0].toUpperCase()}${body.substring(1)}.');
        }
      }
    }

    if (store.flag(Keys.exams) && store.moduleOn('exams')) {
      for (final e in store.exams) {
        final d = parseDateKey(e.date).difference(DateTime(now.year, now.month, now.day)).inDays;
        final time = e.timeStart == null ? '' : tx(', saat ${e.timeStart}', ', at ${e.timeStart}');
        if (d == 1 && now.hour >= 20 && store.markSent('exam1.${e.id}.${e.date}')) {
          send(tx('Yarın sınav: ${e.name}', 'Exam tomorrow: ${e.name}'), tx('Hazırlık %${e.progress}$time.', '${e.progress}% ready$time.'));
        } else if (d == 0 && now.hour >= 8 && store.markSent('exam0.${e.id}.${e.date}')) {
          send(tx('Bugün sınav: ${e.name}', 'Exam today: ${e.name}'), tx('Başarılar$time.', 'Good luck$time.'));
        }
      }
    }
  }

  // ── Pencere: tepsi ve başlangıç ───────────────
  Future<void> applyWindowSettings() async {
    final tray = store.flag(Keys.closeToTray, def: false);
    await Win.setCloseToTray(tray);
    if (tray && !_trayOn) {
      await trayManager.setIcon('assets/icon/app_icon.ico');
      await trayManager.setToolTip('LevelUp');
      await trayManager.setContextMenu(Menu(items: [
        MenuItem(key: 'open', label: tx("LevelUp'ı aç", 'Open LevelUp'), onClick: (_) => Win.show()),
        MenuItem.separator(),
        MenuItem(key: 'quit', label: tx('Çık', 'Quit'), onClick: (_) => Win.quit()),
      ]));
      trayManager.addListener(this);
      _trayOn = true;
    } else if (!tray && _trayOn) {
      trayManager.removeListener(this);
      await trayManager.destroy();
      _trayOn = false;
    }
  }

  Future<bool> startupEnabled() => launchAtStartup.isEnabled();
  Future<void> setStartup(bool on) => on ? launchAtStartup.enable() : launchAtStartup.disable();

  @override
  void onTrayIconMouseUp() => Win.show();

  @override
  void onTrayIconRightMouseUp() => trayManager.popUpContextMenu();

  void dispose() => _timer?.cancel();
}
