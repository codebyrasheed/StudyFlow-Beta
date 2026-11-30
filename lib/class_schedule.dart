/// A recurring class definition. Dates are stored as local calendar dates and
/// times as minutes after local midnight, so recurrence never depends on UTC.
enum ClassPriority { high, medium, low }

class ClassSchedule {
  final String id;
  final String name;
  final String classroom;
  final int startMinutes;
  final int endMinutes;
  final List<int> weekdays; // DateTime weekday values: Monday=1 ... Saturday=6.
  final ClassPriority priority;
  final DateTime startDate;
  final DateTime endDate;

  ClassSchedule({
    required this.id,
    required this.name,
    required this.classroom,
    required this.startMinutes,
    required this.endMinutes,
    required List<int> weekdays,
    required this.priority,
    required DateTime startDate,
    required DateTime endDate,
  })  : weekdays =
            (weekdays.where((day) => day >= 1 && day <= 6).toSet().toList()
              ..sort()),
        startDate = _localDate(startDate),
        endDate = _localDate(endDate);

  bool get hasValidTimeRange =>
      startMinutes >= 0 && endMinutes <= 1440 && startMinutes < endMinutes;

  bool occursOn(DateTime localDate) {
    final day = _localDate(localDate);
    return !day.isBefore(startDate) &&
        !day.isAfter(endDate) &&
        weekdays.contains(day.weekday);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'classroom': classroom,
        'startMinutes': startMinutes,
        'endMinutes': endMinutes,
        'weekdays': weekdays,
        'priority': priority.name,
        'startDate': _dateString(startDate),
        'endDate': _dateString(endDate),
      };

  factory ClassSchedule.fromJson(Map<String, dynamic> json) {
    final priorityName = json['priority'];
    final priority = ClassPriority.values.firstWhere(
      (item) => item.name == priorityName,
      orElse: () => ClassPriority.medium,
    );
    return ClassSchedule(
      id: json['id'] as String,
      name: json['name'] as String,
      classroom: (json['classroom'] ?? '').toString(),
      startMinutes: json['startMinutes'] as int,
      endMinutes: json['endMinutes'] as int,
      weekdays: (json['weekdays'] as List).whereType<int>().toList(),
      priority: priority,
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: DateTime.parse(json['endDate'] as String),
    );
  }
}

List<ClassSchedule> classesForDate(
  Iterable<ClassSchedule> schedules,
  DateTime localDate,
) =>
    schedules.where((schedule) => schedule.occursOn(localDate)).toList()
      ..sort((a, b) {
        final byTime = a.startMinutes.compareTo(b.startMinutes);
        return byTime != 0 ? byTime : a.name.compareTo(b.name);
      });

bool classSchedulesOverlap(ClassSchedule first, ClassSchedule second) {
  if (first.id == second.id ||
      !first.hasValidTimeRange ||
      !second.hasValidTimeRange ||
      first.startMinutes >= second.endMinutes ||
      second.startMinutes >= first.endMinutes) {
    return false;
  }
  final overlapStart = first.startDate.isAfter(second.startDate)
      ? first.startDate
      : second.startDate;
  final overlapEnd =
      first.endDate.isBefore(second.endDate) ? first.endDate : second.endDate;
  if (overlapEnd.isBefore(overlapStart)) return false;
  final commonWeekdays =
      first.weekdays.toSet().intersection(second.weekdays.toSet());
  for (var offset = 0; offset < 7; offset++) {
    final candidate = overlapStart.add(Duration(days: offset));
    if (candidate.isAfter(overlapEnd)) break;
    if (commonWeekdays.contains(candidate.weekday)) return true;
  }
  return false;
}

DateTime _localDate(DateTime date) => DateTime(date.year, date.month, date.day);

String _dateString(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
