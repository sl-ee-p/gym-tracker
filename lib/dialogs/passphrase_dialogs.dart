import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../services/backup_encryption.dart';

/// Asks for a new passphrase, twice, and hands it to [onChosen], which may
/// take seconds: the dialog waits with it. Returns whether that went well; an
/// error is shown, in the words of [errorText], and leaves the dialog open.
/// [explanation] says what the passphrase is for, [working] what is going on
/// when it is more than making a key.
Future<bool> showNewPassphraseDialog(
  BuildContext context, {
  required String title,
  required String explanation,
  required Future<void> Function(String passphrase) onChosen,
  String Function(Object error)? errorText,
  String? working,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _PassphraseDialog(
        title: title,
        explanation: explanation,
        isNew: true,
        errorText: errorText,
        working: working,
        onChosen: (passphrase) async {
          await onChosen(passphrase);
          return true;
        },
      ),
    ) ??
    false;

/// Asks for the passphrase of a file until [opens] says it is the right one.
/// False when the lifter gives up (`AskPassphrase`).
Future<bool> showPassphraseDialog(
  BuildContext context,
  Future<bool> Function(String passphrase) opens, {
  String? working,
}) async =>
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return _PassphraseDialog(
          title: l10n.passphraseAskTitle,
          explanation: l10n.passphraseAskBody,
          isNew: false,
          onChosen: opens,
          working: working,
        );
      },
    ) ??
    false;

class _PassphraseDialog extends StatefulWidget {
  const _PassphraseDialog({
    required this.title,
    required this.explanation,
    required this.isNew,
    required this.onChosen,
    this.errorText,
    this.working,
  });

  final String title;
  final String explanation;
  final bool isNew;
  final Future<bool> Function(String passphrase) onChosen;
  final String Function(Object error)? errorText;
  final String? working;

  @override
  State<_PassphraseDialog> createState() => _PassphraseDialogState();
}

class _PassphraseDialogState extends State<_PassphraseDialog> {
  final _first = TextEditingController();
  final _second = TextEditingController();
  final _focus = FocusNode();
  bool _isShown = false;
  bool _isWorking = false;
  String? _firstError;
  String? _secondError;

  @override
  void dispose() {
    _first.dispose();
    _second.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isWorking) return;
    final l10n = AppLocalizations.of(context);
    final navigator = Navigator.of(context);
    final passphrase = _first.text.trim();
    setState(() {
      _firstError =
          widget.isNew && passphrase.length < BackupEncryption.minPassphrase
          ? l10n.passphraseShort(BackupEncryption.minPassphrase)
          : null;
      _secondError =
          widget.isNew &&
              _firstError == null &&
              _second.text.trim() != passphrase
          ? l10n.passphraseDiffers
          : null;
      _isWorking =
          _firstError == null && _secondError == null && passphrase.isNotEmpty;
    });
    if (!_isWorking) return;
    String? error;
    try {
      if (await widget.onChosen(passphrase)) {
        if (mounted) navigator.pop(true);
        return;
      }
      error = l10n.passphraseWrong;
    } catch (e) {
      error = widget.errorText?.call(e) ?? l10n.passphraseFailed('$e');
    }
    if (!mounted) return;
    setState(() {
      _isWorking = false;
      _firstError = error;
    });
    // Ready to be typed over, once the field takes the focus again.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _focus.requestFocus();
      _first.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _first.text.length,
      );
    });
  }

  Widget _field(
    TextEditingController controller, {
    required String label,
    required String? error,
    FocusNode? focus,
    bool isLast = true,
    bool autofocus = false,
    Widget? suffix,
  }) => TextField(
    controller: controller,
    focusNode: focus,
    autofocus: autofocus,
    enabled: !_isWorking,
    obscureText: !_isShown,
    // A keyboard must not learn it, nor put a capital in front.
    autocorrect: false,
    enableSuggestions: false,
    keyboardType: TextInputType.visiblePassword,
    textInputAction: isLast ? TextInputAction.done : TextInputAction.next,
    onSubmitted: isLast ? (_) => _submit() : null,
    decoration: InputDecoration(
      labelText: label,
      errorText: error,
      errorMaxLines: 4,
      suffixIcon: suffix,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return PopScope(
      canPop: !_isWorking,
      child: AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.explanation),
            const SizedBox(height: 16),
            _field(
              _first,
              label: l10n.passphraseField,
              error: _firstError,
              focus: _focus,
              isLast: !widget.isNew,
              autofocus: true,
              suffix: IconButton(
                icon: Icon(
                  _isShown
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                ),
                tooltip: _isShown ? l10n.passphraseHide : l10n.passphraseShow,
                onPressed: () => setState(() => _isShown = !_isShown),
              ),
            ),
            if (widget.isNew) ...[
              const SizedBox(height: 12),
              _field(_second, label: l10n.passphraseAgain, error: _secondError),
            ],
            if (_isWorking) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              Text(
                widget.working ?? l10n.passphraseWorking,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: _isWorking
                ? null
                : () => Navigator.of(context).pop(false),
            child: Text(l10n.commonCancel),
          ),
          FilledButton(
            onPressed: _isWorking ? null : _submit,
            child: Text(
              widget.isNew ? l10n.passphraseEncrypt : l10n.passphraseOpen,
            ),
          ),
        ],
      ),
    );
  }
}
