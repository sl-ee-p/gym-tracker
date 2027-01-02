import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import '../models/feature_settings.dart';
import '../providers/rest_timer_controller.dart';
import '../providers/user_provider.dart';
import '../utils/app_spacing.dart';
import '../utils/rest_duration_format.dart';
import '../widgets/setting_tiles.dart';

/// How the rest timer starts, what it offers and how it ends (plan 14, M3).
/// Opened from Settings and from the timer's own sheet.
class CustomizeRestScreen extends StatelessWidget {
  const CustomizeRestScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return SettingsPage(
      title: l10n.restTimerTitle,
      settings: RestSettings.all,
      children: [
        SettingGroup(
          title: l10n.customiseRestAfter,
          children: [
            SettingChoice(
              RestSettings.afterSet,
              icon: Icons.playlist_add_check,
              title: l10n.settingRestAfterSet,
              options: [
                for (final value in RestAfterSet.values)
                  (
                    value: value,
                    label: switch (value) {
                      RestAfterSet.ask => l10n.settingRestAsk,
                      RestAfterSet.start => l10n.settingRestStart,
                      RestAfterSet.nothing => l10n.settingRestNothing,
                    },
                    body: value == RestAfterSet.start
                        ? l10n.settingRestStartBody
                        : null,
                  ),
              ],
            ),
            SettingChoice(
              RestSettings.superset,
              icon: Icons.link,
              title: l10n.settingRestSuperset,
              options: [
                for (final seconds in RestSettings.superset.values)
                  (
                    value: seconds,
                    label: seconds == 0
                        ? l10n.commonOff
                        : l10n.settingSeconds(seconds.round()),
                    body: null,
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        SettingGroup(
          title: l10n.customiseRestTimer,
          children: [
            const _PresetsRow(),
            SettingChoice(
              RestSettings.steps,
              icon: Icons.exposure,
              title: l10n.settingStepButtons,
              options: [
                for (final value in RestSteps.values)
                  (
                    value: value,
                    label: l10n.settingRestStepsValue(value.less, value.more),
                    body: null,
                  ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.lg),
        SettingGroup(
          title: l10n.customiseRestEnd,
          children: [
            SettingChoice(
              RestSettings.end,
              icon: Icons.notifications_active_outlined,
              title: l10n.settingRestEnd,
              options: [
                for (final value in RestEnd.values)
                  (
                    value: value,
                    label: switch (value) {
                      RestEnd.automatic => l10n.settingAutomatic,
                      RestEnd.both => l10n.settingRestEndBoth,
                      RestEnd.sound => l10n.settingRestEndSound,
                      RestEnd.vibration => l10n.settingRestEndVibration,
                      RestEnd.silent => l10n.settingRestEndSilent,
                    },
                    body: switch (value) {
                      RestEnd.automatic => l10n.settingRestEndAuto,
                      RestEnd.silent => l10n.settingRestEndSilentBody,
                      _ => null,
                    },
                  ),
              ],
            ),
            SettingSwitch(
              RestSettings.ongoing,
              icon: Icons.timelapse,
              title: l10n.settingRestOngoing,
              subtitle: l10n.settingRestOngoingBody,
            ),
          ],
        ),
      ],
    );
  }
}

String _time(int seconds) => formatRestDuration(Duration(seconds: seconds));

class _PresetsRow extends StatelessWidget {
  const _PresetsRow();

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    child: ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.timer_outlined),
      title: Text(AppLocalizations.of(context).settingRestPresets),
      subtitle: Text(
        context.setting(RestSettings.presets).map(_time).join(' · '),
      ),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final user = context.read<UserProvider>();
        final picked = await showDialog<List<int>>(
          context: context,
          builder: (_) =>
              _PresetsDialog(presets: user.settings(RestSettings.presets)),
        );
        if (picked != null) {
          await user.changeSetting(RestSettings.presets, picked);
        }
      },
    ),
  );
}

/// Takes times out and puts others in; resolves to them, or null on Cancel.
class _PresetsDialog extends StatefulWidget {
  const _PresetsDialog({required this.presets});

  final List<int> presets;

  @override
  State<_PresetsDialog> createState() => _PresetsDialogState();
}

class _PresetsDialogState extends State<_PresetsDialog> {
  static const _setting = RestSettings.presets;

  late List<int> _presets = widget.presets;
  int _new = RestTimerController.defaultDuration.inSeconds;

  void _move(int by) =>
      setState(() => _new = (_new + by).clamp(_setting.low, _setting.high));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final canRemove = _presets.length > _setting.fewest;
    final canAdd = _presets.length < _setting.most && !_presets.contains(_new);
    Widget step(int by) => TextButton(
      onPressed: (by < 0 ? _new > _setting.low : _new < _setting.high)
          ? () => _move(by)
          : null,
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: const Size(48, 48),
      ),
      child: Text('${by < 0 ? '−' : '+'}${l10n.settingSeconds(by.abs())}'),
    );
    return AlertDialog(
      title: Text(l10n.settingRestPresets),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.settingRestPresetsBody),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.sm,
              children: [
                for (final seconds in _presets)
                  ActionChip(
                    label: Text(
                      _time(seconds),
                      semanticsLabel: l10n.settingRestPresetRemove(
                        _time(seconds),
                      ),
                    ),
                    avatar: canRemove
                        ? const Icon(Icons.close, size: 18)
                        : null,
                    onPressed: canRemove
                        ? () => setState(
                            () => _presets = [
                              for (final other in _presets)
                                if (other != seconds) other,
                            ],
                          )
                        : null,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            // Four buttons fit where a fifth thing between them would not.
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [step(-60), step(-15), step(15), step(60)],
            ),
            FilledButton.tonal(
              onPressed: canAdd
                  ? () => setState(() => _presets = [..._presets, _new]..sort())
                  : null,
              child: Text(l10n.settingRestPresetAdd(_time(_new))),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_presets),
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
