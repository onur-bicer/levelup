import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';

import 'package:material_ui/material_ui.dart';

import 'db.dart';
import 'models.dart';
import '../i18n.dart';

const kPpl = ['Push 1', 'Pull 1', 'Leg', 'Push 2', 'Pull 2'];

/// Uygulamanın tek durum kaynağı. Değişiklikler anında SQLite'a yazılır.
class Store extends ChangeNotifier {
  Store._(this._db);
  final Db _db;

  final habits = <Habit>[];
  final habitLogs = <String, Map<String, String>>{}; // habitId -> tarih -> done|missed
  final exams = <Exam>[];
  final goals = <Goal>[];
  final workouts = <Workout>[];
  final gymMissed = <String>{};
  final notes = <DayNote>[];
  final reminders = <Reminder>[];
  final journal = <JournalEntry>[];
  final flights = <Flight>[];
  String location = 'İstanbul';
  bool sidebarCollapsed = false;
  ActiveFlight? activeFlight;

  static Future<Store> open() async {
    final s = Store._(await Db.open());
    s._load();
    return s;
  }

  void _load() {
    habits..clear()..addAll(_db.all('habit').map(Habit.fromJson));
    habitLogs.clear();
    for (final j in _db.all('habitlog')) {
      habitLogs['${j['habitId']}'] = (j['logs'] as Map).map((k, v) => MapEntry('$k', '$v'));
    }
    exams..clear()..addAll(_db.all('exam').map(Exam.fromJson));
    goals..clear()..addAll(_db.all('goal').map(Goal.fromJson));
    workouts..clear()..addAll(_db.all('workout').map(Workout.fromJson));
    gymMissed..clear()..addAll(_db.all('gymMissed').map((j) => '${j['date']}'));
    notes..clear()..addAll(_db.all('note').map(DayNote.fromJson));
    reminders..clear()..addAll(_db.all('reminder').map(Reminder.fromJson));
    journal..clear()..addAll(_db.all('journal').map(JournalEntry.fromJson));
    flights..clear()..addAll(_db.all('flight').map(Flight.fromJson));
    flights.sort((a, b) => b.start.compareTo(a.start));
    location = _db.getKv('location') ?? 'İstanbul';
    // Dil: kayıtlıysa o; yoksa Windows dili Türkçe ise tr, değilse en.
    lang = _db.getKv('set.lang') ?? (Platform.localeName.toLowerCase().startsWith('tr') ? 'tr' : 'en');
    Intl.defaultLocale = lang;
    sidebarCollapsed = _db.getKv('sidebarCollapsed') == '1';
    final af = _db.getKv('activeFlight');
    activeFlight = af == null ? null : ActiveFlight.fromJson((jsonDecode(af) as Map).cast<String, Object?>());
  }

  bool get isEmpty => habits.isEmpty && exams.isEmpty && goals.isEmpty && workouts.isEmpty && journal.isEmpty && notes.isEmpty && flights.isEmpty;

  // ── Ayarlar ───────────────────────────────────
  String? setting(String key) => _db.getKv('set.$key');
  bool flag(String key, {bool def = true}) {
    final v = setting(key);
    return v == null ? def : v == '1';
  }

  void setSetting(String key, String? value) {
    _db.setKv('set.$key', value);
    notifyListeners();
  }

  void setFlag(String key, bool on) => setSetting(key, on ? '1' : '0');

  /// Arayüz dilini değiştirir ('tr' / 'en'); bütün ekranlar yeniden çizilir.
  void setLanguage(String l) {
    lang = l;
    Intl.defaultLocale = l;
    setSetting('lang', l);
  }

  /// Bölüm açık mı? Ayarlar > Bölümler'den gizlenebilir; gizlemek veriyi silmez. Bugün her zaman açık.
  bool moduleOn(String name) => flag('mod.$name');
  void setModule(String name, bool on) => setFlag('mod.$name', on);

