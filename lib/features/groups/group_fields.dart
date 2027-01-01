import 'package:flutter/material.dart';

const maxGroupName = 60, maxMemberName = 40;
const groupNameRule = 'Donne un nom de 1 à 60 caractères.';
const memberNameRule = 'Indique un prénom de 1 à 40 caractères.';

/// Comme le serveur : des points de code, pas des unités UTF-16.
bool validLength(String text, int max) =>
    text.trim().isNotEmpty && text.trim().runes.length <= max;

String firstName(String? fullName) => String.fromCharCodes(
  (fullName ?? '').trim().split(RegExp(r'\s+')).first.runes.take(maxMemberName),
);

class MemberNameField extends StatelessWidget {
  const MemberNameField({
    super.key,
    required this.controller,
    this.enabled = true,
  });
  final TextEditingController controller;
  final bool enabled;
  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    enabled: enabled,
    textCapitalization: TextCapitalization.words,
    decoration: const InputDecoration(
      labelText: 'Ton prénom',
      helperText: 'Il sera écrit sur tes plats.',
      helperMaxLines: 3,
    ),
  );
}

const unconfirmedGroupMessage =
    'La réponse n’est pas confirmée. La même demande sera renvoyée sans créer de doublon.';
const slotProposalNotice =
    'C’est une proposition, pas une réservation : la place est vérifiée quand tu commandes.';

/// Durée à partir de maintenant : pas d'ambiguïté entre l'heure du téléphone et celle de la cuisine.
class DeadlineField extends StatelessWidget {
  const DeadlineField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.keep,
  });
  final String label;
  final int? value;
  final ValueChanged<int?> onChanged;

  /// Texte du choix « ne pas changer », s'il existe.
  final String? keep;

  static const _choices = {
    15: '15 minutes',
    30: '30 minutes',
    60: '1 heure',
    120: '2 heures',
    240: '4 heures',
    720: '12 heures',
    1440: '1 jour',
    2880: '2 jours',
    10080: '7 jours',
  };

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<int?>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      if (keep != null) DropdownMenuItem(child: Text(keep!)),
      for (final MapEntry(:key, value: text) in _choices.entries)
        DropdownMenuItem(value: key, child: Text(text)),
    ],
    onChanged: onChanged,
  );
}
