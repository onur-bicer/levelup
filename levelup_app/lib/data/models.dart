// Veri modelleri. Alan adları eski web sürümüyle (lu3) uyumlu tutuldu,
// böylece JSON yedeği kayıpsız içe aktarılır.

String dateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Bozuk/eksik tarih (ör. elle düzenlenmiş yedek) uygulamayı çökertmesin: bugüne düşer.
DateTime parseDateKey(String s) {
  final p = s.split('-').map((x) => int.tryParse(x.trim())).toList();
  if (p.length < 3 || p.any((x) => x == null)) {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }
  return DateTime(p[0]!, p[1]!, p[2]!);
}

String newId() => DateTime.now().microsecondsSinceEpoch.toString();

int _int(Object? v, [int d = 0]) => v is num ? v.toInt() : int.tryParse('$v') ?? d;
int? _intN(Object? v) => v == null || v == '' ? null : (v is num ? v.toInt() : int.tryParse('$v'));
double? _dblN(Object? v) => v == null || v == '' ? null : (v is num ? v.toDouble() : double.tryParse('$v'));

int parseHexColor(Object? v, int fallback) {
  final s = '$v'.replaceAll('#', '');
  if (s.length == 6) return int.tryParse('FF$s', radix: 16) ?? fallback;
  return fallback;
}

class Habit {
  Habit({required this.id, required this.name, required this.color, this.freq = 7});
  final String id;
  String name;
  int color;
  int freq; // haftada kaç gün
  Map<String, Object?> toJson() => {'id': id, 'name': name, 'color': color, 'freq': freq};
  factory Habit.fromJson(Map<String, Object?> j) => Habit(
      id: '${j['id']}', name: '${j['name'] ?? ''}', color: j['color'] is int ? j['color'] as int : parseHexColor(j['color'], 0xFF2850F0), freq: _int(j['freq'], 7));
}

class StudyNote {
  StudyNote({required this.date, required this.text});
  final String date, text;
  Map<String, Object?> toJson() => {'date': date, 'text': text};
  factory StudyNote.fromJson(Object? j) => j is Map ? StudyNote(date: '${j['date'] ?? ''}', text: '${j['text'] ?? ''}') : StudyNote(date: '', text: '$j');
}

class Exam {
  Exam({required this.id, required this.name, required this.date, this.subject = '', this.timeStart, this.timeEnd, this.progress = 0, List<StudyNote>? studyNotes})
      : studyNotes = studyNotes ?? [];
  final String id;
  String name, subject, date;
  String? timeStart, timeEnd;
  int progress;
  List<StudyNote> studyNotes;
  Map<String, Object?> toJson() =>
      {'id': id, 'name': name, 'subject': subject, 'date': date, 'timeStart': timeStart, 'timeEnd': timeEnd, 'progress': progress, 'studyNotes': [for (final n in studyNotes) n.toJson()]};
  factory Exam.fromJson(Map<String, Object?> j) => Exam(
        id: '${j['id']}',
        name: '${j['name'] ?? ''}',
        subject: '${j['subject'] ?? ''}',
        date: '${j['date'] ?? ''}',
        timeStart: j['timeStart'] as String?,
        timeEnd: j['timeEnd'] as String?,
        progress: _int(j['progress']),
        studyNotes: [for (final n in (j['studyNotes'] as List? ?? [])) StudyNote.fromJson(n)],
      );
}

class Goal {
  Goal({required this.id, required this.name, this.category = '', this.value = 0, this.deadline});
  final String id;
  String name, category;
  int value;
  String? deadline;
  Map<String, Object?> toJson() => {'id': id, 'name': name, 'category': category, 'value': value, 'deadline': deadline};
  factory Goal.fromJson(Map<String, Object?> j) =>
      Goal(id: '${j['id']}', name: '${j['name'] ?? ''}', category: '${j['category'] ?? ''}', value: _int(j['value']), deadline: (j['deadline'] as String?)?.isEmpty == true ? null : j['deadline'] as String?);
}

class Workout {
  Workout({required this.id, required this.date, required this.type, this.notes = '', this.sessionNotes = '', this.difficulty = '', this.duration, this.maxWeight});
  final String id;
  String date, type, notes, sessionNotes, difficulty;
  int? duration;
  double? maxWeight;
  Map<String, Object?> toJson() =>
      {'id': id, 'date': date, 'type': type, 'notes': notes, 'sessionNotes': sessionNotes, 'difficulty': difficulty, 'duration': duration, 'maxWeight': maxWeight};
  factory Workout.fromJson(Map<String, Object?> j) => Workout(
      id: '${j['id']}',
      date: '${j['date'] ?? ''}',
      type: '${j['type'] ?? ''}',
      notes: '${j['notes'] ?? ''}',
      sessionNotes: '${j['sessionNotes'] ?? ''}',
      difficulty: '${j['difficulty'] ?? ''}',
      duration: _intN(j['duration']),
      maxWeight: _dblN(j['maxWeight']));
}

