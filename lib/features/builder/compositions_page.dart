import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/repositories/compositions_repository.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/features/builder/widgets/composition_name_dialog.dart';
import 'package:miadounou/features/meals/add_to_week.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/confirm_dialog.dart';
import 'package:miadounou/theme.dart';

/// Les plats composés que le client a gardés dans son compte.
class CompositionsPage extends StatefulWidget {
  const CompositionsPage({super.key});
  @override
  State<CompositionsPage> createState() => _CompositionsPageState();
}

class _CompositionsPageState extends State<CompositionsPage> {
  late final _repository = context.read<CompositionsRepository>();
  List<SavedComposition>? _items;
  String? _error;
  bool _busy = false;
  int _reads = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final read = ++_reads;
    try {
      final items = await _repository.list();
      if (!mounted || read != _reads) return;
      setState(() {
        _items = items;
        _error = null;
      });
    } catch (error) {
      if (!mounted || read != _reads) return;
      setState(() => _error = userErrorMessage(error));
    }
  }

  void _say(String text) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));

  /// Après chaque action, la liste montre ce que le serveur a gardé.
  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    String? message;
    try {
      message = await action();
    } catch (error) {
      message = unconfirmed(error)
          ? 'La réponse n’est pas confirmée. Vérifie la liste avant de recommencer.'
          : userErrorMessage(error);
    }
    if (!mounted) return;
    await _load();
    if (!mounted) return;
    setState(() => _busy = false);
    if (message != null) _say(message);
  }

  Future<String?> _rename(SavedComposition saved) async {
    final renamed = await askName(
      context,
      title: 'Renommer la composition',
      name: saved.name,
      send: (name) => _repository.rename(saved, name),
    );
    return renamed == null ? null : 'Composition renommée.';
  }

  Future<String?> _duplicate(SavedComposition saved) async {
    await _repository.duplicate(saved);
    return 'Composition dupliquée.';
  }

  Future<String?> _plan(SavedComposition saved) async {
    addToWeek(context, [saved.item]);
    return null;
  }

  Future<String?> _delete(SavedComposition saved) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Supprimer cette composition ?',
      message: '« ${saved.name} » sera retirée de ton compte.',
      confirmLabel: 'Supprimer',
      destructive: true,
    );
    if (!confirmed) return null;
    await _repository.delete(saved);
    return 'Composition supprimée.';
  }

  Future<void> _open(SavedComposition saved) async {
    await context.push(
      AppRoutes.openComposition(saved.item.productId, saved.id),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      leading: const AppBackButton(fallback: AppRoutes.account),
      title: const Text('Mes compositions'),
    ),
    body: _body(context),
  );

  Widget _body(BuildContext context) {
    final items = _items;
    if (items == null) {
      return _error == null
          ? const Padding(
              padding: EdgeInsets.all(AppSpacing.m),
              child: CatalogSkeleton(itemCount: 3),
            )
          : AppStateMessage(
              icon: Icons.wifi_off,
              title: 'Compositions indisponibles',
              message: _error!,
              actionLabel: 'Réessayer',
              onAction: _load,
            );
    }
    if (items.isEmpty) {
      return AppStateMessage(
        icon: Icons.bookmark_border,
        title: 'Aucune composition',
        message: 'Compose un plat, puis touche « Enregistrer ma composition » au récapitulatif.',
        actionLabel: 'Explorer le menu',
        onAction: () => context.go(AppRoutes.explore),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.m),
              child: AppNotice(
                tone: AppNoticeTone.warning,
                message: 'Liste non actualisée. ${_error!}',
              ),
            ),
          for (final saved in items)
            Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.m),
              child: _card(context, saved),
            ),
        ],
      ),
    );
  }

  Widget _card(BuildContext context, SavedComposition saved) {
    final t = Theme.of(context).textTheme;
    final plannable = canAddToWeek(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.m,
        AppSpacing.s,
        AppSpacing.s,
        AppSpacing.m,
      ),
      decoration: BoxDecoration(
        color: AppColors.white,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(saved.name, style: t.titleMedium)),
              PopupMenuButton<Future<String?> Function(SavedComposition)>(
                enabled: !_busy,
                tooltip: 'Actions pour ${saved.name}',
                icon: const Icon(
                  Icons.more_vert,
                  color: AppColors.secondaryText,
                ),
                onSelected: (action) => _run(() => action(saved)),
                itemBuilder: (_) => [
                  PopupMenuItem(value: _rename, child: const Text('Renommer')),
                  PopupMenuItem(
                    value: _duplicate,
                    child: const Text('Dupliquer'),
                  ),
                  if (plannable)
                    PopupMenuItem(
                      value: _plan,
                      child: const Text('Ajouter à ma semaine'),
                    ),
                  PopupMenuItem(value: _delete, child: const Text('Supprimer')),
                ],
              ),
            ],
          ),
          Text(saved.item.productName, style: t.bodyMedium),
          Text(
            saved.item.summaryLine,
            style: t.bodySmall?.copyWith(color: AppColors.secondaryText),
          ),
          const SizedBox(height: AppSpacing.s),
          OutlinedButton(
            onPressed: _busy ? null : () => _open(saved),
            child: Semantics(
              label: 'Ouvrir ${saved.name}',
              excludeSemantics: true,
              child: const Text('Ouvrir'),
            ),
          ),
        ],
      ),
    );
  }
}
