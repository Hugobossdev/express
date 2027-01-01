import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:miadounou/core/models/group_order.dart';

/// Plus facile à dicter : 7KQM-4XPA.
String spokenCode(String code) =>
    '${code.substring(0, 4)}-${code.substring(4)}';

String invitationText(GroupOrder group) => [
  'Choisis ton plat dans « ${group.name} » sur Miadounou Express.',
  ?group.link,
  'Code : ${spokenCode(group.code!)}',
].join('\n');

Uri whatsAppInvitation(GroupOrder group) =>
    Uri.https('wa.me', '/', {'text': invitationText(group)});

Future<void> copyInvitation(BuildContext context, GroupOrder group) async {
  final messenger = ScaffoldMessenger.of(context);
  await Clipboard.setData(ClipboardData(text: invitationText(group)));
  messenger.showSnackBar(const SnackBar(content: Text('Invitation copiée.')));
}

Future<void> sendOnWhatsApp(BuildContext context, GroupOrder group) async {
  final messenger = ScaffoldMessenger.of(context);
  bool opened;
  try {
    opened = await launchUrl(
      whatsAppInvitation(group),
      mode: LaunchMode.externalApplication,
    );
  } on PlatformException {
    opened = false;
  }
  if (!opened) {
    messenger.showSnackBar(
      const SnackBar(
        content: Text('WhatsApp ne s’ouvre pas. Copie l’invitation.'),
      ),
    );
  }
}