  /// Bir bildirim anahtarı daha önce gönderilmediyse işaretler ve true döner (aynı hatırlatma iki kez gelmesin).
  bool markSent(String key) {
    if (_db.getKv('sent.$key') != null) return false;
    _db.setKv('sent.$key', dateKey(DateTime.now()));
    return true;
  }

  String get dbPath => _db.path;

  // ── Yedek ─────────────────────────────────────
  /// Uygulamanın kendi yedek biçimi: bütün kayıtlar + ayarlar. Süren uçuş ve gönderilmiş bildirim izleri dışarıda.
  String exportJson() {
    final kv = Map.of(_db.dumpKv())..removeWhere((k, _) => k.startsWith('sent.') || k == 'activeFlight');
    return const JsonEncoder.withIndent('  ').convert({
      'format': 'levelup',
      'version': 1,
      'exportedAt': DateTime.now().toIso8601String(),
      'items': _db.dumpItems(),
      'kv': kv,
    });
  }

  /// Yedeğin türünü söyler: 'levelup' (bu uygulama), 'legacy' (eski web sürümü) ya da null (tanınmadı).
  static String? backupKind(String text) {
    try {
      final d = jsonDecode(text);
      if (d is! Map) return null;
      if (d['format'] == 'levelup') return 'levelup';
      if (d.containsKey('habits') || d.containsKey('exams') || d.containsKey('gym') || d.containsKey('journal')) return 'legacy';
    } catch (_) {}
    return null;
  }

  /// Bu uygulamanın yedeğini geri yükler: mevcut verilerin yerine geçer. Kayıt sayısını döner.
  int restoreBackup(String text) {
    final d = (jsonDecode(text) as Map).cast<String, Object?>();
    final items = [for (final i in (d['items'] as List)) (i as Map).cast<String, Object?>()];
    final kv = (d['kv'] as Map? ?? {}).map((k, v) => MapEntry('$k', '$v'));
    _db.replaceAll(items, kv);
    _load();
    notifyListeners();
    return items.length;
  }

  void wipeAll() {
    _db.replaceAll(const [], const {});
    _load();
    notifyListeners();
  }

  void toggleSidebar() {
    sidebarCollapsed = !sidebarCollapsed;
    _db.setKv('sidebarCollapsed', sidebarCollapsed ? '1' : '0');
    notifyListeners();
  }

  // ── Alışkanlıklar ─────────────────────────────
  bool habitDone(String habitId, String day) => habitLogs[habitId]?[day] == 'done';

  void toggleHabit(String habitId, String day) {
    final logs = habitLogs.putIfAbsent(habitId, () => {});
    if (logs[day] == 'done') {
      logs.remove(day);
    } else {
      logs[day] = 'done';
    }
    _db.put('habitlog', habitId, {'habitId': habitId, 'logs': logs});
    notifyListeners();
  }

