import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:home_widget/home_widget.dart';

import '../l10n/app_locale.dart';
import '../models/user_profile.dart';
import '../theme/app_theme.dart';
import '../utils/app_date.dart';
import '../widgets/home_widget_habits_canvas.dart';
import '../widgets/home_widget_heatmap_canvas.dart';
import 'workout_repository.dart';

typedef _Drawing = ({Object from, Future<void> Function() draw});

/// The colours a widget is drawn with: the app's own setting.
typedef WidgetLook = ({
  ThemeMode mode,
  int? accentLight,
  int? accentDark,
  int? highlightLight,
  int? highlightDark,
});

/// One of the home-screen widgets: its picture, and what the provider on the
/// Kotlin side (`PictureWidgetProvider`) reads beside it. The keys must match
/// the ones there.
enum _Picture {
  heatmap('hw_heatmap', 'hw', 'HeatmapWidgetProvider'),
  habits('hw_habits', 'hw_habits', 'HabitsWidgetProvider');

  const _Picture(this.id, this.colors, this._provider);

  final String id;

  /// Before the names of the card's colours.
  final String colors;
  final String _provider;

  String get imageKey => '${id}_image';

  /// "1" when there is a second picture, ending in [darkSuffix], and the
  /// widget turns with the phone's theme by itself.
  String get pairKey => '${id}_pair';

  /// What the picture says, for a screen reader.
  String get textKey => '${id}_text';

  /// Fully qualified, not the short name. home_widget resolves a short
  /// `androidName` against the *applicationId*, which equals the namespace
  /// today but would silently break the day a flavour adds a suffix.
  String get provider => 'com.slp.platelog.$_provider';

  static const darkSuffix = '_dark';
}

/// What of one widget is drawn, being drawn and waiting to be.
class _Desk {
  /// What the image now in place was drawn from.
  Object? drawn;

  /// Two drawings at once would write one file, and the older could land
  /// last: the newest asked for meanwhile waits here.
  bool isDrawing = false;
  _Drawing? next;
}

/// Keeps the images of the Android home-screen widgets up to date.
///
/// Follows BackupService's shape: all-static, and it never throws. A widget
/// that fails to refresh must not be able to fail the workout that triggered
/// it, so every path here logs and returns.
class HomeWidgetService {
  const HomeWidgetService._();

  static final WorkoutRepository _workoutRepository = WorkoutRepository();

  static final _desks = {
    for (final picture in _Picture.values) picture: _Desk(),
  };

  /// Renders the heatmap and pushes it to any placed widget, unless that
  /// would draw what is there already: this runs on every return to the app,
  /// and the drawing took that moment's first frames.
  ///
  /// [workoutDays] is the same set the dashboard card draws — callers that
  /// already have ProgressProvider loaded should pass it rather than making
  /// this re-query.
  static Future<void> refresh({
    required Set<DateTime> workoutDays,
    required int workoutsThisWeek,
    required int weeklyGoal,
    required ThemeMode themeMode,
    int? accentLight,
    int? accentDark,
    int? highlightLight,
    int? highlightDark,
  }) async {
    // defaultTargetPlatform rather than dart:io, so `flutter test` on any
    // desktop short-circuits cleanly instead of reaching for a channel.
    if (defaultTargetPlatform != TargetPlatform.android) return;

    final days = workoutDays.map(epochDay).toList()..sort();
    final look = (
      mode: themeMode,
      accentLight: accentLight,
      accentDark: accentDark,
      highlightLight: highlightLight,
      highlightDark: highlightDark,
    );
    await _redraw(
      _Picture.heatmap,
      look: look,
      from: (
        days.join(','),
        epochDay(DateTime.now()),
        workoutsThisWeek,
        weeklyGoal,
      ),
      size: HomeWidgetHeatmapCanvas.logicalSize,
      canvas: (theme) => HomeWidgetHeatmapCanvas(
        theme: theme,
        workoutDays: workoutDays,
        workoutsThisWeek: workoutsThisWeek,
        weeklyGoal: weeklyGoal,
      ),
    );
  }

