import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/user_provider.dart';

/// Settings: the profile card (the name).
class ProfileSection extends StatefulWidget {
  const ProfileSection({super.key});

  @override
  State<ProfileSection> createState() => _ProfileSectionState();
}

class _ProfileSectionState extends State<ProfileSection> {
  final TextEditingController _nameController = TextEditingController();
  bool _isEditingName = false;

  @override
  Widget build(BuildContext context) {
    // User Profile Section
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              AppLocalizations.of(context).settingsProfile,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            
            // User Name
            Row(
              children: [
                const Icon(Icons.person),
                const SizedBox(width: 16),
                Expanded(
                  child: _isEditingName
                      ? TextField(
                          controller: _nameController,
                          decoration: InputDecoration(
                            labelText: AppLocalizations.of(context).settingsName,
                            border: OutlineInputBorder(),
                          ),
                          autofocus: true,
                          onSubmitted: (_) => _saveName(),
                        )
                      : Consumer<UserProvider>(
                          builder: (context, userProvider, child) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  AppLocalizations.of(context).settingsName,
                                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  userProvider.hasName
                                      ? userProvider.userName
                                      : AppLocalizations.of(context).commonNotSet,
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                              ],
                            );
                          },
                        ),
                ),
                IconButton(
                  icon: Icon(_isEditingName ? Icons.check : Icons.edit),
                  tooltip: _isEditingName
                      ? AppLocalizations.of(context).commonSave
                      : AppLocalizations.of(context).commonEdit,
                  onPressed: _isEditingName ? _saveName : _editName,
                ),
              ],
            ),
            
            const SizedBox(height: 16),
            
            // Current Weight
            Consumer<UserProvider>(
              builder: (context, userProvider, child) {
                return Row(
                  children: [
                    const Icon(Icons.monitor_weight),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppLocalizations.of(context).settingsCurrentWeight,
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            userProvider.currentWeight != null
                                ? userProvider.formatWeight(userProvider.currentWeight!)
                                : AppLocalizations.of(context).commonNotSet,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ],
                      ),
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

  @override
  void initState() {
    super.initState();
    final userProvider = context.read<UserProvider>();
    if (userProvider.hasName) _nameController.text = userProvider.userName;
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _editName() {
    final userProvider = context.read<UserProvider>();
    _nameController.text = userProvider.hasName ? userProvider.userName : '';
    setState(() {
      _isEditingName = true;
    });
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    if (name.isNotEmpty) {
      await context.read<UserProvider>().updateUserName(name);
    } else {
      await context.read<UserProvider>().clearUserName();
    }
    if (!mounted) return;
    setState(() {
      _isEditingName = false;
    });
  }
}
