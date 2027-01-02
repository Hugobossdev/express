import 'package:miadounou/shared/widgets/confirm_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/privacy_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/state/subscription_controller.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/theme.dart';

class PrivacyTools extends StatelessWidget {
  const PrivacyTools({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    if (!session.isAuthenticated) {
      return OutlinedButton(
        onPressed: () => context.push(AppRoutes.login),
        child: const Text('Se connecter pour gérer mes données'),
      );
    }
    return ChangeNotifierProvider(
      key: ValueKey(session.user?.id),
      create: (_) => PrivacyController(context.read<AuthRepository>()),
      child: const _PrivacyActions(),
    );
  }
}

class _PrivacyActions extends StatelessWidget {
  const _PrivacyActions();

  Future<void> _confirm(
    BuildContext context,
    PrivacyController controller,
  ) async {
    final meals = context.read<SubscriptionController?>();
    await meals?.refresh();
    if (!context.mounted) return;
    final left = meals?.subscription?.remaining ?? 0;
    final accepted = await confirmDialog(
      context,
      title: 'Demander la suppression du compte ?',
      message:
          '${left > 0 ? 'Il te reste $left repas payés dans ton abonnement : tu ne pourras plus les utiliser. ' : ''}Tous tes appareils seront déconnectés immédiatement et tu ne pourras plus te connecter à ce compte. Tes données personnelles (nom, téléphone, e-mail, adresses, photo, appareils, préférences) seront anonymisées sous 30 jours. Tes commandes et paiements sont conservés pour les obligations comptables.',
      confirmLabel: 'Envoyer la demande',
      destructive: true,
    );
    if (!accepted || !context.mounted) return;
    final session = context.read<SessionController>();
    final messenger = ScaffoldMessenger.of(context);
    await controller.requestDeletion();
    if (controller.deletionTicketId == null) return;
    // Le serveur a déjà révoqué toutes les sessions : on termine celle-ci localement.
    messenger.showSnackBar(
      const SnackBar(
        content: Text(
          'Demande enregistrée : tes appareils sont déconnectés. Tes données personnelles seront anonymisées sous 30 jours.',
        ),
      ),
    );
    await session.signOut();
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<PrivacyController>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: controller.busy ? null : controller.export,
          icon: const Icon(Icons.file_download_outlined),
          label: const Text('Exporter mes données (JSON)'),
        ),
        const Text(
          'L’export permet de consulter et copier tes données. Il contient des informations personnelles : conserve-le dans un emplacement privé.',
        ),
        if (controller.exportJson != null) ...[
          const SizedBox(height: AppSpacing.s),
          OutlinedButton(
            onPressed: () async {
              await Clipboard.setData(
                ClipboardData(text: controller.exportJson!),
              );
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(const SnackBar(content: Text('Export copié.')));
              }
            },
            child: const Text('Copier l’export JSON'),
          ),
          SizedBox(
            height: 200,
            child: SingleChildScrollView(
              child: SelectableText(controller.exportJson!),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.m),
        OutlinedButton.icon(
          onPressed: controller.busy
              ? null
              : () => _confirm(context, controller),
          icon: const Icon(Icons.delete_outline, color: AppColors.danger),
          label: const Text('Demander la suppression de mon compte'),
        ),
        if (controller.busy) const Center(child: CircularProgressIndicator()),
        if (controller.error != null)
          Text(
            controller.error!,
            style: const TextStyle(color: AppColors.danger),
          ),
      ],
    );
  }
}