  int streak(String habitId, [DateTime? today]) {
    final now = today ?? DateTime.now();
    var d = DateTime(now.year, now.month, now.day);
    if (!habitDone(habitId, dateKey(d))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (habitDone(habitId, dateKey(d))) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  int doneThisWeek(String habitId, [DateTime? today]) {
    final now = today ?? DateTime.now();
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    var n = 0;
    for (var i = 0; i < 7; i++) {
      if (habitDone(habitId, dateKey(monday.add(Duration(days: i))))) n++;
    }
    return n;
  }

  // ── Sınav / spor ──────────────────────────────
  Exam? get nextExam {
    final today = dateKey(DateTime.now());
    final up = exams.where((e) => e.date.compareTo(today) >= 0).toList()..sort((a, b) => a.date.compareTo(b.date));
    return up.isEmpty ? null : up.first;
  }

  Workout? get lastWorkout {
    if (workouts.isEmpty) return null;
    return (workouts.toList()..sort((a, b) => b.date.compareTo(a.date))).first;
  }

  String get nextWorkoutType {
    final last = lastWorkout;
    if (last == null) return kPpl.first;
    final i = kPpl.indexOf(last.type);
    return i < 0 ? kPpl.first : kPpl[(i + 1) % kPpl.length];
  }

  Workout? lastOfType(String type) {
    final l = workouts.where((w) => w.type == type).toList()..sort((a, b) => b.date.compareTo(a.date));
    return l.isEmpty ? null : l.first;
  }

  /// Bir sınava bağlı uçuşlarda geçen toplam odak dakikası.
  int focusMinutesFor(String examId) =>
      flights.where((f) => f.examId == examId && f.status == FlightStatus.done).fold(0, (s, f) => s + f.actualMin);

  // ── Günlük ────────────────────────────────────
  JournalEntry? journalFor(String day) {
    for (final j in journal) {
      if (j.date == day) return j;
    }
    return null;
  }

  void setMood(String day, int mood) {
    var e = journalFor(day);
    if (e == null) {
      e = JournalEntry(id: newId(), date: day, mood: mood);
      journal.add(e);
    } else {
      e.mood = mood;
    }
    _db.put('journal', e.id, e.toJson());
    notifyListeners();
  }

  // ── Odak uçuşu ────────────────────────────────
  /// Kalkış noktasını elle değiştirir (uçuş yokken).
  void setLocation(String place) {
    if (activeFlight != null || place == location) return;
    location = place;
    _db.setKv('location', location);
    notifyListeners();
  }

  void startFlight({required String to, required int minutes, String? examId}) {
    activeFlight = ActiveFlight(from: location, to: to, plannedMin: minutes, startedAt: DateTime.now(), examId: examId);
    _saveActive();
  }

  void togglePause() {
    final f = activeFlight;
    if (f == null) return;
    if (f.paused) {
      f.pausedTotal += DateTime.now().difference(f.pausedAt!);
      f.pausedAt = null;
    } else {
      f.pausedAt = DateTime.now();
    }
    _saveActive();
  }

  /// Uçuşu kapatır. Süre dolduysa iniş (XP + konum değişir), dolmadıysa yarıda bırakılmış sayılır.
  /// Az önce inen uçuş: Odak sayfası iniş ekranını bundan gösterir (hangi sekmede olunursa olunsun iniş kaydedilir).
  Flight? justLanded;

  /// Süresi dolan uçuşu indirir; indiyse uçuşu döner.
  Flight? landIfDue() {
    final f = activeFlight;
    if (f == null || f.paused || f.progress() < 1) return null;
    final done = endFlight();
    justLanded = done;
    notifyListeners();
    return done;
  }

  void clearLanded() {
    justLanded = null;
    notifyListeners();
  }

  Flight? endFlight() {
    final f = activeFlight;
    if (f == null) return null;
    final landed = f.progress() >= 1.0;
    final flight = Flight(
      id: newId(),
      from: f.from,
      to: f.to,
      plannedMin: f.plannedMin,
      actualMin: landed ? f.plannedMin : f.elapsed().inMinutes,
      start: f.startedAt,
      status: landed ? FlightStatus.done : FlightStatus.aborted,
      examId: f.examId,
    );
    flights.insert(0, flight);
    _db.put('flight', flight.id, flight.toJson());
    if (landed) {
      location = f.to;
      _db.setKv('location', location);
    }
    activeFlight = null;
    _saveActive();
    return flight;
  }

  void _saveActive() {
    _db.setKv('activeFlight', activeFlight == null ? null : jsonEncode(activeFlight!.toJson()));
    notifyListeners();
  }

  /// Bu haftanın (Pzt–Paz) günlük odak dakikaları.
  List<int> weekFocus([DateTime? today]) {
    final now = today ?? DateTime.now();
    final monday = DateTime(now.year, now.month, now.day).subtract(Duration(days: now.weekday - 1));
    final out = List.filled(7, 0);
    for (final f in flights) {
      if (f.status != FlightStatus.done) continue;
      final d = DateTime(f.start.year, f.start.month, f.start.day).difference(monday).inDays;
      if (d >= 0 && d < 7) out[d] += f.actualMin;
    }
    return out;
  }

  // ── XP ve seviye ──────────────────────────────
  int get xp {
    final habitXp = habitLogs.values.fold(0, (s, m) => s + m.values.where((v) => v == 'done').length) * 10;
    final gymXp = workouts.length * 25;
    final focusXp = flights.where((f) => f.status == FlightStatus.done).fold(0, (s, f) => s + f.actualMin);
    final journalXp = journal.length * 5;
    final taskXp = notes.where((n) => n.isTask && n.done).length * 5;
    final goalXp = goals.fold(0, (s, g) => s + g.value);
    final examXp = exams.fold(0, (s, e) => s + e.progress);
    return habitXp + gymXp + focusXp + journalXp + taskXp + goalXp + examXp;
  }

  static int levelStart(int level) => 50 * level * (level - 1); // 1:0, 2:100, 3:300, 4:600, 5:1000
  int get level {
    var n = 1;
    final x = xp;
    while (levelStart(n + 1) <= x) {
      n++;
    }
    return n;
  }

  // ── Ekle / düzenle / sil ──────────────────────
  void _upsert<T>(List<T> list, T item, String kind, String id, Map<String, Object?> json, bool Function(T) same) {
    final i = list.indexWhere(same);
    if (i < 0) {
      list.add(item);
    } else {
      list[i] = item;
    }
    _db.put(kind, id, json);
    notifyListeners();
  }

  void saveHabit(Habit h) => _upsert(habits, h, 'habit', h.id, h.toJson(), (x) => x.id == h.id);
  void deleteHabit(String id) {
    habits.removeWhere((h) => h.id == id);
    habitLogs.remove(id);
    _db.remove('habit', id);
    _db.remove('habitlog', id);
    notifyListeners();
  }

  /// status: 'done', 'missed' ya da null (temizle)
  void setHabitDay(String habitId, String day, String? status) {
    final logs = habitLogs.putIfAbsent(habitId, () => {});
    if (status == null || logs[day] == status) {
      logs.remove(day);
    } else {
      logs[day] = status;
    }
    _db.put('habitlog', habitId, {'habitId': habitId, 'logs': logs});
    notifyListeners();
  }

  void saveGoal(Goal g) => _upsert(goals, g, 'goal', g.id, g.toJson(), (x) => x.id == g.id);
  void deleteGoal(String id) {
    goals.removeWhere((g) => g.id == id);
    _db.remove('goal', id);
    notifyListeners();
  }

  void saveExam(Exam e) => _upsert(exams, e, 'exam', e.id, e.toJson(), (x) => x.id == e.id);
  void deleteExam(String id) {
    exams.removeWhere((e) => e.id == id);
    _db.remove('exam', id);
    notifyListeners();
  }

  void addExamNote(Exam e, String text) {
    e.studyNotes.add(StudyNote(date: dateKey(DateTime.now()), text: text));
    saveExam(e);
  }

  void saveWorkout(Workout w) {
    gymMissed.remove(w.date);
    _db.remove('gymMissed', w.date);
    _upsert(workouts, w, 'workout', w.id, w.toJson(), (x) => x.id == w.id);
  }

  void deleteWorkout(String id) {
    workouts.removeWhere((w) => w.id == id);
    _db.remove('workout', id);
    notifyListeners();
  }

  void toggleGymMissed(String day) {
    if (gymMissed.remove(day)) {
      _db.remove('gymMissed', day);
    } else {
      gymMissed.add(day);
      _db.put('gymMissed', day, {'date': day});
    }
    notifyListeners();
  }

  List<DayNote> notesFor(String day) => notes.where((n) => n.date == day).toList();
  void addNote(String day, String text, {bool isTask = false}) {
    final n = DayNote(id: newId(), date: day, text: text, isTask: isTask);
    _upsert(notes, n, 'note', n.id, n.toJson(), (x) => x.id == n.id);
  }

  void toggleNote(DayNote n) {
    n.done = !n.done;
    _upsert(notes, n, 'note', n.id, n.toJson(), (x) => x.id == n.id);
  }

  void deleteNote(String id) {
    notes.removeWhere((n) => n.id == id);
    _db.remove('note', id);
    notifyListeners();
  }

  void saveJournal(String day, int mood, String text) {
    final e = journalFor(day) ?? JournalEntry(id: newId(), date: day, mood: mood);
    e
      ..mood = mood
      ..text = text;
    _upsert(journal, e, 'journal', e.id, e.toJson(), (x) => x.id == e.id);
  }

  void deleteJournal(String id) {
    journal.removeWhere((j) => j.id == id);
    _db.remove('journal', id);
    notifyListeners();
  }

  // ── Eski web sürümünden içe aktarma ───────────
  /// "Yedekle" ile alınan lu3 JSON'unu aktarır. Aynı id'li kayıtlar üzerine yazılır,
  /// yani aynı dosyayı iki kez aktarmak kopya oluşturmaz.
  Map<String, int> importLegacy(String jsonText) {
    final d = (jsonDecode(jsonText) as Map).cast<String, Object?>();
    final counts = <String, int>{};
    List<Map<String, Object?>> list(String k) => [for (final x in (d[k] as List? ?? [])) (x as Map).cast<String, Object?>()];

    _db.transaction(() {
      for (final j in list('habits')) {
        final h = Habit.fromJson(j);
        _db.put('habit', h.id, h.toJson());
      }
      counts[tx('Alışkanlık', 'Habits')] = list('habits').length;
      final logs = (d['habitLogs'] as Map? ?? {});
      logs.forEach((hid, m) => _db.put('habitlog', '$hid', {'habitId': '$hid', 'logs': m}));
      for (final j in list('exams')) {
        final e = Exam.fromJson(j);
        _db.put('exam', e.id, e.toJson());
      }
      counts[tx('Sınav', 'Exams')] = list('exams').length;
      for (final j in list('progress')) {
        final g = Goal.fromJson(j);
        _db.put('goal', g.id, g.toJson());
      }
      counts[tx('Hedef', 'Goals')] = list('progress').length;
      for (final j in list('gym')) {
        final w = Workout.fromJson(j);
        _db.put('workout', w.id, w.toJson());
      }
      counts[tx('Antrenman', 'Workouts')] = list('gym').length;
      for (final day in (d['gymMissed'] as List? ?? [])) {
        _db.put('gymMissed', '$day', {'date': '$day'});
      }
      var noteCount = 0;
      (d['notes'] as Map? ?? {}).forEach((day, arr) {
        for (final n in (arr as List)) {
          final m = (n as Map).cast<String, Object?>();
          final note = DayNote.fromJson({...m, 'date': '$day'});
          _db.put('note', note.id, note.toJson());
          noteCount++;
        }
      });
      counts[tx('Not', 'Notes')] = noteCount;
      for (final j in list('reminders')) {
        final r = Reminder.fromJson(j);
        _db.put('reminder', r.id, r.toJson());
      }
      counts[tx('Hatırlatıcı', 'Reminders')] = list('reminders').length;
      for (final j in list('journal')) {
        final e = JournalEntry.fromJson(j);
        _db.put('journal', e.id, e.toJson());
      }
      counts[tx('Günlük', 'Journal entries')] = list('journal').length;
    });
    _load();
    notifyListeners();
    return counts;
  }
}

/// Store'u ağaçtaki her widget'a ulaştırır; değişince dinleyenler yeniden çizilir.
class StoreScope extends InheritedNotifier<Store> {
  const StoreScope({super.key, required Store store, required super.child}) : super(notifier: store);
  static Store of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<StoreScope>()!.notifier!;
}
