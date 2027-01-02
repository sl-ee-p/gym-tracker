import 'dart:ui' show Locale;

import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../models/body_settings.dart';
import '../models/exercise.dart';
import '../models/exercise_set.dart';
import '../models/workout_session.dart';
import '../utils/app_date.dart';
import '../utils/weight_format.dart';
import 'body_report.dart';
import 'exercise_repository.dart';
import 'workout_repository.dart';
import '../l10n/app_locale.dart';
import '../l10n/load_format.dart';
import '../l10n/workout_title.dart';
import '../utils/workout_naming.dart';
import 'workout_template_repository.dart';

/// What the report is made of, for the isolate that lays it out.
typedef _ReportData = ({
  Locale locale,
  DateTime? from,
  DateTime to,
  List<WorkoutSession> completed,
  Map<int, List<ExerciseSet>> setsByWorkout,
  Map<int, Exercise> exercisesById,
  WorkoutNamer namer,
  String weightUnit,
  List<ReportLine>? body,
});

/// How far back a report goes.
enum ReportPeriod {
  days30(30),
  days90(90),
  year(365),
  all(null);

  const ReportPeriod(this.days);

  /// Today included; null is everything.
  final int? days;

  /// The first day of it.
  DateTime? from(DateTime now) => switch (days) {
        null => null,
        final days => addDays(startOfDay(now), 1 - days),
      };
}

/// Builds the printable workout-history report.
///
/// Uses only the PDF standard fonts (Helvetica) rather than embedding a
/// typeface, which keeps the generated file small and adds no font assets.
/// The trade-off is Latin-1 coverage only, so any character outside it is
/// stripped by [_ascii] instead of rendering as a blank box.
class PdfReportService {
  const PdfReportService._();

  static final _workoutRepository = WorkoutRepository();
  static final _exerciseRepository = ExerciseRepository();

  /// How many completed workouts each period has.
  static Future<Map<ReportPeriod, int>> countWorkouts() async {
    final now = DateTime.now();
    return {
      for (final period in ReportPeriod.values)
        period:
            (await _workoutRepository.countWorkoutsByMonth(
              HistoryQuery(from: period.from(now)),
            )).values.fold(0, (a, b) => a + b),
    };
  }

  /// Generates the report for the completed workouts of [period]. With
  /// [body], also what the weight, the girths and the average day did in it,
  /// or from the first workout on when it is everything.
  static Future<Uint8List> buildWorkoutHistoryReport({
    required String weightUnit,
    ReportPeriod period = ReportPeriod.all,
    BodySettings? body,
  }) async {
    final today = DateTime.now();
    final from = period.from(today);
    final completed = await _workoutRepository
        .searchWorkouts(HistoryQuery(from: from), limit: -1);
    final exercises = await _exerciseRepository.getAllExercises();
    final namer = workoutNamerFor(
      templates: await WorkoutTemplateRepository().getAllTemplates(),
      exercises: exercises,
      categories: await _exerciseRepository.getAllCategories(),
    );
    final exercisesById = {
      for (final exercise in exercises)
        if (exercise.id != null) exercise.id!: exercise,
    };

    // One batched query rather than one per workout: this report can cover
    // years of sessions, and the N+1 pattern the history screen uses is already
    // a known performance concern.
    final workoutIds = [
      for (final workout in completed)
        if (workout.id != null) workout.id!,
    ];
    final allSets = await _workoutRepository.getSetsByWorkouts(workoutIds);
    final setsByWorkout = <int, List<ExerciseSet>>{};
    for (final set in allSets) {
      setsByWorkout.putIfAbsent(set.workoutSessionId, () => []).add(set);
    }

    final bodyLines = body == null
        ? null
        : await BodyReport.build(
            // Newest first; without a workout, the last twelve weeks.
            from: from ??
                completed.lastOrNull?.date ??
                today.subtract(const Duration(days: 84)),
            to: today,
            weightUnit: weightUnit,
            settings: body,
          );

    // Laying out and compressing them would freeze the screen.
    return compute(_layOut, (
      locale: AppLocale.current,
      from: from ?? completed.lastOrNull?.date,
      to: today,
      completed: completed,
      setsByWorkout: setsByWorkout,
      exercisesById: exercisesById,
      namer: namer,
      weightUnit: weightUnit,
      body: bodyLines,
    ));
  }

