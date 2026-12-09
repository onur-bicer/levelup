import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:material_ui/material_ui.dart';

import '../data/models.dart';
import '../data/store.dart';
import '../services/app_services.dart';
import '../theme.dart';
import 'pages/exams_page.dart' show TimeField;
import 'shell.dart' show AppTab;
import 'title_bar.dart' show kTitleBarHeight;
import 'tour.dart';
import 'widgets.dart';
import '../i18n.dart';

const _panelW = 460.0;

/// Sağdan kayan ayarlar paneli. Hareket: 260 ms, yavaşlayarak biter; "animasyonları azalt" açıksa anında.
Future<void> showSettings(BuildContext context) {
  final reduce = MediaQuery.disableAnimationsOf(context);
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: tx('Ayarları kapat', 'Close settings'),
    barrierColor: C.ink.withValues(alpha: 0.18),
    transitionDuration: reduce ? Duration.zero : const Duration(milliseconds: 260),
    // Başlık çubuğunun altından başlar: pencere düğmeleri ve sürükleme alanı açık kalır.
    pageBuilder: (c, _, _) => const Padding(
      padding: EdgeInsets.only(top: kTitleBarHeight),
      child: Align(alignment: Alignment.centerRight, child: SettingsPanel()),
    ),
    transitionBuilder: (c, anim, _, child) => SlideTransition(
      position: Tween(begin: const Offset(1, 0), end: Offset.zero).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic)),
      child: child,
    ),
  );
}

