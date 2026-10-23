import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:miadounou/core/repositories/cake_quotes_repository.dart';
import 'package:miadounou/core/state/session_controller.dart';

class CakeImages extends StatefulWidget {
  const CakeImages({super.key, required this.quote, required this.reload});
  final CakeQuote quote;
  final Future<void> Function() reload;
  @override
  State<CakeImages> createState() => _CakeImagesState();
}

class _CakeImagesState extends State<CakeImages> {
  bool busy = false;
  String? error;
  late final SessionController session;
  late final int epoch;
  bool get current => mounted && session.accountEpoch == epoch;
  @override
  void initState() {
    super.initState();
    session = context.read<SessionController>();
    epoch = session.accountEpoch;
  }

  Future<void> act({String? fileId}) async {
    if (!current || busy) return;
    final repo = context.read<CakeQuotesRepository>();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (fileId == null) {
        final image = await ImagePicker().pickImage(
          source: ImageSource.gallery,
          requestFullMetadata: false,
        );
        if (!current || image == null) return;
        if (await image.length() > 5242880) {
          throw const FormatException('Image limitée à 5 Mio.');
        }
        final bytes = await image.readAsBytes();
        if (!current) return;
        await repo.uploadImage(widget.quote.id, bytes);
        if (current) await widget.reload();
      } else {
        final link = await repo.imageLink(widget.quote.id, fileId);
        if (!current) return;
        if (!await launchUrl(link, mode: LaunchMode.externalApplication)) {
          throw const FormatException(
            'Impossible d’ouvrir cette image. Réessaie.',
          );
        }
      }
    } catch (_) {
      if (current) {
        setState(
          () => error = 'Image indisponible ou envoi interrompu. PNG/JPEG, 5 Mio maximum. Actualise les devis avant de réessayer.',
        );
      }
    } finally {
      if (current) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      for (var i = 0; i < widget.quote.images.length; i++)
        TextButton(
          onPressed: busy ? null : () => act(fileId: widget.quote.images[i]),
          child: Text('Ouvrir l’image privée ${i + 1}'),
        ),
      if (widget.quote.status == 'REQUESTED' && widget.quote.images.length < 3)
        TextButton.icon(
          onPressed: busy ? null : () => act(),
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: const Text('Joindre une image privée'),
        ),
      if (busy) const LinearProgressIndicator(),
      if (error != null)
        Text(
          error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
    ],
  );
}