  static Future<Uint8List> _layOut(_ReportData data) {
    AppLocale.setInIsolate(data.locale);
    final (
      locale: _,
      :from,
      :to,
      :completed,
      :setsByWorkout,
      :exercisesById,
      :namer,
      :weightUnit,
      :body,
    ) = data;
    final document = pw.Document(
      title: AppLocale.l10n.pdfDocTitle,
      author: 'PlateLog',
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        header: (context) => context.pageNumber == 1
            ? pw.SizedBox()
            : pw.Container(
                alignment: pw.Alignment.centerRight,
                margin: const pw.EdgeInsets.only(bottom: 12),
                child: pw.Text(_ascii(AppLocale.l10n.pdfTitle),
                    style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600)),
              ),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            _ascii(AppLocale.l10n.pdfPage(context.pageNumber, context.pagesCount)),
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
          ),
        ),
        build: (context) => [
          _title(completed, from, to),
          pw.SizedBox(height: 16),
          _summaryTable(completed, setsByWorkout, exercisesById, weightUnit),
          if (body != null) ...[
            pw.SizedBox(height: 16),
            _bodySection(body),
          ],
          pw.SizedBox(height: 24),
          if (completed.isEmpty)
            pw.Text(
                _ascii(from == null
                    ? AppLocale.l10n.pdfNoWorkouts
                    : AppLocale.l10n.pdfNoneInPeriod),
                style: const pw.TextStyle(fontSize: 11))
          else
            for (final workout in completed)
              ..._workoutSection(
                workout,
                setsByWorkout[workout.id] ?? const [],
                exercisesById,
                namer,
                weightUnit,
              ),
        ],
      ),
    );

    return document.save();
  }

  static pw.Widget _title(
    List<WorkoutSession> workouts,
    DateTime? from,
    DateTime to,
  ) {
    final generated = DateTime.now();
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(_ascii(AppLocale.l10n.pdfTitle),
            style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 4),
        if (from != null)
          pw.Text(
            _ascii(AppLocale.l10n.pdfCovers(_date(from), _date(to))),
            style: const pw.TextStyle(fontSize: 12),
          ),
        pw.SizedBox(height: 2),
        pw.Text(
          _ascii(AppLocale.l10n.pdfGenerated(_date(generated), workouts.length)),
          style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
        ),
      ],
    );
  }

  static pw.Widget _summaryTable(
    List<WorkoutSession> workouts,
    Map<int, List<ExerciseSet>> setsByWorkout,
    Map<int, Exercise> exercisesById,
    String weightUnit,
  ) {
    var totalSets = 0;
    var totalVolumeKg = 0.0;
    var totalMinutes = 0;
    for (final workout in workouts) {
      final sets = setsByWorkout[workout.id] ?? const [];
      // Working sets, as Analytics counts them (P2-M3, D2).
      totalSets += sets.where((set) => set.countsAsSet).length;
      for (final set in sets) {
        // Warm-ups are excluded from volume everywhere else in the app; the
        // report has to agree or the numbers won't reconcile.
        if (set.isWarmup) continue;
        totalVolumeKg += set.volumeFor(
          exercisesById[set.exerciseId]?.loadType ?? LoadType.external,
        );
      }
      totalMinutes += workout.duration?.inMinutes ?? 0;
    }

    return pw.Row(
      children: [
        _statBox(_ascii(AppLocale.l10n.analyticsWorkouts), '${workouts.length}'),
        _statBox(_ascii(AppLocale.l10n.detailSets), '$totalSets'),
        _statBox(_ascii(AppLocale.l10n.metricVolume), formatWeight(totalVolumeKg, unit: weightUnit)),
        _statBox(_ascii(AppLocale.l10n.pdfTime), _ascii(AppLocale.l10n.durationHoursMinutes((totalMinutes / 60).floor(), totalMinutes % 60))),
      ],
    );
  }

  /// Two columns of what the body and the habits did.
  static pw.Widget _bodySection(List<ReportLine> lines) {
    pw.Widget cell(ReportLine? line) => pw.Expanded(
          child: line == null
              ? pw.SizedBox()
              : pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 2),
                  child: pw.Row(children: [
                    pw.Expanded(
                      child: pw.Text(_ascii(line.label),
                          style: const pw.TextStyle(
                              fontSize: 10, color: PdfColors.grey700)),
                    ),
                    pw.Text(_ascii(line.value),
                        style: const pw.TextStyle(fontSize: 10)),
                  ]),
                ),
        );
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(_ascii(AppLocale.l10n.pdfBodyTitle),
            style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
        pw.SizedBox(height: 6),
        if (lines.isEmpty)
          pw.Text(_ascii(AppLocale.l10n.pdfBodyEmpty),
              style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600)),
        for (var i = 0; i < lines.length; i += 2)
          pw.Row(children: [
            cell(lines[i]),
            pw.SizedBox(width: 24),
            cell(i + 1 < lines.length ? lines[i + 1] : null),
          ]),
      ],
    );
  }

  static pw.Widget _statBox(String label, String value) {
    return pw.Expanded(
      child: pw.Container(
        margin: const pw.EdgeInsets.only(right: 8),
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: PdfColors.grey100,
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(_ascii(label),
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
            pw.SizedBox(height: 2),
            pw.Text(_ascii(value),
                style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  static List<pw.Widget> _workoutSection(
    WorkoutSession workout,
    List<ExerciseSet> sets,
    Map<int, Exercise> exercisesById,
    WorkoutNamer namer,
    String weightUnit,
  ) {
    // In the order they were done, like the workout's own page.
    final byExercise = <int, List<ExerciseSet>>{};
    for (final set in [...sets]..sort(ExerciseSet.byTimeLogged)) {
      byExercise.putIfAbsent(set.exerciseId, () => []).add(set);
    }

    // Direct children of MultiPage so the table can span page breaks instead
    // of throwing or looping on workouts taller than one page.
    return [
      pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Expanded(
            child: pw.Text(
              _ascii(workoutDisplayName(
                  AppLocale.l10n, namer, workout, sets)),
              style: pw.TextStyle(
                  fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
          ),
          pw.Text(
            _date(workout.date),
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700),
          ),
        ],
      ),
      if (workout.duration != null)
        pw.Text(
          _ascii(AppLocale.l10n.durationMinutes(workout.duration!.inMinutes)),
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey600),
        ),
      pw.SizedBox(height: 6),
      if (byExercise.isEmpty)
        pw.Text(_ascii(AppLocale.l10n.pdfNoSets),
            style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey600))
      else
        pw.TableHelper.fromTextArray(
          cellStyle: const pw.TextStyle(fontSize: 9),
          headerStyle: pw.TextStyle(
              fontSize: 9, fontWeight: pw.FontWeight.bold),
          headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
          cellAlignment: pw.Alignment.centerLeft,
          columnWidths: {
            0: const pw.FlexColumnWidth(3),
            1: const pw.FlexColumnWidth(1),
            2: const pw.FlexColumnWidth(1.4),
            3: const pw.FlexColumnWidth(1),
            4: const pw.FlexColumnWidth(1.2),
          },
          headers: [
            for (final h in [
              AppLocale.l10n.pdfColExercise,
              AppLocale.l10n.pdfColSet,
              AppLocale.l10n.setWeight,
              AppLocale.l10n.setReps,
              AppLocale.l10n.pdfColNote,
            ])
              _ascii(h),
          ],
          data: [
            for (final entry in byExercise.entries)
              for (var i = 0; i < entry.value.length; i++)
                _setRow(
                  exerciseName: i == 0
                      ? (exercisesById[entry.key]?.name ??
                          AppLocale.l10n.commonDeletedExercise)
                      : '',
                  set: entry.value[i],
                  number: entry.value.numberOf(entry.value[i]),
                  weightUnit: weightUnit,
                  loadType: exercisesById[entry.key]?.loadType ??
                      LoadType.external,
                ),
          ],
        ),
      if (workout.notes != null && workout.notes!.trim().isNotEmpty) ...[
        pw.SizedBox(height: 4),
        pw.Text(
          _ascii(workout.notes!.trim()),
          style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
        ),
      ],
      pw.SizedBox(height: 18),
    ];
  }

  static List<String> _setRow({
    required String exerciseName,
    required ExerciseSet set,
    required int number,
    required String weightUnit,
    LoadType loadType = LoadType.external,
  }) {
    final markers = [
      if (set.isWarmup) AppLocale.l10n.pdfWarmup,
      if (set.isPersonalRecord) 'PR',
      if (set.rpe != null) 'RPE ${formatRpe(set.rpe!)}',
    ];
    return [
      _ascii(exerciseName),
      set.isWarmup ? 'W' : set.continuesSet ? '+' : '$number',
      switch ((set.weight, set.duration)) {
        (null, null) => '-',
        (null, _) => set.formattedDuration,
        (final weight?, final duration) => _ascii([
            formatLoad(weight, unit: weightUnit, type: loadType),
            if (duration != null) set.formattedDuration,
          ].join(', ')),
      },
      set.reps == null
          ? '-'
          : (set.hasPartialReps
              ? '${set.reps} +${set.partialReps}'
              : '${set.reps}'),
      _ascii([
        ...markers,
        if (set.notes != null && set.notes!.trim().isNotEmpty) set.notes!.trim(),
      ].join(' · ')),
    ];
  }

  static String _date(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/'
      '${date.month.toString().padLeft(2, '0')}/${date.year}';

  /// Drops characters the built-in Helvetica can't encode.
  ///
  /// The PDF standard fonts are Latin-1 only. Without this, an exercise name
  /// or note containing anything outside that range throws during save, so a
  /// single emoji in a note would fail the whole export.
  ///
  /// The quotes and dashes a phone keyboard types on its own become their
  /// plain forms ("l’ultima" must not print as "lultima"), and a line break
  /// becomes a space.
  @visibleForTesting
  static String printable(String value) => _ascii(value);

  static String _ascii(String value) {
    final buffer = StringBuffer();
    for (final rune in value.runes) {
      switch (rune) {
        case 0x0A:
          buffer.write(' ');
        case 0x2018 || 0x2019:
          buffer.write("'");
        case 0x201C || 0x201D:
          buffer.write('"');
        case 0x2013 || 0x2014 || 0x2022 || 0x2212:
          buffer.write('-');
        case 0x2026:
          buffer.write('...');
        case >= 0x20 && < 0x7F || >= 0xA0 && <= 0xFF:
          buffer.writeCharCode(rune);
      }
    }
    return buffer.toString();
  }
}
