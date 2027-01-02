import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/group_order.dart';
import 'package:miadounou/core/realtime/order_realtime.dart';
import 'package:miadounou/core/repositories/compositions_repository.dart';
import 'package:miadounou/core/repositories/groups_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/repositories.dart';
import 'package:miadounou/core/state/catalog_controller.dart';
import 'package:miadounou/core/state/group_controller.dart';
import 'package:miadounou/core/state/group_list_controller.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/theme.dart';

/// Un groupe ouvert et le menu de sa cuisine, pour tous ses écrans. Le menu
/// remplace ici celui de l'adresse de la personne, qui dépend parfois d'une autre cuisine.
class GroupScope extends StatefulWidget {
  const GroupScope({super.key, required this.groupId, required this.child});
  final String groupId;
  final Widget child;
  @override
  State<GroupScope> createState() => _GroupScopeState();
}

class _GroupScopeState extends State<GroupScope> with WidgetsBindingObserver {
  late final GroupController _group;
  late final CatalogController _menu;
  late final GroupListController? _list;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final api = context.read<HttpApiClient?>();
    _list = context.read<GroupListController?>();
    _menu = CatalogController(context.read<CatalogRepository>());
    _group = GroupController(
      context.read<GroupsRepository>(),
      widget.groupId,
      realtime: api == null
          ? null
          : (onChanged, onConnection) => OrderRealtime.group(
              api,
              widget.groupId,
              onChanged: onChanged,
              onConnection: onConnection,
            ),
    );
    _group
      ..addListener(_loadMenu)
      ..setVisible(true);
  }

  void _loadMenu() {
    final group = _group.group;
    if (group?.status == GroupStatus.open) _menu.setKitchen(group!.kitchenId);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _group.setVisible(state == AppLifecycleState.resumed);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _group.dispose();
    _menu.dispose();
    // Le panier et le compte montrent l'état laissé ici.
    _list?.load();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: _group),
      ChangeNotifierProvider.value(value: _menu),
    ],
    child: widget.child,
  );
}

void _say(BuildContext context, String text) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text)));

/// Envoie une modification et explique un refus. Rend l'erreur, ou `null`.
Future<Object?> sendToGroup(
  BuildContext context,
  Future<void> Function() send, {
  String? done,
}) async {
  Object? refusal;
  try {
    await send();
  } catch (error) {
    refusal = error;
  }
  if (!context.mounted) return refusal;
  final text = refusal == null
      ? done
      : unconfirmed(refusal)
      ? 'La réponse n’est pas confirmée. Vérifie le groupe avant de recommencer.'
      : userErrorMessage(refusal);
  if (text != null) _say(context, text);
  return refusal;
}

Future<bool> addToGroup(
  BuildContext context,
  GroupController group,
  CartItem item,
) async =>
    await sendToGroup(
      context,
      () => group.add(item),
      done: '${item.productName} ajouté au groupe',
    ) ==
    null;

/// Tant que le groupe n'est pas lisible : lecture, panne, ou accès perdu.
class GroupPlaceholder extends StatelessWidget {
  const GroupPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final group = context.watch<GroupController>();
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.groups),
        title: const Text('Groupe'),
      ),
      body: group.lost
          ? AppStateMessage(
              icon: Icons.group_off_outlined,
              title: 'Groupe introuvable',
              message: 'Tu n’en fais plus partie, ou il n’existe plus.',
              actionLabel: 'Mes groupes',
              onAction: () => context.go(AppRoutes.groups),
            )
          : group.error != null
          ? AppStateMessage(
              icon: Icons.wifi_off,
              title: 'Groupe indisponible',
              message: group.error!,
              actionLabel: 'Réessayer',
              onAction: group.refresh,
            )
          : const Padding(
              padding: EdgeInsets.all(AppSpacing.m),
              child: CatalogSkeleton(itemCount: 3),
            ),
    );
  }
}