class SettingsPanel extends StatefulWidget {
  const SettingsPanel({super.key});
  @override
  State<SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends State<SettingsPanel> {
  String? _dataMsg; // yedek işlemlerinin sonucu, panelin içinde gösterilir
  bool _dataErr = false;
  bool? _startup;

  @override
  void initState() {
    super.initState();
    AppServices.instance.startupEnabled().then((v) {
      if (mounted) setState(() => _startup = v);
    });
  }

  void _msg(String m, {bool err = false}) => setState(() {
        _dataMsg = m;
        _dataErr = err;
      });

  Future<void> _backup(Store s) async {
    final name = 'levelup-yedek-${dateKey(DateTime.now())}.json';
    final loc = await getSaveLocation(suggestedName: name, acceptedTypeGroups: [XTypeGroup(label: tx('LevelUp yedeği', 'LevelUp backup'), extensions: ['json'])]);
    if (loc == null) return;
    final path = loc.path.toLowerCase().endsWith('.json') ? loc.path : '${loc.path}.json';
    try {
      await File(path).writeAsString(s.exportJson());
      _msg(tx('Yedek kaydedildi: $path', 'Backup saved: $path'));
    } catch (e) {
      _msg(tx('Yedek yazılamadı: $e', "Couldn't write the backup: $e"), err: true);
    }
  }

  Future<void> _restore(Store s) async {
    final f = await openFile(acceptedTypeGroups: [XTypeGroup(label: tx('Yedek', 'Backup'), extensions: ['json'])]);
    if (f == null) return;
    final text = await f.readAsString();
    final kind = Store.backupKind(text);
    if (!mounted) return;
    if (kind == null) {
      _msg(tx('Bu dosya bir LevelUp yedeği değil.', "This file isn't a LevelUp backup."), err: true);
      return;
    }
    if (kind == 'levelup') {
      final ok = await _confirm(
        context,
        title: tx('Yedek geri yüklensin mi?', 'Restore this backup?'),
        body: tx('Şu anki bütün kayıtlar bu yedektekilerle değiştirilecek. Emin değilsen önce bir yedek al.', "Everything you have now will be replaced by what's in this backup. If you're not sure, make a backup first."),
        action: tx('Geri yükle', 'Restore'),
      );
      if (!ok) return;
      final n = s.restoreBackup(text);
      await AppServices.instance.applyWindowSettings();
      _msg(tx('$n kayıt geri yüklendi.', 'Restored $n records.'));
    } else {
      // Eski web sürümünün yedeği mevcut kayıtlara eklenir; aynı kayıt iki kez gelmez.
      final counts = s.importLegacy(text);
      final parts = counts.entries.where((e) => e.value > 0).map((e) => '${e.value} ${e.key.toLowerCase()}');
      _msg(parts.isEmpty ? tx('Yedekte aktarılacak kayıt yoktu.', 'There was nothing to import in that backup.') : tx('Eski sürümden aktarıldı: ${parts.join(', ')}.', 'Imported from the old version: ${parts.join(', ')}.'));
    }
  }

  Future<void> _wipe(Store s) async {
    final ok = await _confirm(
      context,
      title: tx('Bütün veriler silinsin mi?', 'Delete all data?'),
      body: tx('Alışkanlıklar, sınavlar, hedefler, antrenmanlar, günlük ve uçuşlar silinir. Geri alınamaz; önce yedek almanı öneririm.', "Habits, exams, goals, workouts, journal and flights will all be deleted. This can't be undone, so make a backup first."),
      action: tx('Hepsini sil', 'Delete everything'),
      danger: true,
    );
    if (!ok) return;
    s.wipeAll();
    await AppServices.instance.applyWindowSettings();
    _msg(tx('Bütün veriler silindi.', 'All data deleted.'));
  }

  @override
  Widget build(BuildContext context) {
    final s = StoreScope.of(context);
    final notifyOn = s.flag(Keys.notify);
    return Material(
      color: C.bg,
      child: Container(
        width: _panelW,
        height: double.infinity,
        decoration: const BoxDecoration(border: Border(left: BorderSide(color: C.line), top: BorderSide(color: C.line))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(28, 22, 16, 8),
            child: Row(children: [
              Expanded(child: Text(tx('Ayarlar', 'Settings'), style: t(28, w: 750, ls: -0.6))),
              IconButton(tooltip: tx('Kapat', 'Close'), onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close_rounded, color: C.ink2)),
            ]),
          ),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(28, 8, 28, 32), children: [
              _Section('Dil / Language'),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  for (final l in const [('tr', 'Türkçe'), ('en', 'English')]) ...[
                    Btn(l.$2, kind: lang == l.$1 ? BtnKind.primary : BtnKind.outline, height: 40, onTap: () => s.setLanguage(l.$1)),
                    const SizedBox(width: 10),
                  ],
                ]),
              ),
              _Section(tx('Bölümler', 'Sections')),
              Text(tx('Kullanmadığın bölümleri kapat; kenar çubuğundan, Bugün ekranından ve rapordan kalkar. Kayıtlar silinmez, açınca geri gelir.', "Turn off what you don't use. It leaves the sidebar, the Today screen and the report. Nothing is deleted; switch it back on and it's all there."),
                  style: t(13, color: C.muted, h: 1.45)),
              const SizedBox(height: 4),
              for (final tab in AppTab.values)
                if (tab != AppTab.today)
                  _Toggle(
                    title: tab.label,
                    sub: _moduleHelp[tab]!,
                    value: s.moduleOn(tab.name),
                    onChanged: (v) => s.setModule(tab.name, v),
                  ),
              _Section(tx('Veri', 'Data')),
              _Row(
                title: tx('Yedek al', 'Back up'),
                sub: tx('Tüm kayıtların ve ayarların tek bir .json dosyasına yazılır.', 'All your records and settings go into one .json file.'),
                trailing: Btn(tx('Yedek al', 'Back up'), kind: BtnKind.outline, height: 40, onTap: () => _backup(s)),
              ),
              _Row(
                title: tx('Yedekten geri yükle', 'Restore from backup'),
                sub: tx('LevelUp\'tan ya da eski web sürümünden aldığın bir yedek.', 'A backup from LevelUp or from the old web version.'),
                trailing: Btn(tx('Dosya seç', 'Choose file'), kind: BtnKind.outline, height: 40, onTap: () => _restore(s)),
              ),
              if (_dataMsg != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(_dataMsg!, style: t(14, color: _dataErr ? C.danger : C.lift, w: 600)),
                ),
              _Row(
                title: tx('Veri klasörü', 'Data folder'),
                sub: File(s.dbPath).parent.path,
                trailing: TextButton(
                  onPressed: () => Process.run('explorer', [File(s.dbPath).parent.path]),
                  child: Text(tx('Klasörü aç', 'Open folder'), style: t(15, w: 650, color: C.lift)),
                ),
              ),
              _Row(
                title: tx('Bütün verileri sil', 'Delete all data'),
                sub: tx('Her şey silinir, uygulama ilk günkü gibi açılır.', 'Everything goes and the app opens like it did on day one.'),
                trailing: TextButton(onPressed: () => _wipe(s), child: Text(tx('Sil', 'Delete'), style: t(15, w: 650, color: C.danger))),
              ),
              _Section(tx('Bildirimler', 'Notifications')),
              _Toggle(title: tx('Bildirimler', 'Notifications'), sub: tx('Hepsini birden aç ya da kapat.', 'Turn them all on or off.'), value: notifyOn, onChanged: (v) => s.setFlag(Keys.notify, v)),
              _Toggle(
                title: tx('Akşam hatırlatması', 'Evening reminder'),
                sub: tx('Akşam hâlâ işaretlenmemiş alışkanlık ya da boş günlük varsa hatırlatır.', "Nudges you in the evening if a habit is still unchecked or the journal is empty."),
                value: s.flag(Keys.daily),
                enabled: notifyOn,
                onChanged: (v) => s.setFlag(Keys.daily, v),
              ),
              if (notifyOn && s.flag(Keys.daily))
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: SizedBox(
                    width: 180,
                    child: TimeField(
                      label: tx('Saat', 'Time'),
                      value: s.setting(Keys.dailyTime) ?? kDefaultDailyTime,
                      onChanged: (v) => s.setSetting(Keys.dailyTime, v),
                    ),
                  ),
                ),
              _Toggle(
                title: tx('Sınav hatırlatması', 'Exam reminders'),
                sub: tx('Sınavdan önceki akşam saat 20.00\'de, bir de sınav sabahı.', 'At 8 pm the evening before, and again on the morning of the exam.'),
                value: s.flag(Keys.exams),
                enabled: notifyOn,
                onChanged: (v) => s.setFlag(Keys.exams, v),
              ),
              _Toggle(
                title: tx('Uçuş inişi', 'Flight landing'),
                sub: tx('Uçuşun bitince haber verir.', 'Lets you know when your flight is over.'),
                value: s.flag(Keys.landing),
                enabled: notifyOn,
                onChanged: (v) => s.setFlag(Keys.landing, v),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: Row(children: [
                  Btn(tx('Deneme bildirimi', 'Test notification'), kind: BtnKind.outline, height: 40, onTap: notifyOn ? () => AppServices.instance.send('LevelUp', tx('Bildirimler çalışıyor.', 'Notifications are working.')) : null),
                ]),
              ),
              Text(tx('Bildirim gelmesi için LevelUp\'ın açık olması gerekiyor. Pencereyi kapattığında da gelsin istiyorsan aşağıdan "Kapatınca tepsiye küçült" seçeneğini aç.', 'LevelUp has to be running for notifications to arrive. If you want them after closing the window too, turn on "Minimize to tray on close" below.'), style: t(13, color: C.muted, h: 1.45)),
              _Section(tx('Odak uçuşu', 'Focus flight')),
              _Toggle(
                title: tx('Kalkış sesi', 'Take-off sound'),
                sub: tx('Uçak kalkarken ve inerken kısa bir anons sesi çalar.', 'Plays a short chime when the plane takes off and lands.'),
                value: s.flag(Keys.flightSound),
                onChanged: (v) {
                  s.setFlag(Keys.flightSound, v);
                  if (v) AppServices.instance.chime();
                },
              ),
              _Section(tx('Tanıtım', 'Tour')),
              _Row(
                title: tx('Tanıtım turu', 'Welcome tour'),
                sub: tx('İlk açılıştaki turu tekrar izle.', 'Watch the first-run tour again.'),
                trailing: Btn(tx('Başlat', 'Start'), kind: BtnKind.outline, height: 40, onTap: () {
                  Navigator.of(context).pop();
                  tourRequest.value++;
                }),
              ),
              _Section(tx('Görünüm', 'Appearance')),
              _Toggle(
                title: tx('Animasyonlar her zaman açık', 'Always play animations'),
                sub: View.of(context).platformDispatcher.accessibilityFeatures.disableAnimations
                    ? tx("Windows'ta animasyon efektleri kapalı, LevelUp da bu yüzden hareketleri azaltıyor. Açarsan yine de oynar.", 'Animation effects are off in Windows, so LevelUp keeps motion to a minimum. Turn this on to play them anyway.')
                    : tx("Kapalıyken LevelUp, Windows'taki animasyon ayarına göre davranır.", "When off, LevelUp follows Windows' animation setting."),
                value: s.flag(Keys.motionAlways, def: false),
                onChanged: (v) => s.setFlag(Keys.motionAlways, v),
              ),
              _Section(tx('Pencere ve başlangıç', 'Window and startup')),
              _Toggle(
                title: tx('Kapatınca tepsiye küçült', 'Minimize to tray on close'),
                sub: tx('Pencereyi kapatınca LevelUp saatin yanındaki simgede çalışmaya devam eder. Tamamen kapatmak için simgeye sağ tıkla.', 'Closing the window keeps LevelUp running as an icon next to the clock. Right-click the icon to quit.'),
                value: s.flag(Keys.closeToTray, def: false),
                onChanged: (v) async {
                  s.setFlag(Keys.closeToTray, v);
                  await AppServices.instance.applyWindowSettings();
                },
              ),
              _Toggle(
                title: tx('Windows ile başlat', 'Start with Windows'),
                sub: tx('Bilgisayar açılınca LevelUp da açılır.', 'LevelUp opens when your PC starts.'),
                value: _startup ?? false,
                enabled: _startup != null,
                onChanged: (v) async {
                  setState(() => _startup = v);
                  await AppServices.instance.setStartup(v);
                  final real = await AppServices.instance.startupEnabled();
                  if (mounted) setState(() => _startup = real);
                },
              ),
              _Section(tx('Hakkında', 'About')),
              Text(tx('LevelUp 1.0. Verilerin bu bilgisayarda kalır, hiçbir yere gönderilmez.', 'LevelUp 1.0. Your data stays on this PC and is never sent anywhere.'), style: t(14, color: C.ink2, h: 1.45)),
              const SizedBox(height: 6),
              SelectableText('Onur Biçer · https://github.com/onur-bicer/levelup', style: t(14, color: C.muted, h: 1.45)),
              _Section(tx('Lisans', 'License')),
              Text(
                tx('Apache 2.0 lisanslı. Kodu kopyalayan ya da üzerine kendi sürümünü yapan, NOTICE dosyasını silmemeli ve bu projenin deposuna bağlantı vermeli.', 'Licensed under Apache 2.0. If you copy the code or build your own version on it, keep the NOTICE file and link back to this project.'),
                style: t(14, color: C.ink2, h: 1.45),
              ),
              const SizedBox(height: 10),
              _Row(
                title: tx('Lisansı ve kaynakları göster', 'Licenses and sources'),
                sub: tx('LevelUp\'ın, şehir verisinin (ODbL) ve kullanılan paketlerin lisansları.', 'Licenses for LevelUp, the city data (ODbL) and the packages it uses.'),
                trailing: Btn(tx('Aç', 'Open'), kind: BtnKind.outline, height: 40, onTap: () => showLicensePage(context: context, applicationName: 'LevelUp', applicationVersion: '1.0')),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

Map<AppTab, String> get _moduleHelp => {
  AppTab.calendar: tx('Aylık görünüm, gün notları ve görevler.', 'Monthly view, day notes and tasks.'),
  AppTab.habits: tx('Her gün işaretlediğin alışkanlıklar ve akşam hatırlatması.', 'The habits you tick off each day, plus the evening reminder.'),
  AppTab.goals: tx('Son tarihli, yüzdeyle ilerleyen uzun işler.', 'Longer projects with a deadline and a percentage.'),
  AppTab.exams: tx('Sınav tarihleri, hazırlık yüzdesi ve sınav hatırlatmaları.', 'Exam dates, how ready you are, and exam reminders.'),
  AppTab.gym: tx('Push, Pull, Leg sırasıyla antrenman kaydı.', 'Workout log that rotates Push, Pull, Legs.'),
  AppTab.journal: tx('Günün puanı, kısa not ve ruh hali grafiği.', 'A score for the day, a short note and a mood chart.'),
  AppTab.focus: tx('Uçuş şeklinde odak sayacı ve bilet arşivi.', 'A focus timer shaped like a flight, plus the ticket archive.'),
  AppTab.map: tx('Önümüzdeki 8 haftanın yol haritası.', 'A roadmap of the next 8 weeks.'),
  AppTab.report: tx('Haftalık ve aylık döküm.', 'Weekly and monthly summary.'),
};

Future<bool> _confirm(BuildContext context, {required String title, required String body, required String action, bool danger = false}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: Text(title, style: t(20, w: 700)),
      content: Text(body, style: t(15, color: C.ink2, h: 1.45)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: Text(tx('Vazgeç', 'Cancel'), style: t(15, w: 650, color: C.ink))),
        TextButton(onPressed: () => Navigator.pop(c, true), child: Text(action, style: t(15, w: 650, color: danger ? C.danger : C.lift))),
      ],
    ),
  );
  return ok == true;
}

class _Section extends StatelessWidget {
  const _Section(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(text, style: t(15, w: 700, color: C.muted)),
          const SizedBox(height: 8),
          const Divider(height: 1, color: C.line),
        ]),
      );
}

class _Row extends StatelessWidget {
  const _Row({required this.title, required this.sub, required this.trailing});
  final String title, sub;
  final Widget trailing;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: t(16, w: 650)),
              const SizedBox(height: 2),
              Text(sub, style: t(13, color: C.muted, h: 1.4)),
            ]),
          ),
          const SizedBox(width: 16),
          trailing,
        ]),
      );
}

class _Toggle extends StatelessWidget {
  const _Toggle({required this.title, required this.sub, required this.value, required this.onChanged, this.enabled = true});
  final String title, sub;
  final bool value, enabled;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: InkWell(
          onTap: enabled ? () => onChanged(!value) : null,
          borderRadius: BorderRadius.circular(8),
          child: Opacity(
            opacity: enabled ? 1 : 0.45,
            child: _Row(
              title: title,
              sub: sub,
              trailing: Switch(value: value && enabled, onChanged: enabled ? onChanged : null),
            ),
          ),
        ),
      );
}
