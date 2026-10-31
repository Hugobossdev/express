import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:miadounou/core/config/app_environment.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/privacy_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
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
    final accepted = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Demander la suppression du compte ?'),
        content: const Text(
          'Une demande sera transmise à l’assistance. Ton compte restera actif pendant son traitement. L’équipe confirmera les données supprimées et celles conservées pour les opérations en cours et les obligations applicables.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Envoyer la demande'),
          ),
        ],
      ),
    );
    if (accepted == true && context.mounted) await controller.requestDeletion();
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
          onPressed: controller.busy || AppEnvironment.useDemoData
              ? null
              : () => _confirm(context, controller),
          icon: const Icon(Icons.delete_outline, color: AppColors.danger),
          label: const Text('Demander la suppression de mon compte'),
        ),
        if (controller.deletionTicketId != null) ...[
          const Text(
            'Demande enregistrée. Le compte n’est pas encore supprimé.',
          ),
          TextButton(
            onPressed: () => context.push(
              '${AppRoutes.ticket}/${controller.deletionTicketId}',
            ),
            child: const Text('Suivre ma demande'),
          ),
        ],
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