  /// The habits widget, the same way. The Body screen's data decides what is
  /// on it: `HabitsWidgetSync`.
  static Future<void> refreshHabits(HabitsGlance glance, WidgetLook look) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    await _redraw(
      _Picture.habits,
      look: look,
      from: glance.identity,
      text: glance.spoken,
      size: HomeWidgetHabitsCanvas.logicalSize,
      canvas: (theme) => HomeWidgetHabitsCanvas(theme: theme, glance: glance),
    );
  }

  /// Whether a habits widget is on the home screen. False when Android
  /// doesn't say.
  static Future<bool> hasHabitsWidget() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      final placed = await HomeWidget.getInstalledWidgets();
      return placed.any(
        (widget) =>
            widget.androidClassName?.endsWith(_Picture.habits._provider) ??
            false,
      );
    } catch (e) {
      debugPrint('Error looking for the habits widget: $e');
      return false;
    }
  }

  static Future<void> _redraw(
    _Picture picture, {
    required WidgetLook look,
    required Object from,
    required Size size,
    required Widget Function(ThemeData theme) canvas,
    String text = '',
  }) async {
    final desk = _desks[picture]!;
    final whole = (
      from,
      look,
      AppLocale.l10n.localeName,
      _devicePixelRatio(),
    );
    desk.next = (
      from: whole,
      draw: () => _draw(picture, whole, look, size, canvas, text),
    );
    if (desk.isDrawing) return;
    desk.isDrawing = true;
    try {
      for (var next = desk.next; next != null; next = desk.next) {
        desk.next = null;
        if (next.from == desk.drawn) continue;
        desk.drawn = null;
        await next.draw();
      }
    } finally {
      desk.isDrawing = false;
    }
  }

  static Future<void> _draw(
    _Picture picture,
    Object from,
    WidgetLook look,
    Size size,
    Widget Function(ThemeData theme) canvas,
    String text,
  ) async {
    try {
      final themes = themesFor(look);
      for (final (i, theme) in themes.indexed) {
        final suffix = i == 0 ? '' : _Picture.darkSuffix;
        await _saveFrameColors(picture, theme, suffix);
        await HomeWidget.renderFlutterWidget(
          canvas(theme),
          key: '${picture.imageKey}$suffix',
          logicalSize: size,
          // Passed explicitly rather than relying on the package default,
          // which moved between releases. Capped at 3: beyond that the bitmap
          // crosses 2 MB and starts risking a TransactionTooLargeException in
          // heavier launchers, for no visible gain.
          pixelRatio: _devicePixelRatio().clamp(1.0, 3.0),
        );
      }
      await HomeWidget.saveWidgetData<String>(picture.textKey, text);
      // Last: from here on the provider looks for the second picture.
      await HomeWidget.saveWidgetData<String>(
        picture.pairKey,
        themes.length > 1 ? '1' : '0',
      );

      await HomeWidget.updateWidget(qualifiedAndroidName: picture.provider);
      _desks[picture]!.drawn = from;
    } catch (e) {
      debugPrint('Error refreshing home widget: $e');
    }
  }

  /// The card colours the native provider tints its rounded background and
  /// hairline border with — the same two the app's `Card` uses, so the widget
  /// and the dashboard read as the same surface.
  ///
  /// Stored as decimal strings rather than ints on purpose: an ARGB value
  /// with a full alpha byte exceeds 32-bit signed range, so it crosses the
  /// platform channel as an Int on some values and a Long on others, and
  /// SharedPreferences then throws a ClassCastException on whichever one the
  /// Kotlin side didn't expect.
  static Future<void> _saveFrameColors(
    _Picture picture,
    ThemeData theme,
    String suffix,
  ) async {
    final colors = theme.colorScheme;
    for (final (name, color) in [
      ('background', colors.surfaceContainerLow),
      // Matches AppTheme's cardTheme border, which is outlineVariant at 60%.
      // Opaque here: the drawable's own stroke has the 60%, and a tint
      // leaves its alpha alone.
      ('border', colors.outlineVariant),
      // Only the "open the app to load" placeholder uses this, but it sits on
      // the tinted card, so it has to come from the same theme rather than
      // from the system's night qualifier.
      ('text', colors.onSurfaceVariant),
    ]) {
      await HomeWidget.saveWidgetData<String>(
        '${picture.colors}_${name}_color$suffix',
        '${color.toARGB32()}',
      );
    }
  }

  /// The escape hatch for callers with no provider in scope — app start
  /// before the dashboard has ever been built. Reuses the same repository
  /// query the heatmap already runs; no widget-specific SQL.
  static Future<void> refreshFromDatabase(UserProfile? profile) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;

    try {
      final now = DateTime.now();
      final dates =
          await _workoutRepository.getWorkoutDates(start: addDays(now, -365));
      final weekStart = startOfWeek(now);
      final thisWeek = await _workoutRepository.countCompletedWorkouts(
        start: weekStart,
        end: addDays(weekStart, 7),
      );

      await refresh(
        workoutDays: dates.toSet(),
        workoutsThisWeek: thisWeek,
        weeklyGoal: profile?.weeklyWorkoutGoal ?? 3,
        themeMode: _themeModeOf(profile?.themeMode),
        accentLight: profile?.accentColorLight,
        accentDark: profile?.accentColorDark,
        highlightLight: profile?.highlightColorLight,
        highlightDark: profile?.highlightColorDark,
      );
    } catch (e) {
      debugPrint('Error refreshing home widget from database: $e');
    }
  }

  /// Whether the launcher can offer an "add to home screen" prompt.
  static Future<bool> isPinSupported() async {
    if (defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await HomeWidget.isRequestPinWidgetSupported() ?? false;
    } catch (e) {
      debugPrint('Error checking widget pin support: $e');
      return false;
    }
  }

  /// Offers one of the two widgets to the home screen.
  static Future<void> requestPin({bool habits = false}) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final picture = habits ? _Picture.habits : _Picture.heatmap;
    try {
      await HomeWidget.requestPinWidget(qualifiedAndroidName: picture.provider);
    } catch (e) {
      debugPrint('Error requesting widget pin: $e');
    }
  }

  /// The themes the PNGs are baked with.
  ///
  /// They follow the *app's* setting rather than the system's: someone who has
  /// explicitly forced Light in Settings would find a dark widget
  /// inconsistent. [ThemeMode.system] is both, light first: Android shows the
  /// one that goes with the phone's theme, at once and with the app closed.
  @visibleForTesting
  static List<ThemeData> themesFor(WidgetLook look) {
    Color? color(int? value) => value == null ? null : Color(value);
    return [
      if (look.mode != ThemeMode.dark)
        AppTheme.light(
          accent: color(look.accentLight),
          highlight: color(look.highlightLight),
        ),
      if (look.mode != ThemeMode.light)
        AppTheme.dark(
          accent: color(look.accentDark),
          highlight: color(look.highlightDark),
        ),
    ];
  }

  static ThemeMode _themeModeOf(String? stored) => switch (stored) {
        'light' => ThemeMode.light,
        'dark' => ThemeMode.dark,
        _ => ThemeMode.system,
      };

  static double _devicePixelRatio() =>
      WidgetsBinding.instance.platformDispatcher.implicitView?.devicePixelRatio ??
      3.0;
}

