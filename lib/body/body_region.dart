/// The muscle areas the 3D body can light up.
///
/// Pure Dart, like everything in `lib/body/`: the mesh is built on another
/// isolate, and the maths is tested without a screen.
enum BodyRegion {
  chest,
  shoulders,
  rearDelts,
  traps,
  lats,
  lowerBack,
  abs,
  obliques,
  biceps,
  triceps,
  forearms,
  glutes,
  quads,
  hamstrings,
  adductors,
  calves,
  shins;

  /// Whether the area is best seen from behind.
  bool get isBack => switch (this) {
    rearDelts ||
    traps ||
    lats ||
    lowerBack ||
    triceps ||
    glutes ||
    hamstrings ||
    calves => true,
    _ => false,
  };
}
