/// The app's version as in pubspec.yaml (`version:` before the `+`), shown
/// in Settings → About. test/app_version_test.dart fails when they differ.
const String appVersion = '1.19.0';

/// The build number in pubspec.yaml (after the `+`), Play's versionCode.
const int appBuildNumber = 52;

/// The commit this build came from, passed by `tool/build_release.sh` as
/// `--dart-define=GIT_SHA=<sha>`. Empty in any other build.
const String gitSha = String.fromEnvironment('GIT_SHA');

/// True when the build was made from a tree with uncommitted changes
/// (`--dart-define=GIT_DIRTY=true`). build_release.sh refuses those.
const bool gitDirty = bool.fromEnvironment('GIT_DIRTY');

/// "1.11.0+42 · 1a2b3c4", or "1.11.0+42 · dev" for a build without the
/// define, so any release can be traced to one commit.
String versionLabel({String sha = gitSha, bool dirty = gitDirty}) {
  final commit = sha.isEmpty
      ? 'dev'
      : '${sha.length > 7 ? sha.substring(0, 7) : sha}${dirty ? '-dirty' : ''}';
  return '$appVersion+$appBuildNumber · $commit';
}
