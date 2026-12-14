import '../models/exercise.dart';
import '../utils/weight_format.dart';
import 'app_locale.dart';
import 'app_localizations.dart';

/// A logged weight as lifted (plan 5): "92.5 kg" for an external lift,
/// "BW + 10 kg" (or "BW") for a bodyweight one, "BW − 25 kg" for an
/// assisted one. [kg] is the stored value: added load or assistance.
/// Under 1 kg on a bodyweight lift is a placeholder for none.
String formatLoad(
  double kg, {
  required String unit,
  required LoadType type,
  AppLocalizations? l10n,
}) {
  final l = l10n ?? AppLocale.l10n;
  return switch (type) {
    LoadType.external => formatWeight(kg, unit: unit),
    LoadType.bodyweight when kg < 1 => l.coachLoadBody,
    LoadType.assisted when kg <= 0 => l.coachLoadBody,
    LoadType.bodyweight => l.coachLoadAdded(formatWeight(kg, unit: unit)),
    LoadType.assisted => l.coachLoadAssisted(formatWeight(kg, unit: unit)),
  };
}
