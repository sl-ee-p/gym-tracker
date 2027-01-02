import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/feature_settings.dart';
import '../providers/user_provider.dart';

/// A [FlagSetting] as a switch.
class SettingSwitch extends StatelessWidget {
  const SettingSwitch(
    this.setting, {
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
  });

  final FlagSetting setting;
  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    secondary: Icon(icon),
    title: Text(title),
    subtitle: subtitle == null ? null : Text(subtitle!),
    value: context.setting(setting),
    onChanged: (on) => context.read<UserProvider>().changeSetting(setting, on),
  );
}

/// One of the ways a [SettingChoice] offers.
typedef SettingOption<T> = ({T value, String label, String? body});

/// Any other [Setting] as a row with what is chosen under its name; a tap
/// opens the rest. Not segments: three Italian words don't fit side by side.
class SettingChoice<T> extends StatelessWidget {
  const SettingChoice(
    this.setting, {
    super.key,
    required this.icon,
    required this.title,
    required this.options,
  });

  final Setting<T> setting;
  final IconData icon;
  final String title;
  final List<SettingOption<T>> options;

  Future<void> _choose(BuildContext context) async {
    final user = context.read<UserProvider>();
    // The option, not its value: null is a value too ("Automatic").
    final picked = await showDialog<SettingOption<T>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        contentPadding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
        content: SingleChildScrollView(
          child: RadioGroup<int>(
            groupValue: options.indexWhere(
              (option) => option.value == user.settings(setting),
            ),
            onChanged: (index) => Navigator.of(context).pop(options[index!]),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (index, option) in options.indexed)
                  RadioListTile<int>(
                    contentPadding: EdgeInsets.zero,
                    value: index,
                    title: Text(option.label),
                    subtitle: option.body == null ? null : Text(option.body!),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(AppLocalizations.of(context).commonCancel),
          ),
        ],
      ),
    );
    if (picked != null) await user.changeSetting(setting, picked.value);
  }

  @override
  Widget build(BuildContext context) {
    final now = context.setting(setting);
    // A row of its own for a screen reader: as the only one in its card that
    // isn't a switch it took the whole card, and a double tap hit its middle.
    return Semantics(
      container: true,
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(
          options.firstWhere((option) => option.value == now).label,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _choose(context),
      ),
    );
  }
}
