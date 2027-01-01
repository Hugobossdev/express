import 'package:flutter/material.dart';

import 'package:miadounou/core/repositories/compositions_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/theme.dart';

/// Demande un nom et l'envoie. Rend ce que rend [send], ou `null` si le client
/// renonce. Un refus 409 ferme la fenêtre et remonte.
Future<T?> askName<T extends Object>(
  BuildContext context, {
  required String title,
  required String name,
  required Future<T> Function(String name) send,
  String label = 'Nom',
  int max = 60,
  String rule = 'Donne-lui un nom de 1 à 60 caractères.',
}) async {
  final result = await showDialog<Object>(
    context: context,
    builder: (_) => _NameDialog(
      title: title,
      name: name,
      send: send,
      label: label,
      max: max,
      rule: rule,
    ),
  );
  if (result is ApiException) throw result;
  return result as T?;
}

class _NameDialog extends StatefulWidget {
  const _NameDialog({
    required this.title,
    required this.name,
    required this.send,
    required this.label,
    required this.max,
    required this.rule,
  });
  final String title, name, label, rule;
  final int max;
  final Future<Object> Function(String name) send;
  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _max = widget.max;
  late final _name = TextEditingController(
    text: String.fromCharCodes(widget.name.runes.take(_max)),
  );
  bool _sending = false;

  /// Un envoi sans réponse : le nom ne change plus, la même demande repart.
  bool _unconfirmed = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_sending) return;
    final name = _name.text.trim();
    // Comme le serveur : des points de code, pas des unités UTF-16.
    if (name.isEmpty || name.runes.length > _max) {
      setState(() => _error = widget.rule);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final saved = await widget.send(name);
      if (mounted) Navigator.pop(context, saved);
    } catch (error) {
      if (!mounted) return;
      if (error is ApiException && error.statusCode == 409) {
        return Navigator.pop(context, error);
      }
      setState(() {
        _sending = false;
        _unconfirmed = unconfirmed(error);
        _error = _unconfirmed
            ? 'La réponse n’est pas confirmée. La même demande sera renvoyée sans créer de doublon.'
            : userErrorMessage(error);
      });
    }
  }

  @override
  // Closing during a send would hide its result and invite a second copy.
  Widget build(BuildContext context) =>
      PopScope(canPop: !_sending, child: _dialog(context));

  Widget _dialog(BuildContext context) => AlertDialog(
    scrollable: true,
    title: Text(widget.title),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _name,
          enabled: !_sending && !_unconfirmed,
          maxLength: _max,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.done,
          onSubmitted: (_) => _send(),
          decoration: InputDecoration(labelText: widget.label),
        ),
        if (_error != null)
          Semantics(
            liveRegion: true,
            child: Text(
              _error!,
              style: const TextStyle(color: AppColors.danger),
            ),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _sending ? null : () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      TextButton(
        onPressed: _sending ? null : _send,
        child: Text(
          _sending
              ? 'Envoi…'
              : _unconfirmed
              ? 'Vérifier l’envoi'
              : 'Enregistrer',
        ),
      ),
    ],
  );
}
