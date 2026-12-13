
import 'package:material_ui/material_ui.dart';
import '../l10n/app_localizations.dart';
import '../widgets/system_nav_bar_spacer.dart';
import 'settings/profile_section.dart';
import 'settings/workout_section.dart';
import 'settings/appearance_section.dart';
import 'settings/about_section.dart';
import 'settings/data_section.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const SystemNavBarSpacer(),
      appBar: AppBar(
        title: Text(AppLocalizations.of(context).commonSettings),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          ProfileSection(),
          SizedBox(height: 16),
          WorkoutSection(),
          SizedBox(height: 16),
          AppearanceSection(),
          SizedBox(height: 16),
          AboutSection(),
          SizedBox(height: 16),
          DataSection(),
        ],
      ),
    );
  }
}
