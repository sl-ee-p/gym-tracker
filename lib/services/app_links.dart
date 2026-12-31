import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';

/// A page that opens from outside the app: from a shortcut on the app's icon
/// or a tap on a home-screen widget. The address is `gymtracker://<name>`.
enum AppLink {
  workout,
  weight,
  food,
  body,
  heatmap;

  /// The one [address] names, or null: an old or a made-up address opens the
  /// app and nothing else.
  static AppLink? parse(String? address) {
    final uri = Uri.tryParse(address ?? '');
    if (uri == null || uri.scheme != 'gymtracker') return null;
    return AppLink.values.asNameMap()[uri.host];
  }

  /// What names the page's route, so that the same link twice doesn't open it
  /// twice ([OpenPages]).
  RouteSettings get route => RouteSettings(name: 'link/$name');
}

/// Reads the links Android hands to `MainActivity.kt`, and puts the shortcuts
/// on the app's icon.
///
/// The activity keeps a link until it is asked for ([take]), so none is lost
/// while the app starts, and none opens twice. Only Home asks: with the safe
/// mode or an error on screen a link waits.
class AppLinks {
  const AppLinks._();

  static const _channel = MethodChannel('com.slp.platelog/links');

  /// The link that started the app or came in since, once; null when there is
  /// none.
  static Future<AppLink?> take() async {
    if (defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return AppLink.parse(await _channel.invokeMethod<String>('take'));
    } catch (e) {
      debugPrint('Could not read the link: $e');
      return null;
    }
  }

  /// Calls [onArrived] when a link comes in while the app runs; null stops it.
  static void listen(VoidCallback? onArrived) {
    _channel.setMethodCallHandler(
      onArrived == null
          ? null
          : (call) async {
              if (call.method == 'arrived') onArrived();
            },
    );
  }

  /// Puts the shortcuts on the icon, in the app's language. Not in the
  /// manifest: Android closes the running app before it opens one of those,
  /// and a set half typed would be gone. [food] is false under 18, where the
  /// macro tracker isn't offered.
  static Future<void> publishShortcuts(
    AppLocalizations l10n, {
    required bool food,
  }) async {
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _channel.invokeMethod<void>('shortcuts', [
        for (final (link, label) in [
          (AppLink.workout, l10n.navWorkout),
          (AppLink.weight, l10n.homeLogWeight),
          if (food) (AppLink.food, l10n.shortcutFood),
          (AppLink.body, l10n.bodyTitle),
        ])
          {'link': link.name, 'label': label},
      ]);
    } catch (e) {
      debugPrint('Could not set the shortcuts: $e');
    }
  }
}

/// The pages open in the app's navigator, so that a link knows what the lifter
/// is looking at. Dialogs and sheets aren't pages: what is under them is.
class OpenPages extends NavigatorObserver {
  OpenPages._();

  static final instance = OpenPages._();

  final List<PageRoute<dynamic>> _pages = [];

  /// The page on top, under any dialog.
  PageRoute<dynamic>? get top => _pages.lastOrNull;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // The first page of a navigator: whatever was here belonged to another.
    if (previousRoute == null) _pages.clear();
    if (route is PageRoute) _pages.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _pages.remove(route);

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _pages.remove(route);

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final at = _pages.indexWhere((page) => identical(page, oldRoute));
    if (at >= 0) _pages.removeAt(at);
    if (newRoute is PageRoute) {
      _pages.insert(at < 0 ? _pages.length : at, newRoute);
    }
  }
}
