import '../body/body_region.dart';
import '../l10n/app_localizations.dart';

export '../body/muscle_regions.dart' hide normalizeMuscleGroup;

extension BodyRegionL10n on BodyRegion {
  String label(AppLocalizations l) => switch (this) {
    BodyRegion.chest => l.regionChest,
    BodyRegion.shoulders => l.regionShoulders,
    BodyRegion.rearDelts => l.regionRearDelts,
    BodyRegion.traps => l.regionTraps,
    BodyRegion.lats => l.regionLats,
    BodyRegion.lowerBack => l.regionLowerBack,
    BodyRegion.abs => l.regionAbs,
    BodyRegion.obliques => l.regionObliques,
    BodyRegion.biceps => l.regionBiceps,
    BodyRegion.triceps => l.regionTriceps,
    BodyRegion.forearms => l.regionForearms,
    BodyRegion.glutes => l.regionGlutes,
    BodyRegion.quads => l.regionQuads,
    BodyRegion.hamstrings => l.regionHamstrings,
    BodyRegion.adductors => l.regionAdductors,
    BodyRegion.calves => l.regionCalves,
    BodyRegion.shins => l.regionShins,
  };

  /// What the muscle does.
  String role(AppLocalizations l) => switch (this) {
    BodyRegion.chest => l.regionChestRole,
    BodyRegion.shoulders => l.regionShouldersRole,
    BodyRegion.rearDelts => l.regionRearDeltsRole,
    BodyRegion.traps => l.regionTrapsRole,
    BodyRegion.lats => l.regionLatsRole,
    BodyRegion.lowerBack => l.regionLowerBackRole,
    BodyRegion.abs => l.regionAbsRole,
    BodyRegion.obliques => l.regionObliquesRole,
    BodyRegion.biceps => l.regionBicepsRole,
    BodyRegion.triceps => l.regionTricepsRole,
    BodyRegion.forearms => l.regionForearmsRole,
    BodyRegion.glutes => l.regionGlutesRole,
    BodyRegion.quads => l.regionQuadsRole,
    BodyRegion.hamstrings => l.regionHamstringsRole,
    BodyRegion.adductors => l.regionAdductorsRole,
    BodyRegion.calves => l.regionCalvesRole,
    BodyRegion.shins => l.regionShinsRole,
  };

  /// How to feel it work.
  String cue(AppLocalizations l) => switch (this) {
    BodyRegion.chest => l.regionChestCue,
    BodyRegion.shoulders => l.regionShouldersCue,
    BodyRegion.rearDelts => l.regionRearDeltsCue,
    BodyRegion.traps => l.regionTrapsCue,
    BodyRegion.lats => l.regionLatsCue,
    BodyRegion.lowerBack => l.regionLowerBackCue,
    BodyRegion.abs => l.regionAbsCue,
    BodyRegion.obliques => l.regionObliquesCue,
    BodyRegion.biceps => l.regionBicepsCue,
    BodyRegion.triceps => l.regionTricepsCue,
    BodyRegion.forearms => l.regionForearmsCue,
    BodyRegion.glutes => l.regionGlutesCue,
    BodyRegion.quads => l.regionQuadsCue,
    BodyRegion.hamstrings => l.regionHamstringsCue,
    BodyRegion.adductors => l.regionAdductorsCue,
    BodyRegion.calves => l.regionCalvesCue,
    BodyRegion.shins => l.regionShinsCue,
  };
}
