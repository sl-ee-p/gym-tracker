/// Rules for the dated automatic backups (plan 2, S1), kept free of Flutter
/// and storage so they can be tested as plain functions.
library;

/// What a backup holds, counted to notice when much of it is suddenly gone.
/// [least] is how many there have to be before that says anything.
enum BackupContent {
  workouts(10),
  food(50),
  habitDays(14),
  weighIns(10),
  measurements(10);

  const BackupContent(this.least);

  final int least;
}

/// One dated copy in `Download/PlateLog/auto/`, as remembered in the index
/// (MediaStore has no listing call, so the app keeps its own list).
class AutoBackupEntry {
  const AutoBackupEntry({
    required this.fileName,
    required this.writtenAt,
    required this.workouts,
    required this.sets,
    required this.weightEntries,
    this.foodEntries,
    this.habitDays,
    this.measurements,
  });

  final String fileName;
  final DateTime writtenAt;
  final int workouts;
  final int sets;
  final int weightEntries;

  /// Not known, rather than none, in an entry from before 1.43.0.
  final int? foodEntries;
  final int? habitDays;
  final int? measurements;

  /// What is known of what it holds.
  Map<BackupContent, int> get contents => {
    BackupContent.workouts: workouts,
    BackupContent.food: ?foodEntries,
    BackupContent.habitDays: ?habitDays,
    BackupContent.weighIns: weightEntries,
    BackupContent.measurements: ?measurements,
  };

  Map<String, Object> toJson() => {
    'fileName': fileName,
    'writtenAt': writtenAt.toIso8601String(),
    'workouts': workouts,
    'sets': sets,
    'weightEntries': weightEntries,
    'foodEntries': ?foodEntries,
    'habitDays': ?habitDays,
    'measurements': ?measurements,
  };

  /// Null for an entry that can't be read, so one bad record never hides
  /// the others.
  static AutoBackupEntry? fromJson(Object? json) {
    if (json is! Map) return null;
    final fileName = json['fileName'];
    final writtenAt = DateTime.tryParse('${json['writtenAt']}');
    if (fileName is! String || writtenAt == null) return null;
    int? known(String key) => json[key] is int ? json[key] as int : null;
    int count(String key) => known(key) ?? 0;
    return AutoBackupEntry(
      fileName: fileName,
      writtenAt: writtenAt,
      workouts: count('workouts'),
      sets: count('sets'),
      weightEntries: count('weightEntries'),
      foodEntries: known('foodEntries'),
      habitDays: known('habitDays'),
      measurements: known('measurements'),
    );
  }
}

/// How many dated copies to keep: the newest [daily] files, plus the newest
/// file of each of the [weekly] most recent ISO weeks that have one.
class BackupRetention {
  const BackupRetention({this.daily = 7, this.weekly = 8});

  final int daily;
  final int weekly;

  /// The file names in [entries] that the policy no longer keeps.
  ///
  /// Weeks are counted among the weeks that have a backup, not back from
  /// today, so a long break never empties the folder: the last copies from
  /// before the break stay until newer ones replace them.
  Set<String> toPrune(List<AutoBackupEntry> entries) {
    final newestFirst = [...entries]
      ..sort((a, b) => b.writtenAt.compareTo(a.writtenAt));
    final keep = <String>{
      for (final entry in newestFirst.take(daily)) entry.fileName,
    };
    final weeksSeen = <String>{};
    for (final entry in newestFirst) {
      if (weeksSeen.length == weekly) break;
      if (weeksSeen.add(isoWeekKey(entry.writtenAt))) keep.add(entry.fileName);
    }
    return {
      for (final entry in entries)
        if (!keep.contains(entry.fileName)) entry.fileName,
    };
  }
}

/// `2026-W53`: the ISO 8601 week [date] falls in. The week belongs to the
/// year of its Thursday, so 1 Jan can be in the previous year's last week
/// and 31 Dec in the next year's first.
String isoWeekKey(DateTime date) {
  // UTC midnight, so a DST change can never shift the day arithmetic.
  final day = DateTime.utc(date.year, date.month, date.day);
  final thursday = day.add(Duration(days: DateTime.thursday - day.weekday));
  final firstOfYear = DateTime.utc(thursday.year);
  final week = thursday.difference(firstOfYear).inDays ~/ 7 + 1;
  return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
}

/// `platelog_2026-12-14.json`, or with [withTime] (`_1804`) for a second copy
/// on the same day that must not replace the first.
String datedBackupFileName(
  DateTime when, {
  bool withTime = false,
  String extension = '.json',
}) {
  String two(int n) => n.toString().padLeft(2, '0');
  final date = '${when.year}-${two(when.month)}-${two(when.day)}';
  final time = withTime ? '_${two(when.hour)}${two(when.minute)}' : '';
  return 'platelog_$date$time$extension';
}

/// What of [previous] looks lost rather than logged in [next]: under half as
/// many, when there were at least [BackupContent.least]. Then nothing is pruned
/// and today's earlier copy is kept, so the good copies survive until the
/// lifter has seen the warning.
Set<BackupContent> shrunkContents(
  Map<BackupContent, int> previous,
  Map<BackupContent, int> next,
) => {
  for (final MapEntry(key: content, value: before) in previous.entries)
    if (next[content] case final now?
        when before >= content.least && now * 2 < before)
      content,
};
