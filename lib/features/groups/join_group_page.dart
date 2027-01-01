import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/group_order.dart';
import 'package:miadounou/core/repositories/groups_repository.dart';
import 'package:miadounou/core/state/group_list_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

import 'group_fields.dart';

/// Code ou lien d'invitation : on voit chez qui on entre avant de donner son prénom.
class JoinGroupPage extends StatefulWidget {
  const JoinGroupPage({super.key, this.code});
  final String? code;
  @override
  State<JoinGroupPage> createState() => _JoinGroupPageState();
}

class _JoinGroupPageState extends State<JoinGroupPage> {
  late final _repository = context.read<GroupsRepository>();
  late final _code = TextEditingController(text: widget.code);
  late final TextEditingController _name;
  GroupPreview? _preview;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Pas à la demande : `dispose` le lirait alors que l'écran n'existe plus.
    _name = TextEditingController(
      text: firstName(context.read<SessionController>().user?.fullName),
    );
    if (widget.code != null) _look();
  }

  @override
  void dispose() {
    _code.dispose();
    _name.dispose();
    super.dispose();
  }

  /// Ce qu'on dicte ou recopie : minuscules, espaces et tirets compris.
  String get _cleanCode =>
      _code.text.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (error) {
      if (mounted) setState(() => _error = userErrorMessage(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _look() async {
    if (_cleanCode.length != 8) {
      setState(() => _error = 'Le code compte 8 lettres et chiffres.');
      return;
    }
    await _run(() async {
      final preview = await _repository.preview(_cleanCode);
      if (mounted) setState(() => _preview = preview);
    });
  }

  Future<void> _join() async {
    final member = _preview!.alreadyMember;
    final name = _name.text.trim();
    if (!member && !validLength(name, maxMemberName)) {
      setState(() => _error = memberNameRule);
      return;
    }
    await _run(() async {
      // Déjà dedans : le serveur garde le prénom d'origine.
      final group = await _repository.join(
        _cleanCode,
        member && name.isEmpty ? 'Participant' : name,
      );
      if (!mounted) return;
      context.read<GroupListController?>()?.load();
      context.pushReplacement('${AppRoutes.group}/${group.id}');
    });
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    final t = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.cart),
        title: const Text('Rejoindre un groupe'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.m),
        children: [
          if (preview == null)
            TextField(
              controller: _code,
              enabled: !_busy,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _look(),
              decoration: const InputDecoration(
                labelText: 'Code d’invitation',
                hintText: '7KQM-4XPA',
              ),
            )
          else ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(preview.name, style: t.titleLarge),
                  const SizedBox(height: AppSpacing.s),
                  for (final line in [
                    if (preview.ownerName != null)
                      'Organisé par ${preview.ownerName}',
                    if (preview.kitchenName != null)
                      'Cuisine : ${preview.kitchenName}',
                    if (preview.area != null) 'Livraison à ${preview.area}',
                    preview.slotLabel ?? 'Dès que possible',
                    if (preview.deadlineLabel != null)
                      'Ajouts jusqu’à ${preview.deadlineLabel}',
                  ])
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: Text(line, style: t.bodyMedium),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.m),
            if (!preview.alreadyMember) ...[
              const AppNotice(
                message: 'L’organisateur paie la commande. Les autres voient ton prénom, tes plats et leur prix.',
              ),
              const SizedBox(height: AppSpacing.m),
              MemberNameField(controller: _name, enabled: !_busy),
            ],
          ],
          if (_error != null) ...[
            const SizedBox(height: AppSpacing.m),
            Semantics(
              liveRegion: true,
              child: AppNotice(
                message: _error!,
                tone: AppNoticeTone.danger,
                icon: Icons.error_outline,
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.l),
          ElevatedButton(
            onPressed: _busy
                ? null
                : preview == null
                ? _look
                : _join,
            child: Text(
              _busy
                  ? 'Patiente…'
                  : preview == null
                  ? 'Continuer'
                  : preview.alreadyMember
                  ? 'Ouvrir le groupe'
                  : 'Rejoindre',
            ),
          ),
        ],
      ),
    );
  }
}