class DayNote {
  DayNote({required this.id, required this.date, required this.text, this.isTask = false, this.done = false});
  final String id, date;
  String text;
  bool isTask, done;
  Map<String, Object?> toJson() => {'id': id, 'date': date, 'text': text, 'isTask': isTask, 'done': done};
  factory DayNote.fromJson(Map<String, Object?> j) =>
      DayNote(id: '${j['id']}', date: '${j['date']}', text: '${j['text'] ?? ''}', isTask: j['isTask'] == true, done: j['done'] == true);
}

class Reminder {
  Reminder({required this.id, required this.title, required this.date, this.time, this.done = false});
  final String id;
  String title, date;
  String? time;
  bool done;
  Map<String, Object?> toJson() => {'id': id, 'title': title, 'date': date, 'time': time, 'done': done};
  factory Reminder.fromJson(Map<String, Object?> j) =>
      Reminder(id: '${j['id']}', title: '${j['title'] ?? ''}', date: '${j['date'] ?? ''}', time: j['time'] as String?, done: j['done'] == true);
}

class JournalEntry {
  JournalEntry({required this.id, required this.date, required this.mood, this.text = ''});
  final String id, date;
  int mood; // 1–5
  String text;
  Map<String, Object?> toJson() => {'id': id, 'date': date, 'mood': mood, 'text': text};
  factory JournalEntry.fromJson(Map<String, Object?> j) =>
      JournalEntry(id: '${j['id']}', date: '${j['date']}', mood: _int(j['mood'], 3).clamp(1, 5), text: '${j['text'] ?? ''}');
}

enum FlightStatus { done, aborted }

class Flight {
  Flight({required this.id, required this.from, required this.to, required this.plannedMin, required this.actualMin, required this.start, required this.status, this.examId});
  final String id, from, to;
  final int plannedMin, actualMin;
  final DateTime start;
  final FlightStatus status;
  final String? examId;
  Map<String, Object?> toJson() => {
        'id': id, 'from': from, 'to': to, 'plannedMin': plannedMin, 'actualMin': actualMin,
        'start': start.toIso8601String(), 'status': status.name, 'examId': examId,
      };
  factory Flight.fromJson(Map<String, Object?> j) => Flight(
      id: '${j['id']}',
      from: '${j['from']}',
      to: '${j['to']}',
      plannedMin: _int(j['plannedMin']),
      actualMin: _int(j['actualMin']),
      start: DateTime.tryParse('${j['start']}') ?? DateTime.now(),
      status: j['status'] == 'aborted' ? FlightStatus.aborted : FlightStatus.done,
      examId: j['examId'] as String?);
}

/// Devam eden uçuş. Uygulama kapanıp açılsa da kaldığı yerden sürer.
class ActiveFlight {
  ActiveFlight({required this.from, required this.to, required this.plannedMin, required this.startedAt, this.examId, this.pausedAt, this.pausedTotal = Duration.zero});
  final String from, to;
  final int plannedMin;
  final DateTime startedAt;
  final String? examId;
  DateTime? pausedAt;
  Duration pausedTotal;

  Duration elapsed([DateTime? now]) {
    final n = pausedAt ?? now ?? DateTime.now();
    final e = n.difference(startedAt) - pausedTotal;
    return e.isNegative ? Duration.zero : e;
  }

  Duration get planned => Duration(minutes: plannedMin);
  double progress([DateTime? now]) => (elapsed(now).inMilliseconds / planned.inMilliseconds).clamp(0.0, 1.0);
  bool get paused => pausedAt != null;

  Map<String, Object?> toJson() => {
        'from': from, 'to': to, 'plannedMin': plannedMin, 'startedAt': startedAt.toIso8601String(), 'examId': examId,
        'pausedAt': pausedAt?.toIso8601String(), 'pausedTotal': pausedTotal.inMilliseconds,
      };
  factory ActiveFlight.fromJson(Map<String, Object?> j) => ActiveFlight(
      from: '${j['from']}',
      to: '${j['to']}',
      plannedMin: _int(j['plannedMin']),
      startedAt: DateTime.parse('${j['startedAt']}'),
      examId: j['examId'] as String?,
      pausedAt: j['pausedAt'] == null ? null : DateTime.parse('${j['pausedAt']}'),
      pausedTotal: Duration(milliseconds: _int(j['pausedTotal'])));
}
