import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../providers/progress_provider.dart';
import '../providers/user_provider.dart';
import '../services/weight_repository.dart';
import '../models/weight_entry.dart';
import '../widgets/app_overflow_menu.dart';
import '../utils/app_date.dart';
import '../utils/weight_format.dart';
import 'measurements_tab.dart';
import '../l10n/app_localizations.dart';
import '../l10n/l10n_format.dart';
import '../widgets/system_nav_bar_spacer.dart';
import '../widgets/loading_indicator.dart';

class WeightTrackingScreen extends StatefulWidget {
  const WeightTrackingScreen({super.key});

  @override
  State<WeightTrackingScreen> createState() => _WeightTrackingScreenState();
}

class _WeightTrackingScreenState extends State<WeightTrackingScreen> {
  final WeightRepository _weightRepository = WeightRepository();
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _notesController = TextEditingController();
  
  List<WeightEntry> _weightEntries = [];
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadWeightEntries();
  }

  @override
  void dispose() {
    _weightController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadWeightEntries() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final entries = await _weightRepository.getAllWeightEntries(limit: 50);
      if (!mounted) return;
      setState(() {
        _weightEntries = entries;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).weightLoadError('$e'))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        // Zero as a tab, where the shell's bar has taken the inset.
        bottomNavigationBar: const SystemNavBarSpacer(),
        appBar: AppBar(
          title: Text(AppLocalizations.of(context).weightTitle),
          bottom: TabBar(
            tabs: [
              Tab(text: AppLocalizations.of(context).weightTabWeight),
              Tab(text: AppLocalizations.of(context).weightTabMeasurements),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildWeightTab(context),
            const MeasurementsTab(),
          ],
        ),
      ),
    );
  }

  Widget _buildWeightTab(BuildContext context) {
    return Column(
        children: [
          // Add Weight Section
          Card(
            margin: const EdgeInsets.all(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    AppLocalizations.of(context).weightLogTitle,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 16),
                  Consumer<UserProvider>(
                    builder: (context, userProvider, child) {
                      return Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _weightController,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              inputFormatters: const [DecimalWeightInputFormatter()],
                              decoration: InputDecoration(
                                labelText: AppLocalizations.of(context).setWeight,
                                suffixText: userProvider.weightUnit,
                                border: const OutlineInputBorder(),
                                prefixIcon: const Icon(Icons.monitor_weight),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          FilledButton(
                            onPressed: () => _addWeightEntry(),
                            child: Text(AppLocalizations.of(context).commonAdd),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _notesController,
                    decoration: InputDecoration(
                      labelText: AppLocalizations.of(context).setNotesOptional,
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.note),
                    ),
                    maxLines: 2,
                  ),
                ],
              ),
            ),
          ),

          // Weight History
          Expanded(
            child: _isLoading && _weightEntries.isEmpty
                ? const LoadingIndicator()
                : _weightEntries.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.monitor_weight,
                              size: 64,
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              AppLocalizations.of(context).weightNone,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              AppLocalizations.of(context).weightNoneBody,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: Theme.of(context).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            child: Text(
                              AppLocalizations.of(context).progressWeightHistory,
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Expanded(
                            child: ListView.builder(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: _weightEntries.length,
                              itemBuilder: (context, index) {
                                final entry = _weightEntries[index];
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  child: Consumer<UserProvider>(
                                    builder: (context, userProvider, child) {
                                      return ListTile(
                                        isThreeLine:
                                            entry.notes != null && entry.notes!.isNotEmpty,
                                        leading: CircleAvatar(
                                          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                                          child: Icon(
                                            Icons.monitor_weight,
                                            color: Theme.of(context).colorScheme.onPrimaryContainer,
                                          ),
                                        ),
                                        title: Text(
                                          formatWeight(entry.weight,
                                              unit: userProvider.weightUnit),
                                          style: Theme.of(context).textTheme.titleMedium,
                                        ),
                                        subtitle: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(_formatDate(entry.date)),
                                            if (entry.notes != null && entry.notes!.isNotEmpty)
                                              Text(
                                                entry.notes!,
                                                maxLines: 2,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                                ),
                                              ),
                                          ],
                                        ),
                                        trailing: AppOverflowMenu(
                                          tooltip: AppLocalizations.of(context).measureEntryOptions,
                                          items: [
                                            AppMenuItem(
                                              label: AppLocalizations.of(context).commonEdit,
                                              icon: Icons.edit,
                                              onSelected: () =>
                                                  _editWeightEntry(entry),
                                            ),
                                            AppMenuItem(
                                              label: AppLocalizations.of(context).commonDelete,
                                              icon: Icons.delete,
                                              isDestructive: true,
                                              onSelected: () =>
                                                  _deleteWeightEntry(entry),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
          ),
        ],
    );
  }

  Future<void> _addWeightEntry() async {
    if (_weightController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).weightRequired)),
      );
      return;
    }

    final userProvider = context.read<UserProvider>();
    // The field holds the display unit; storage is always kg.
    final weightInKg = parseWeightToKg(
      _weightController.text,
      unit: userProvider.weightUnit,
    );
    if (weightInKg == null || weightInKg <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).weightInvalid)),
      );
      return;
    }

    try {
      final entry = WeightEntry(
        weight: weightInKg,
        date: DateTime.now(),
        notes: _notesController.text.trim().isEmpty 
            ? null 
            : _notesController.text.trim(),
      );

      await _weightRepository.insertWeightEntry(entry);
      await userProvider.updateCurrentWeight(weightInKg);
      await _refreshProgressData();

      if (!mounted) return;

      // Clear inputs
      _weightController.clear();
      _notesController.clear();

      // Reload entries
      await _loadWeightEntries();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).weightAdded)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).weightAddError('$e'))),
        );
      }
    }
  }

  Future<void> _editWeightEntry(WeightEntry entry) async {
    final userProvider = context.read<UserProvider>();
    final edited = await showDialog<({String text, String notes})>(
      context: context,
      builder: (context) => _EditWeightDialog(
        initialText: formatWeightValue(
          entry.weight,
          unit: userProvider.weightUnit,
        ),
        initialNotes: entry.notes ?? '',
        unit: userProvider.weightUnit,
      ),
    );
    if (edited == null || !mounted) return;

    final weightInKg = parseWeightToKg(
      edited.text,
      unit: userProvider.weightUnit,
    );
    if (weightInKg == null || weightInKg <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).weightInvalid)),
      );
      return;
    }

    final updatedEntry = WeightEntry(
      id: entry.id,
      weight: weightInKg,
      date: entry.date,
      notes: edited.notes.trim().isEmpty ? null : edited.notes.trim(),
    );

    try {
      await _weightRepository.updateWeightEntry(updatedEntry);
      await _syncCurrentWeight();
      await _refreshProgressData();
      await _loadWeightEntries();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).weightUpdated)),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context).measureUpdateError('$e'))),
        );
      }
    }
  }

  Future<void> _deleteWeightEntry(WeightEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(AppLocalizations.of(context).weightDeleteTitle),
        content: Text(AppLocalizations.of(context).weightDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(AppLocalizations.of(context).commonCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            child: Text(AppLocalizations.of(context).commonDelete),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      try {
        await _weightRepository.deleteWeightEntry(entry.id!);
        await _syncCurrentWeight();
        await _refreshProgressData();
        await _loadWeightEntries();
        
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context).weightDeleted)),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(AppLocalizations.of(context).measureDeleteError('$e'))),
          );
        }
      }
    }
  }

  Future<void> _syncCurrentWeight() async {
    final latestEntry = await _weightRepository.getLatestWeightEntry();
    if (!mounted) return;

    final userProvider = context.read<UserProvider>();
    if (latestEntry == null) {
      await userProvider.clearCurrentWeight();
      return;
    }

    await userProvider.updateCurrentWeight(latestEntry.weight);
  }

  Future<void> _refreshProgressData() async {
    if (!mounted) return;
    final progressProvider = context.read<ProgressProvider>();
    await Future.wait([
      progressProvider.loadWeightProgress(),
      progressProvider.loadWeightStatistics(),
    ]);
  }

  String _formatDate(DateTime date) {
    // daysBetween, not today.difference(entryDate).inDays: two local
    // midnights are 23 or 25 hours apart across a DST transition, so the
    // truncating division silently reported "Yesterday" for today.
    final difference = daysBetween(date, DateTime.now());

    if (difference == 0) {
      return AppLocalizations.of(context).dateTodayAt(_formatTime(date));
    } else if (difference == 1) {
      return AppLocalizations.of(context).dateYesterdayAt(_formatTime(date));
    } else if (difference < 7) {
      return AppLocalizations.of(context).commonDaysAgo(difference);
    } else {
      return L10nFormat.date(date);
    }
  }

  String _formatTime(DateTime date) {
    return L10nFormat.clock(date);
  }
}

/// Owns its controllers: the fields outlive the pop by the closing
/// animation, so the screen can't dispose them when the dialog returns.
class _EditWeightDialog extends StatefulWidget {
  const _EditWeightDialog({
    required this.initialText,
    required this.initialNotes,
    required this.unit,
  });

  final String initialText;
  final String initialNotes;
  final String unit;

  @override
  State<_EditWeightDialog> createState() => _EditWeightDialogState();
}

class _EditWeightDialogState extends State<_EditWeightDialog> {
  late final _weightController =
      TextEditingController(text: widget.initialText);
  late final _notesController =
      TextEditingController(text: widget.initialNotes);

  @override
  void dispose() {
    _weightController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(l10n.weightEditTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _weightController,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: const [DecimalWeightInputFormatter()],
            decoration: InputDecoration(
              labelText: l10n.setWeight,
              suffixText: widget.unit,
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _notesController,
            decoration: InputDecoration(
              labelText: l10n.setNotesOptional,
              border: const OutlineInputBorder(),
            ),
            maxLines: 2,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop((
            text: _weightController.text,
            notes: _notesController.text,
          )),
          child: Text(l10n.commonSave),
        ),
      ],
    );
  }
}
