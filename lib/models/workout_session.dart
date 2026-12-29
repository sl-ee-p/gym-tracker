class WorkoutSession {
  int? id;
  DateTime date;
  String? name;
  int? categoryId;
  String? notes;
  Duration? duration;
  bool isCompleted;

  /// The template this workout was started from (schema v15), if any. A
  /// deleted template leaves a dangling id, which readers ignore.
  int? templateId;
  
  WorkoutSession({
    this.id,
    required this.date,
    this.name,
    this.categoryId,
    this.notes,
    this.duration,
    this.isCompleted = false,
    this.templateId,
  });
  
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'date': date.toIso8601String(),
      'name': name,
      'categoryId': categoryId,
      'notes': notes,
      'duration': duration?.inMinutes,
      'isCompleted': isCompleted ? 1 : 0,
      'templateId': templateId,
    };
  }
  
  factory WorkoutSession.fromMap(Map<String, dynamic> map) {
    return WorkoutSession(
      id: map['id']?.toInt(),
      date: DateTime.parse(map['date']),
      name: map['name'],
      categoryId: map['categoryId']?.toInt(),
      notes: map['notes'],
      duration: map['duration'] != null ? Duration(minutes: map['duration']) : null,
      isCompleted: map['isCompleted'] == 1,
      templateId: map['templateId']?.toInt(),
    );
  }
  
  WorkoutSession copyWith({
    int? id,
    DateTime? date,
    String? name,
    int? categoryId,
    String? notes,
    Duration? duration,
    bool? isCompleted,
    int? templateId,
    // `copyWith(name: null)` keeps the old value, so clearing one (an
    // emptied Rename or Notes dialog) has to be asked for.
    bool clearName = false,
    bool clearNotes = false,
  }) {
    return WorkoutSession(
      id: id ?? this.id,
      date: date ?? this.date,
      name: clearName ? null : (name ?? this.name),
      categoryId: categoryId ?? this.categoryId,
      notes: clearNotes ? null : (notes ?? this.notes),
      duration: duration ?? this.duration,
      isCompleted: isCompleted ?? this.isCompleted,
      templateId: templateId ?? this.templateId,
    );
  }
  
  String get formattedDuration {
    if (duration == null) return '--';
    final clamped = duration!.isNegative ? Duration.zero : duration!;
    final hours = clamped.inHours;
    final minutes = clamped.inMinutes % 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    } else {
      return '${minutes}m';
    }
  }
}