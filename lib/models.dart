// Thin typed views over the API's JSON. No copying, no generated code.

extension type User(Map<String, dynamic> json) {
  int get id => json['id'];
  String get name => json['name'];
  String get role => json['role'];
}

extension type Classroom(Map<String, dynamic> json) {
  int get id => json['id'];
  String get name => json['name'];
  int? get teacherId => json['class_teacher_id'];
}

/// One pupil on one day, as the API's attendance entries describe it.
extension type Entry(Map<String, dynamic> json) {
  String? get status => json['status'];
  String? get time => json['checked_in_at'];
  String? get method => json['method'];
  String? get reason => json['reason'];
  bool get recorded => json['attendance_id'] != null;
}

extension type Pupil(Map<String, dynamic> json) implements Entry {
  int get id => json['student']['id'];
  String get name => json['student']['name'];
  String get studentNo => json['student']['student_no'];
}

extension type DaySheet(Map<String, dynamic> json) {
  DateTime get date => DateTime.parse(json['date']);
  bool get isSchoolDay => json['is_school_day'];
  String get lateCutoff => json['late_cutoff'];
  int count(String status) => json['counts'][status];
  List<Pupil> get pupils => [for (final pupil in json['pupils']) Pupil(pupil)];
}

extension type Child(Map<String, dynamic> json) {
  int get id => json['id'];
  String get name => json['name'];
  String get studentNo => json['student_no'];
  String? get classroom => json['classroom'];
  Entry get today => Entry(json['today']);
}

extension type Day(Map<String, dynamic> json) implements Entry {
  DateTime get date => DateTime.parse(json['date']);
}

extension type Month(Map<String, dynamic> json) {
  int count(String status) => json['counts'][status];
  List<Day> get days => [
    for (final day in (json['days'] as List).reversed) Day(day),
  ];
}

extension type PbdRecord(Map<String, dynamic> json) {
  String get subject => json['subject']['name'];
  int get level => json['tp_level'];
  String? get comment => json['comment'];
}

extension type Activity(Map<String, dynamic> json) {
  String get title => json['title'];
  String get level => json['level'];
  DateTime get heldOn => DateTime.parse(json['held_on']);
  String? get achievement => json['pivot']?['achievement'];
}

const statusOrder = ['present', 'late', 'absent', 'not_yet'];

String statusLabel(String? status) => switch (status) {
  'present' => 'Present',
  'late' => 'Late',
  'absent' => 'Absent',
  'not_yet' => 'Not yet',
  _ => 'No school',
};

String methodLabel(String? method) => switch (method) {
  'qr' => 'QR scan',
  'manual' => 'marked by the teacher',
  _ => '',
};

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

/// "07:28:41" or "07:28" to "7:28 AM", like the web.
String clock(String? time) {
  if (time == null || time.length < 5) return '';
  final hour = int.parse(time.substring(0, 2));
  final twelve = hour % 12 == 0 ? 12 : hour % 12;
  return '$twelve:${time.substring(3, 5)} ${hour < 12 ? 'AM' : 'PM'}';
}

String longDate(DateTime date) =>
    '${_weekdays[date.weekday - 1]} ${date.day} ${_months[date.month - 1]}';

String shortDate(DateTime date) =>
    '${_weekdays[date.weekday - 1].substring(0, 3)} ${date.day} ${_months[date.month - 1].substring(0, 3)}';

String fullDate(DateTime date) =>
    '${date.day} ${_months[date.month - 1].substring(0, 3)} ${date.year}';

String monthName(DateTime date) => '${_months[date.month - 1]} ${date.year}';

String apiMonth(DateTime date) =>
    '${date.year}-${date.month.toString().padLeft(2, '0')}';
