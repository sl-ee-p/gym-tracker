/// A weight or a rep count that is more likely a slip of the finger than a
/// set: "1000" for 100, a comma that didn't take (plan 13, A7). The app asks
/// once and never refuses, so the rule may be coarse: it only has to stay
/// quiet for what people really do.
library;

/// Over this in kilograms the app asks even without a history to compare with.
const double oddWeightKg = 500;

bool _farOver(num value, num? best) =>
    // The margin keeps light lifts quiet: 2.5 kg to 10 kg on a dip belt, 5
    // reps to 20.
    best != null && value > 3 * best && value - best > 20;

/// Whether [kg] is far over [best], the most ever logged of the lift in a
/// working set, or null for a lift never done.
bool isOddWeight(double kg, double? best) =>
    _farOver(kg, best) || kg > oddWeightKg && (best ?? 0) <= oddWeightKg;

/// The same for a rep count.
bool isOddReps(int reps, int? best) => _farOver(reps, best);
