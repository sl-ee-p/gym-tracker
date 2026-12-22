class WorkoutTemplate {
  int? id;
  String name;
  int? categoryId;
  String? notes;
  List<int> exerciseIds;

  /// Parallel array to [exerciseIds]. A `null` entry means that exercise is
  /// standalone; a non-null entry equal to another member's entry means
  /// those exercises are grouped together (a superset/circuit) — the shared
  /// value is the group's anchor exerciseId, i.e. one of the ids already in
  /// [exerciseIds]. Defaults to an all-null list the same length as
  /// [exerciseIds] when not supplied, so a template with no groups behaves
  /// exactly as it did before grouping existed.
  List<int?> exerciseGroupIds;

  /// Parallel to [exerciseIds]: the working sets planned for each exercise
  /// (schema v15), null when not set. Defaults to all null.
  List<int?> setCounts;

  /// Position in the templates list and the rotation (schema v15). Null
  /// until the list is reordered; then nulls sort last, newest first.
  int? sortOrder;
  DateTime createdDate;

  WorkoutTemplate({
    this.id,
    required this.name,
    this.categoryId,
    this.notes,
    this.exerciseIds = const [],
    List<int?>? exerciseGroupIds,
    List<int?>? setCounts,
    this.sortOrder,
    required this.createdDate,
  })  : exerciseGroupIds =
            exerciseGroupIds ?? List<int?>.filled(exerciseIds.length, null),
        setCounts = setCounts ?? List<int?>.filled(exerciseIds.length, null);

  /// The planned working sets for [exerciseId], or null.
  int? setCountFor(int exerciseId) {
    final i = exerciseIds.indexOf(exerciseId);
    return i >= 0 && i < setCounts.length ? setCounts[i] : null;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'categoryId': categoryId,
        'notes': notes,
        'exerciseIds': exerciseIds.join(','),
        // Same comma-joined-text convention as exerciseIds, except a null
        // entry is encoded as an empty segment (e.g. ",5,5" for
        // [null, 5, 5]) rather than omitted, so position is preserved.
        'exerciseGroupIds':
            exerciseGroupIds.map((groupId) => groupId?.toString() ?? '').join(','),
        // Same encoding as exerciseGroupIds; all null is stored as NULL.
        'setCounts': setCounts.every((count) => count == null)
            ? null
            : setCounts.map((count) => count?.toString() ?? '').join(','),
        'sortOrder': sortOrder,
        'createdDate': createdDate.toIso8601String(),
      };

  factory WorkoutTemplate.fromMap(Map<String, dynamic> map) {
    List<String> column(String name) {
      final raw = map[name] as String?;
      return raw == null || raw.isEmpty ? const [] : raw.split(',');
    }

    int? at(List<String> values, int i) =>
        i < values.length ? int.tryParse(values[i].trim()) : null;

    final ids = column('exerciseIds');
    final groups = column('exerciseGroupIds');
    final counts = column('setCounts');
    // The three columns are parallel: an entry that can't be read takes its
    // group and set count with it. Groups absent (pre-v7 row) or too short
    // read as null, so every exercise has an entry to look up by index.
    final valid = [
      for (var i = 0; i < ids.length; i++)
        if (at(ids, i) != null) i,
    ];
    final exerciseIds = [for (final i in valid) at(ids, i)!];
    final exerciseGroupIds = [for (final i in valid) at(groups, i)];
    final setCounts =
        counts.isEmpty ? null : [for (final i in valid) at(counts, i)];

    return WorkoutTemplate(
      id: map['id']?.toInt(),
      name: map['name'] ?? '',
      categoryId: map['categoryId']?.toInt(),
      notes: map['notes'],
      exerciseIds: exerciseIds,
      exerciseGroupIds: exerciseGroupIds,
      setCounts: setCounts,
      sortOrder: map['sortOrder']?.toInt(),
      createdDate: DateTime.parse(map['createdDate']),
    );
  }

  /// This template with its editable fields replaced, keeping [id] and
  /// [createdDate]. Unlike [copyWith], null [categoryId] / [notes] clear them.
  WorkoutTemplate edited({
    required String name,
    required int? categoryId,
    required String? notes,
    required List<int> exerciseIds,
    required List<int?> exerciseGroupIds,
    required List<int?> setCounts,
  }) =>
      WorkoutTemplate(
        id: id,
        name: name,
        categoryId: categoryId,
        notes: notes,
        exerciseIds: exerciseIds,
        exerciseGroupIds: exerciseGroupIds,
        setCounts: setCounts,
        sortOrder: sortOrder,
        createdDate: createdDate,
      );

  WorkoutTemplate copyWith({
    int? id, String? name, int? categoryId, String? notes,
    List<int>? exerciseIds, List<int?>? exerciseGroupIds, DateTime? createdDate,
    List<int?>? setCounts, int? sortOrder,
  }) => WorkoutTemplate(
        id: id ?? this.id,
        name: name ?? this.name,
        categoryId: categoryId ?? this.categoryId,
        notes: notes ?? this.notes,
        exerciseIds: exerciseIds ?? this.exerciseIds,
        exerciseGroupIds: exerciseGroupIds ?? this.exerciseGroupIds,
        setCounts: setCounts ?? this.setCounts,
        sortOrder: sortOrder ?? this.sortOrder,
        createdDate: createdDate ?? this.createdDate,
      );

  /// Groups of 2+ exerciseIds that should become a superset/circuit, in
  /// template order. A would-be group left with fewer than 2 valid members
  /// is omitted.
  List<List<int>> get exerciseGroups {
    final membersByAnchor = <int, List<int>>{};
    final anchorOrder = <int>[];

    for (var i = 0; i < exerciseIds.length; i++) {
      final anchor = i < exerciseGroupIds.length ? exerciseGroupIds[i] : null;
      if (anchor == null) continue;
      if (!membersByAnchor.containsKey(anchor)) anchorOrder.add(anchor);
      membersByAnchor.putIfAbsent(anchor, () => []).add(exerciseIds[i]);
    }

    return [
      for (final anchor in anchorOrder)
        if (membersByAnchor[anchor]!.length >= 2) membersByAnchor[anchor]!,
    ];
  }
}
