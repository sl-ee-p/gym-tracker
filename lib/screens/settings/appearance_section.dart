import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/user_provider.dart';
import '../../theme/app_theme.dart';
import '../../utils/app_spacing.dart';
import '../../widgets/hex_color_picker.dart';

/// Settings: theme and colours.
class AppearanceSection extends StatelessWidget {
  const AppearanceSection({super.key});

  @override
  Widget build(BuildContext context) {
    // Appearance
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).settingsAppearance,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),

            Consumer<UserProvider>(
              builder: (context, userProvider, child) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.brightness_6),
                        const SizedBox(width: 16),
                        Expanded(
                          // On its own for a screen reader, right before its choices.
                          child: Semantics(
                            container: true,
                            header: true,
                            child: Text(
                              AppLocalizations.of(context).settingsTheme,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<ThemeMode>(
                      // Labels only, like the language picker: "Sistema" broke
                      // mid-word beside an icon or inside a leading-indented tile.
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: ThemeMode.light,
                          label: Text(AppLocalizations.of(context).settingsThemeLight),
                        ),
                        ButtonSegment(
                          value: ThemeMode.dark,
                          label: Text(AppLocalizations.of(context).settingsThemeDark),
                        ),
                        ButtonSegment(
                          value: ThemeMode.system,
                          label: Text(AppLocalizations.of(context).settingsThemeSystem),
                        ),
                      ],
                      selected: {userProvider.themeMode},
                      onSelectionChanged: (selection) {
                        userProvider.updateThemeMode(selection.first);
                      },
                    ),
                  ],
                );
              },
            ),

            const SizedBox(height: 16),

            Consumer<UserProvider>(
              builder: (context, userProvider, child) {
                final l10n = AppLocalizations.of(context);
                // '' stands for "follow the system": SegmentedButton
                // needs a non-null value per segment.
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.language),
                        const SizedBox(width: 16),
                        Expanded(
                          // On its own for a screen reader, right before its choices.
                          child: Semantics(
                            container: true,
                            header: true,
                            child: Text(
                              l10n.settingsLanguage,
                              style: Theme.of(context).textTheme.bodyLarge,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      showSelectedIcon: false,
                      segments: [
                        ButtonSegment(
                          value: '',
                          label: Text(l10n.settingsLanguageSystem),
                        ),
                        ButtonSegment(
                          value: 'en',
                          label: Text(l10n.languageEnglish),
                        ),
                        ButtonSegment(
                          value: 'it',
                          label: Text(l10n.languageItalian),
                        ),
                      ],
                      selected: {userProvider.locale?.languageCode ?? ''},
                      onSelectionChanged: (selection) {
                        final code = selection.first;
                        userProvider
                            .updateLanguage(code.isEmpty ? null : code);
                      },
                    ),
                  ],
                );
              },
            ),

            const Divider(height: 24),

            Consumer<UserProvider>(
              builder: (context, userProvider, child) {
                final hasCustomColors =
                    userProvider.accentColorLight != null ||
                        userProvider.accentColorDark != null ||
                        userProvider.highlightColorLight != null ||
                        userProvider.highlightColorDark != null;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            AppLocalizations.of(context).settingsColours,
                            style:
                                Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                        if (hasCustomColors)
                          TextButton(
                            onPressed: userProvider.resetThemeColors,
                            child: Text(AppLocalizations.of(context).commonReset),
                          ),
                      ],
                    ),
                    Text(
                      AppLocalizations.of(context).settingsColoursBody,
                      style:
                          Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                    ),
                    const SizedBox(height: 8),
                    _ColorSettingTile(
                      label: AppLocalizations.of(context).settingsAccentLight,
                      value: userProvider.accentColorLight,
                      fallback: AppTheme.defaultAccent,
                      onPicked: (color) => userProvider
                          .updateThemeColors(accentLight: color.toARGB32()),
                    ),
                    _ColorSettingTile(
                      label: AppLocalizations.of(context).settingsHighlightLight,
                      value: userProvider.highlightColorLight,
                      fallback: AppTheme.defaultHighlightLight,
                      onPicked: (color) => userProvider
                          .updateThemeColors(highlightLight: color.toARGB32()),
                    ),
                    _ColorSettingTile(
                      label: AppLocalizations.of(context).settingsAccentDark,
                      value: userProvider.accentColorDark,
                      fallback: AppTheme.defaultAccent,
                      onPicked: (color) => userProvider
                          .updateThemeColors(accentDark: color.toARGB32()),
                    ),
                    _ColorSettingTile(
                      label: AppLocalizations.of(context).settingsHighlightDark,
                      value: userProvider.highlightColorDark,
                      fallback: AppTheme.defaultHighlightDark,
                      onPicked: (color) => userProvider
                          .updateThemeColors(highlightDark: color.toARGB32()),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// One row of the colour settings: a swatch, the current hex, and a tap target
/// that opens the hex picker. Shows the built-in [fallback] greyed out when
/// [value] is null, so "not customised" is visibly different from "customised
/// to the same colour".
class _ColorSettingTile extends StatelessWidget {
  const _ColorSettingTile({
    required this.label,
    required this.value,
    required this.fallback,
    required this.onPicked,
  });

  final String label;
  final int? value;
  final Color fallback;
  final ValueChanged<Color> onPicked;

  @override
  Widget build(BuildContext context) {
    final color = value != null ? Color(value!) : fallback;
    final isDefault = value == null;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      leading: Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
      ),
      title: Text(label),
      subtitle: Text(
        isDefault ? AppLocalizations.of(context).settingsColourDefault(formatHexColor(color)) : formatHexColor(color),
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final picked = await showHexColorPicker(
          context,
          title: label,
          initialColor: color,
        );
        if (picked != null) onPicked(picked);
      },
    );
  }
}
