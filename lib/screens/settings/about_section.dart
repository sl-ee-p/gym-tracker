import 'package:material_ui/material_ui.dart';
import '../../l10n/app_localizations.dart';
import '../../services/home_widget_service.dart';
import '../../app_version.dart';
import 'system_health_screen.dart';

/// Settings: app information.
class AboutSection extends StatefulWidget {
  const AboutSection({super.key, this.version});

  /// The version line; tests pass one. Defaults to [versionLabel], which
  /// reads the commit from the build's `GIT_SHA` define.
  final String? version;

  @override
  State<AboutSection> createState() => _AboutSectionState();
}

class _AboutSectionState extends State<AboutSection> {
  /// Resolved once. Whether the launcher can take an "add widget" request
  /// doesn't change while this screen is open.
  final Future<bool> _pinSupported = HomeWidgetService.isPinSupported();

  @override
  Widget build(BuildContext context) {
    // App Information
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).settingsAbout,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.info),
              title: Text(AppLocalizations.of(context).settingsAppVersion),
              subtitle: Text(widget.version ?? versionLabel()),
            ),

            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.monitor_heart_outlined),
              title: Text(AppLocalizations.of(context).healthTitle),
              subtitle: Text(AppLocalizations.of(context).healthTileBody),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const SystemHealthScreen(),
                ),
              ),
            ),
            
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.storage),
              title: Text(AppLocalizations.of(context).settingsDataStorage),
              subtitle: Text(AppLocalizations.of(context).settingsDataStorageBody),
              trailing: TextButton(
                onPressed: _showDataInfo,
                child: Text(AppLocalizations.of(context).settingsInfo),
              ),
            ),

            // Only rendered where the launcher can actually take a pin
            // request — Android 8+, and not every launcher supports it.
            // Elsewhere the widgets are still addable by long-pressing the
            // home screen, so there is nothing to explain here.
            FutureBuilder<bool>(
              // The future is held in a field, not created here: this
              // builder runs on every settings rebuild and would
              // otherwise fire a fresh platform call each time.
              future: _pinSupported,
              builder: (context, snapshot) {
                if (snapshot.data != true) return const SizedBox.shrink();
                final l10n = AppLocalizations.of(context);
                return Column(
                  children: [
                    for (final (icon, title, body, isHabits) in [
                      (
                        Icons.widgets_outlined,
                        l10n.settingsWidget,
                        l10n.settingsWidgetBody,
                        false,
                      ),
                      (
                        Icons.water_drop_outlined,
                        l10n.settingsHabitsWidget,
                        l10n.settingsHabitsWidgetBody,
                        true,
                      ),
                    ])
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(icon),
                        title: Text(title),
                        subtitle: Text(body),
                        trailing: TextButton(
                          onPressed: () =>
                              HomeWidgetService.requestPin(habits: isHabits),
                          child: Text(l10n.commonAdd),
                        ),
                      ),
                  ],
                );
              },
            ),

            // Required, not decorative: the muscle-map artwork is
            // CC BY 4.0, whose terms oblige the app to credit its
            // author. See the flutter_body_atlas entry in pubspec.yaml.
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.accessibility_new),
              title: Text(AppLocalizations.of(context).settingsArtwork),
              subtitle: Text(
                AppLocalizations.of(context).settingsArtworkBody,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showDataInfo() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).settingsDataInfoTitle),
        content: Text(
          AppLocalizations.of(context).settingsDataInfoBody,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).commonOk),
          ),
        ],
      ),
    );
  }
}
