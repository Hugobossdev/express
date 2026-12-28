import '../../core/state/session_controller.dart';

import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:provider/provider.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/repositories/http_repositories.dart';

import '../../core/repositories/cake_quotes_repository.dart';
import '../../core/repositories/http_api_client.dart';
import '../../nav.dart';
import '../../theme.dart';
import '../../core/models/catalog_models.dart';
import '../../core/models/order_models.dart' show Address;
import '../../core/models/modifier_choices.dart';
import '../../core/utils/formatters.dart';
import '../../core/validation/user_error_message.dart';

// Dark coral keeps small action labels legible on the existing light surfaces.
class _CakeSurface extends StatelessWidget {
  const _CakeSurface({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const action = AppColors.action;
    return Theme(
      data: theme.copyWith(
        colorScheme: theme.colorScheme.copyWith(
          primary: action,
          onPrimary: Colors.white,
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: action)
              .merge(theme.textButtonTheme.style),
        ),
      ),
      child: child,
    );
  }
}

class _CakeScaffold extends StatelessWidget {
  const _CakeScaffold({required this.appBar, required this.body});
  final PreferredSizeWidget appBar;
  final Widget body;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: appBar,
    body: Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: body,
      ),
    ),
  );
}

String cakeQuoteStatus(dynamic status) =>
    const {
      'REQUESTED': 'En attente de la cuisine',
      'OFFERED': 'Proposition à consulter',
      'ACCEPTED': 'Accepté, paiement à vérifier',
      'WITHDRAWN': 'Retiré par la cuisine',
      'CANCELED': 'Annulé',
      'EXPIRED': 'Expirée',
    }[status] ??
    '$status';

/// Server amounts are whole XOF; shown like every other price ("12 000 FCFA").
String _xof(Object? amount) =>
    amount is num ? Formatters.price(amount.toInt()) : 'à confirmer';

String cakeQuoteDate(dynamic raw) {
  final date = DateTime.tryParse('$raw')?.toLocal();
  return date == null
      ? 'Date indisponible'
      : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year} à ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

List<Map<String, dynamic>> _rows(dynamic data) => (data as List? ?? [])
    .whereType<Map>()
    .map((x) => Map<String, dynamic>.from(x))
    .toList();

class CakeQuotesPage extends StatefulWidget {
  const CakeQuotesPage({super.key});
  @override
  State<CakeQuotesPage> createState() => _CakeQuotesPageState();
}

class _CakeQuotesPageState extends State<CakeQuotesPage> {
  late HttpApiClient api;
  late int session;
  StreamSubscription<int>? sessionChanges;
  List<Map<String, dynamic>> rows = [];
  bool busy = true;
  String? error;
  int page = 1, total = 0, generation = 0;
  bool get current => mounted && api.sessionGeneration == session;
  @override
  void initState() {
    super.initState();
    api = context.read<HttpApiClient>();
    session = api.sessionGeneration;
    sessionChanges = api.sessionChanges.listen((_) {
      if (mounted) {
        setState(() {
          generation++;
          rows = [];
          busy = false;
          error = 'Session modifiée. Reconnecte-toi pour consulter les devis.';
        });
      }
    });
    load();
  }

  @override
  void dispose() {
    generation++;
    sessionChanges?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    final g = ++generation;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final d = await CakeQuotesRepository(api).list(page: page);
      if (current && g == generation) {
        setState(() {
          rows = _rows(d['items']);
          total = (d['total'] as num).toInt();
        });
      }
    } catch (e) {
      if (mounted && g == generation) {
        setState(
          () => error =
              'Impossible de charger les devis. Réessaie après connexion.',
        );
      }
    } finally {
      if (mounted && g == generation) setState(() => busy = false);
    }
  }

  Future<void> open(String id) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CakeQuotePage(id: id, api: api),
      ),
    );
    if (current) load();
  }

  @override
  Widget build(BuildContext context) => _CakeSurface(
    child: _CakeScaffold(
      appBar: AppBar(title: const Text('Mes devis gâteau')),
      body: !current
          ? const AppStateMessage(
              icon: Icons.cake_outlined,
              title: 'Connexion nécessaire',
              message: 'Reconnecte-toi pour consulter tes devis.',
            )
          : ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  'Un gâteau sur mesure, chiffré par la cuisine. Tu consultes le prix et la réalisation avant d’accepter. Le paiement intégral précède la production.',
                  style: Theme.of(context).textTheme.bodyMedium
                      ?.copyWith(color: AppColors.secondaryText),
                ),
                const SizedBox(height: AppSpacing.l),
                FilledButton.icon(
                  onPressed: busy
                      ? null
                      : () async {
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder: (_) => CakeRequestPage(api: api),
                            ),
                          );
                          if (current) load();
                        },
                  icon: const Icon(Icons.cake_outlined),
                  label: const Text('Demander un devis'),
                ),
                TextButton.icon(
                  onPressed: busy ? null : load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Actualiser'),
                ),
                if (busy) const LinearProgressIndicator(),
                if (error != null) ...[
                  const SizedBox(height: AppSpacing.s),
                  Semantics(
                    liveRegion: true,
                    child: AppNotice(
                      tone: AppNoticeTone.danger,
                      icon: Icons.error_outline,
                      message: error!,
                    ),
                  ),
                ],
                if (!busy && error == null && rows.isEmpty)
                  const AppStateMessage(
                    icon: Icons.cake_outlined,
                    title: 'Aucune demande',
                    message: 'Tu n’as pas encore de demande de devis.',
                  ),
                for (final row in rows)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      '${row['request']?['summary']?['productName'] ?? 'Gâteau personnalisé'}',
                    ),
                    subtitle: Text(
                      '${cakeQuoteStatus(row['status'])}\n${cakeQuoteDate(row['requestedAt'])}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open('${row['id']}'),
                  ),
                if (total > 20)
                  Wrap(
                    spacing: 12,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('Page $page'),
                      TextButton(
                        onPressed: busy || page == 1
                            ? null
                            : () {
                                page--;
                                load();
                              },
                        child: const Text('Précédente'),
                      ),
                      TextButton(
                        onPressed: busy || page * 20 >= total
                            ? null
                            : () {
                                page++;
                                load();
                              },
                        child: const Text('Suivante'),
                      ),
                    ],
                  ),
              ],
            ),
    ),
  );
}

class CakeRequestPage extends StatefulWidget {
  const CakeRequestPage({
    super.key,
    required this.api,
    this.initialProductId,
    this.initialVariantId,
  });
  final HttpApiClient api;
  final String? initialProductId, initialVariantId;
  @override
  State<CakeRequestPage> createState() => _CakeRequestPageState();
}

class _CakeRequestPageState extends State<CakeRequestPage> {
  final form = GlobalKey<FormState>();
  final message = TextEditingController(), notes = TextEditingController();
  // Reference photo: sent to private storage, the quote keeps its file id.
  Uint8List? photo;
  String? photoId, photoError;
  bool photoBusy = false;
  late final int session;
  StreamSubscription<int>? sessionChanges;
  List<Map<String, dynamic>> products = [];
  ModifierChoices choices = ModifierChoices(const []);
  Map<String, Set<String>> get selected => choices.selected;
  String? productId, addressId, variantId, error, cursor;

  /// Group (or [_dateField]) the message in [error] is about: it is shown there.
  static const _dateField = 'date';
  String? errorField;
  final _fieldKeys = <String, GlobalKey>{};
  GlobalKey _keyOf(String field) =>
      _fieldKeys.putIfAbsent(field, GlobalKey.new);

  void _refuse(String message, {String? field}) {
    setState(() {
      error = message;
      errorField = field;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _fieldKeys[field]?.currentContext;
      if (target != null && target.mounted) {
        Scrollable.ensureVisible(target, alignment: .1);
      }
    });
  }

  Widget _message() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Semantics(
      liveRegion: true,
      child: Text(error!, style: const TextStyle(color: AppColors.danger)),
    ),
  );

  /// The message goes once the choice it asked for has been made.
  void _choose(String field, VoidCallback change) => setState(() {
    change();
    if (errorField == field) error = errorField = null;
  });
  DateTime? requested;
  bool busy = true, more = false;
  Map<String, dynamic>? pending;
  String? pendingKey;
  bool get current => mounted && widget.api.sessionGeneration == session;
  Map<String, dynamic>? get product =>
      products.where((p) => p['id'] == productId).firstOrNull;
  CakePolicy get policy => CakePolicy.fromJson(
    Map<String, dynamic>.from(
      product?['metadata']?['cakeBuilder'] as Map? ?? {},
    ),
  );
  int get prepMinutes => (product?['prepMinutes'] as num?)?.toInt() ?? 0;

  void selectProduct(String? id, {String? preferredVariant}) {
    productId = id;
    final available = _rows(product?['variants'])
        .where((v) => v['available'] != false)
        .toList();
    variantId = preferredVariant == null
        ? '${available.where((v) => v['isDefault'] == true).firstOrNull?['id'] ?? available.firstOrNull?['id'] ?? ''}'
        : available.where((v) => v['id'] == preferredVariant).firstOrNull?['id']
              as String?;
    if (variantId == '') variantId = null;
    choices = ModifierChoices(
      _rows(product?['modifierGroups']).map(ModifierGroup.fromJson).toList(),
    )..applyDefaults();
    requested = null;
    error = null;
    errorField = null;
  }

  @override
  void initState() {
    super.initState();
    session = widget.api.sessionGeneration;
    sessionChanges = widget.api.sessionChanges.listen((_) {
      if (mounted) {
        setState(() {
          products = [];
          productId = null;
          addressId = null;
          variantId = null;
          selected.clear();
          pending = null;
          pendingKey = null;
          message.clear();
          notes.clear();
          photo = null;
          photoId = null;
          photoError = null;
          busy = false;
          error = 'Session modifiée. Ferme cette demande.';
        });
      }
    });
    load();
  }

  @override
  void dispose() {
    sessionChanges?.cancel();
    message.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> pickPhoto() async {
    final XFile? file;
    try {
      file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 2000,
        imageQuality: 85,
      );
    } catch (_) {
      if (mounted) {
        setState(() => photoError = 'Impossible d’ouvrir tes photos.');
      }
      return;
    }
    if (file == null || !current) return;
    setState(() {
      photoBusy = true;
      photoError = null;
    });
    try {
      final Uint8List bytes;
      try {
        bytes = await file.readAsBytes();
      } catch (_) {
        // The picked file could not be read (moved, unreadable).
        if (current) {
          setState(() => photoError = 'Impossible de lire cette photo.');
        }
        return;
      }
      if (!current) return;
      final id = await widget.api.uploadCustomerPhoto(bytes);
      if (!current) return;
      setState(() {
        photo = bytes;
        photoId = id;
        // The draft request changed: a retry must not reuse the old one.
        pending = null;
        pendingKey = null;
      });
    } on ApiException catch (e) {
      if (current) setState(() => photoError = e.message);
    } finally {
      if (current) setState(() => photoBusy = false);
    }
  }

  Future<void> load({bool next = false}) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final repository = CakeQuotesRepository(widget.api);
      final result = await Future.wait([
        repository.products(
          kitchenId: context.read<SessionController?>()?.zone.kitchenId,
          cursor: next ? cursor : null,
        ),
        if (!next && widget.initialProductId != null && productId == null)
          repository.product(widget.initialProductId!),
      ]);
      if (!current) return;
      final rows = _rows(result[0]);
      setState(() {
        final initial = result.length > 1
            ? Map<String, dynamic>.from(result[1] as Map)
            : null;
        if (initial != null &&
            context.read<SessionController?>()?.zone.kitchenId != null &&
            initial['kitchenId'] !=
                context.read<SessionController>().zone.kitchenId) {
          throw const FormatException(
            'Ce gâteau ne relève pas de la cuisine sélectionnée.',
          );
        }
        if (initial != null && initial['metadata']?['cakeBuilder'] is! Map) {
          throw const FormatException(
            'Ce produit n’est pas un gâteau personnalisable.',
          );
        }
        products = {
          for (final p in [
            if (next) ...products,
            ...rows,
            if (initial != null) initial,
          ])
            '${p['id']}': p,
        }.values.toList();
        more = rows.length == 25;
        cursor = rows.isEmpty ? cursor : '${rows.last['id']}';
        if (initial != null) {
          selectProduct(
            widget.initialProductId,
            preferredVariant: widget.initialVariantId,
          );
        }
      });
    } catch (e) {
      if (current) {
        setState(
          () => error =
              'Catalogue ou adresses indisponibles. Réessaie après connexion.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> chooseDate() async {
    final now = DateTime.now();
    final earliest = policy.earliest(now, prepMinutes);
    final latest = policy.latest(now);
    if (earliest.isAfter(latest)) {
      _refuse(
        'Aucune date possible avec les délais de ce gâteau.',
        field: _dateField,
      );
      return;
    }
    var initialDate = requested ?? now.add(const Duration(days: 3));
    if (initialDate.isBefore(earliest)) initialDate = earliest;
    if (initialDate.isAfter(latest)) initialDate = latest;
    final date = await showDatePicker(
      context: context,
      firstDate: earliest,
      lastDate: latest,
      initialDate: initialDate,
    );
    if (!mounted || date == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 14, minute: 0),
    );
    if (mounted && time != null) {
      _choose(
        _dateField,
        () => requested = DateTime(
          date.year,
          date.month,
          date.day,
          time.hour,
          time.minute,
        ),
      );
    }
  }

  Future<void> submit() async {
    if (!current || busy) return;
    if (pending == null) {
      final refused = form.currentState!.validateGranularly();
      if (refused.isNotEmpty) {
        Scrollable.ensureVisible(refused.first.context, alignment: .1);
        return;
      }
      if (product?['available'] != true) {
        setState(() => error = 'Ce gâteau est momentanément indisponible.');
        return;
      }
      for (final group in _rows(product?['modifierGroups'])) {
        final count = selected['${group['id']}']?.length ?? 0;
        final minimum = (group['min'] as num?)?.toInt() ?? 0;
        final maximum = (group['max'] as num?)?.toInt() ?? 100;
        if (count < minimum || count > maximum) {
          _refuse(
            maximum == 1
                ? 'Choisis une option.'
                : 'Sélectionne de $minimum à $maximum choix.',
            field: '${group['id']}',
          );
          return;
        }
      }
      if (!choices.complete) {
        setState(
          () => error = 'Vérifie les choix indisponibles ou incompatibles.',
        );
        return;
      }
      if (requested == null) {
        _refuse(
          'Choisis une date et une heure de livraison.',
          field: _dateField,
        );
        return;
      }
      if (!policy.allows(requested!, DateTime.now(), prepMinutes)) {
        _refuse(
          'La date doit respecter le délai minimal et les ${policy.maximumAdvanceDays} jours d’anticipation maximum.',
          field: _dateField,
        );
        return;
      }
      final modifiers = [
        for (final group in selected.entries)
          for (final option in group.value)
            {'groupId': group.key, 'optionId': option},
      ];
      pending = {
        'addressId': addressId,
        'requestedTime': requested!.toUtc().toIso8601String(),
        'item': {
          'productId': productId,
          'quantity': 1,
          'variantId': variantId,
          'modifiers': modifiers,
          'note': notes.text.trim(),
          'cake': {
            'message': message.text.trim(),
            'referenceImageFileId': ?photoId,
            'imagePrinting': false,
          },
        },
      };
      pendingKey = HttpApiClient.newIdempotencyKey();
    }
    setState(() {
      busy = true;
      error = null;
      errorField = null;
    });
    try {
      await CakeQuotesRepository(widget.api)
          .create(pending!, idempotencyKey: pendingKey!);
      if (mounted && current) Navigator.pop(context);
    } on ApiException catch (e) {
      if (current) {
        setState(() {
          error = apiErrorMessage(e);
          if (e.statusCode != null &&
              e.statusCode! >= 400 &&
              e.statusCode! < 500 &&
              e.statusCode != 408 &&
              e.statusCode != 429) {
            pending = null;
            pendingKey = null;
          }
        });
      }
    } catch (_) {
      if (current) {
        setState(
          () =>
              error = 'Réponse non reçue. Reprends exactement la même demande.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget? _blocked(ModifierGroup group, ModifierOption option) {
    final reason = choices.blockedReason(group, option);
    return reason == null ? null : Text(reason);
  }

  @override
  Widget build(BuildContext context) {
    // Adresses déjà chargées par la session : plus de relecture de /me/addresses.
    final addresses =
        context.watch<SessionController?>()?.addresses ?? const <Address>[];
    final p = product;
    final policyData = p?['metadata']?['cakeBuilder'] as Map?;
    final locked = busy || pending != null || !current;
    return _CakeSurface(
      child: _CakeScaffold(
        appBar: AppBar(title: const Text('Demande de gâteau')),
        body: Form(
          key: form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            // Column, not ListView: every field stays built so Form.validate()
            // also checks the ones scrolled out of view.
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (busy) const LinearProgressIndicator(),
                if (error != null && errorField == null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Semantics(liveRegion: true, child: Text(error!)),
                  ),
                if (!busy && products.isEmpty)
                  const Text(
                    'Aucun gâteau sur mesure n’est proposé pour le moment.',
                  ),
                DropdownButtonFormField<String>(
                  initialValue: productId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Gâteau'),
                  items: [
                    for (final x in products)
                      DropdownMenuItem(
                        value: '${x['id']}',
                        child: Text(
                          '${x['name']}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: locked
                      ? null
                      : (v) => setState(() => selectProduct(v)),
                  validator: (v) => v == null ? 'Choisis un gâteau.' : null,
                ),
                if (more)
                  TextButton(
                    onPressed: locked ? null : () => load(next: true),
                    child: const Text('Charger davantage de gâteaux'),
                  ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: addressId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Adresse de livraison',
                  ),
                  items: [
                    for (final a in addresses)
                      DropdownMenuItem(
                        value: a.id,
                        child: Text(
                          '${a.label} · ${a.line1}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: locked
                      ? null
                      : (v) => setState(() => addressId = v),
                  validator: (v) =>
                      v == null ? 'Choisis une adresse enregistrée.' : null,
                ),
                if (addresses.isEmpty && !busy)
                  const Text('Ajoute d’abord une adresse dans ton compte.'),
                if (p != null) ...[
                  if (_rows(p['variants']).isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 16),
                      child: DropdownButtonFormField<String>(
                        key: ValueKey(productId),
                        initialValue: variantId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Variante',
                        ),
                        items: [
                          for (final v in _rows(
                            p['variants'],
                          ).where((v) => v['available'] == true))
                            DropdownMenuItem(
                              value: '${v['id']}',
                              child: Text('${v['name']}'),
                            ),
                        ],
                        onChanged: locked
                            ? null
                            : (v) => setState(() => variantId = v),
                        validator: (v) => v == null
                            ? 'Choisis une variante disponible.'
                            : null,
                      ),
                    ),
                  for (final group in choices.groups) ...[
                    const SizedBox(height: 20),
                    Text(
                      key: _keyOf(group.id),
                      group.selection == ModifierSelection.single
                          ? '${group.title} · ${group.min == 0 ? 'un choix, facultatif' : 'un choix'}'
                          : '${group.title} · ${group.min} à ${group.max} choix',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (errorField == group.id) _message(),
                    if (group.selection == ModifierSelection.single)
                      RadioGroup<String>(
                        groupValue: choices.inGroup(group.id).firstOrNull,
                        onChanged: (id) {
                          final changed =
                              id ?? choices.inGroup(group.id).firstOrNull;
                          final option = group.options
                              .where((o) => o.id == changed)
                              .firstOrNull;
                          if (option == null) return;
                          _choose(
                            group.id,
                            () => choices.toggle(group, option),
                          );
                        },
                        child: Column(
                          children: [
                            for (final option in group.options)
                              RadioListTile<String>(
                                contentPadding: EdgeInsets.zero,
                                value: option.id,
                                toggleable: group.min == 0,
                                enabled:
                                    !locked &&
                                    choices.blockedReason(group, option) ==
                                        null,
                                title: Text(option.label),
                                subtitle: _blocked(group, option),
                              ),
                          ],
                        ),
                      )
                    else
                      for (final option in group.options)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(option.label),
                          subtitle: _blocked(group, option),
                          value: choices.contains(group.id, option.id),
                          onChanged:
                              locked ||
                                  choices.blockedReason(group, option) != null
                              ? null
                              : (v) => _choose(
                                  group.id,
                                  () => choices.toggle(group, option),
                                ),
                        ),
                  ],
                ],
                const SizedBox(height: 16),
                TextFormField(
                  controller: message,
                  enabled: !locked,
                  maxLength:
                      (policyData?['messageMaxLength'] as num?)?.toInt() ?? 40,
                  validator: (v) {
                    final option =
                        '${policyData?['messageOptionId'] ?? 'cake_message'}';
                    final hasOption = selected.values.any(
                      (choices) => choices.contains(option),
                    );
                    final hasText = v?.trim().isNotEmpty == true;
                    return hasOption == hasText
                        ? null
                        : hasText
                        ? 'Sélectionne l’option message du gâteau.'
                        : 'Saisis le message associé à l’option choisie.';
                  },
                  decoration: const InputDecoration(
                    labelText: 'Message sur le gâteau',
                    helperText: 'Sélectionne aussi l’option message si le catalogue la propose.',
                    helperMaxLines: 3,
                  ),
                ),
                TextFormField(
                  controller: notes,
                  enabled: !locked,
                  maxLength:
                      (policyData?['notesMaxLength'] as num?)?.toInt() ?? 200,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Détails souhaités',
                    helperMaxLines: 2,
                    helperText:
                        'Décris la réalisation souhaitée pour la cuisine.',
                  ),
                ),
                _ReferencePhoto(
                  photo: photo,
                  busy: photoBusy,
                  error: photoError,
                  onPick: locked || photoBusy ? null : pickPhoto,
                  onRemove: locked || photoBusy
                      ? null
                      : () => setState(() {
                          photo = null;
                          photoId = null;
                          photoError = null;
                        }),
                ),
                if (errorField == _dateField) _message(),
                OutlinedButton.icon(
                  key: _keyOf(_dateField),
                  onPressed: locked || p == null ? null : chooseDate,
                  icon: const Icon(Icons.event),
                  label: Text(
                    requested == null
                        ? 'Choisir la date et l’heure'
                        : cakeQuoteDate(requested!.toIso8601String()),
                  ),
                ),
                if (p != null)
                  Text(
                    'Prévoir au moins ${policy.minimumLeadHours} h ; au plus ${policy.maximumAdvanceDays} jours à l’avance. La cuisine confirme aussi le délai de livraison.',
                  ),
                const SizedBox(height: 16),
                const Text(
                  'Cette demande ne réserve pas de créneau et ne déclenche aucun paiement. La cuisine te proposera un prix final, livraison comprise.',
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: busy || !current ? null : submit,
                  child: Text(
                    pending == null
                        ? 'Envoyer la demande'
                        : 'Reprendre la même demande',
                  ),
                ),
                if (!busy && products.isEmpty)
                  TextButton(onPressed: load, child: const Text('Réessayer')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class CakeQuotePage extends StatefulWidget {
  const CakeQuotePage({super.key, required this.id, required this.api});
  final String id;
  final HttpApiClient api;
  @override
  State<CakeQuotePage> createState() => _CakeQuotePageState();
}

class _CakeQuotePageState extends State<CakeQuotePage> {
  late final int session;
  StreamSubscription<int>? sessionChanges;
  Map<String, dynamic>? data;
  bool busy = true, confirmed = false;
  String? error, actionPath, actionKey, orderId;
  Map<String, dynamic>? actionBody;
  bool get current => mounted && widget.api.sessionGeneration == session;
  @override
  void initState() {
    super.initState();
    session = widget.api.sessionGeneration;
    sessionChanges = widget.api.sessionChanges.listen((_) {
      if (mounted) {
        setState(() {
          data = null;
          actionPath = null;
          actionKey = null;
          actionBody = null;
          orderId = null;
          busy = false;
          error = 'Session modifiée. Ferme ce devis.';
        });
      }
    });
    load();
  }

  @override
  void dispose() {
    sessionChanges?.cancel();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final d = await CakeQuotesRepository(widget.api).detail(widget.id);
      if (current) {
        setState(() {
          data = Map<String, dynamic>.from(d);
          confirmed = false;
        });
      }
    } catch (e) {
      if (current) {
        setState(() => error = 'Devis indisponible. Réessaie après connexion.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> mutate(bool accept) async {
    if (!current || busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      if (actionBody == null) {
        final options = accept
            ? await HttpOrderRepository(widget.api).fetchPaymentOptions()
            : null;
        if (!current) return;
        actionPath =
            '/cake-quotes/${widget.id}/${accept ? 'accept' : 'cancel'}';
        actionKey = HttpApiClient.newIdempotencyKey();
        actionBody = {
          'version': data!['version'],
          if (accept) 'paymentMethod': options!.provider,
          if (!accept) 'reason': 'Annulation demandée par le client',
        };
      }
      final result = await CakeQuotesRepository(widget.api).act(
        widget.id,
        actionPath!.endsWith('/accept') ? 'accept' : 'cancel',
        actionBody!,
        idempotencyKey: actionKey!,
      );
      if (!current) return;
      final wasAccept = actionPath!.endsWith('/accept');
      if (wasAccept) orderId = '${result['id']}';
      actionPath = null;
      actionKey = null;
      actionBody = null;
      await load();
      if (current && wasAccept) await pay();
    } on ApiException catch (e) {
      if (current) {
        setState(() {
          error = apiErrorMessage(e);
          if (e.statusCode != null &&
              e.statusCode! >= 400 &&
              e.statusCode! < 500 &&
              e.statusCode != 408 &&
              e.statusCode != 429) {
            actionPath = null;
            actionKey = null;
            actionBody = null;
          }
        });
      }
    } catch (_) {
      if (current) {
        setState(() => error = 'Réponse inconnue. Reprends la même action.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> pay() async {
    final id = orderId ?? data?['orderId'] as String?;
    if (current && id != null) context.go('${AppRoutes.payment}?commande=$id');
  }

  @override
  Widget build(BuildContext context) {
    final d = current ? data : null;
    final offered = d?['status'] == 'OFFERED';
    final closedExpired = d?['status'] == 'EXPIRED';
    final expiry = DateTime.tryParse('${d?['expiresAt']}');
    final expired = expiry != null && !expiry.isAfter(DateTime.now());
    return _CakeSurface(
      child: _CakeScaffold(
        appBar: AppBar(title: const Text('Proposition de la cuisine')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            if (busy) const LinearProgressIndicator(),
            if (error != null) Semantics(liveRegion: true, child: Text(error!)),
            if (d != null) ...[
              Text(
                '${d['request']?['summary']?['productName'] ?? 'Gâteau personnalisé'}',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(cakeQuoteStatus(d['status'])),
              Text('Livraison : ${cakeQuoteDate(d['requestedAt'])}'),
              const SizedBox(height: 16),
              if (d['description'] != null) Text('${d['description']}'),
              if (d['quote'] != null) ...[
                Text('Gâteau : ${_xof(d['unitPriceMinor'])}'),
                Text(
                  'Livraison : ${_xof(d['quote']['totals']['deliveryFee'])}',
                ),
                Text(
                  'Total : ${_xof(d['quote']['totals']['total'])}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text('Valable jusqu’au ${cakeQuoteDate(d['expiresAt'])}'),
              ],
              const SizedBox(height: 16),
              const Text(
                'Le gâteau est payé en entier avant sa réalisation. La disponibilité et la date sont revérifiées quand tu acceptes. Les règles d’annulation et de remboursement des commandes s’appliquent ensuite.',
              ),
              if (closedExpired || (expired && offered))
                const Text(
                  'Cette proposition a expiré. Demande une nouvelle proposition à la cuisine.',
                ),
              if (offered && !expired)
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'J’accepte la réalisation, la date et le prix total indiqués.',
                  ),
                  value: confirmed,
                  onChanged: busy || actionPath != null
                      ? null
                      : (v) => setState(() => confirmed = v == true),
                ),
              if (actionPath != null)
                FilledButton(
                  onPressed: busy
                      ? null
                      : () => mutate(actionPath!.endsWith('/accept')),
                  child: Text(
                    actionPath!.endsWith('/accept')
                        ? 'Reprendre la même acceptation'
                        : 'Reprendre la même annulation',
                  ),
                ),
              if (offered && !expired && actionPath == null)
                FilledButton(
                  onPressed: busy || !confirmed ? null : () => mutate(true),
                  child: const Text('Accepter et payer'),
                ),
              if (['REQUESTED', 'OFFERED'].contains(d['status']) &&
                  actionPath == null)
                TextButton(
                  onPressed: busy ? null : () => mutate(false),
                  child: const Text('Annuler ma demande'),
                ),
              if (d['orderId'] != null) ...[
                FilledButton(
                  onPressed: busy ? null : pay,
                  child: const Text('Vérifier ou reprendre le paiement'),
                ),
                TextButton(
                  onPressed: () =>
                      context.go('${AppRoutes.orderConfirmed}/${d['orderId']}'),
                  child: const Text('Voir la commande'),
                ),
              ],
            ],
            TextButton(
              onPressed: busy ? null : load,
              child: const Text('Actualiser'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Optional reference photo for the kitchen (JPEG or PNG, 5 Mo max).
class _ReferencePhoto extends StatelessWidget {
  const _ReferencePhoto({
    required this.photo,
    required this.busy,
    required this.error,
    required this.onPick,
    required this.onRemove,
  });
  final Uint8List? photo;
  final bool busy;
  final String? error;
  final VoidCallback? onPick, onRemove;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Photo de référence (facultatif)', style: t.titleSmall),
          const SizedBox(height: 6),
          if (photo != null)
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    photo!,
                    width: 88,
                    height: 88,
                    fit: BoxFit.cover,
                    semanticLabel: 'Photo de référence choisie',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Photo jointe : la cuisine la verra avec ta demande.',
                    style: t.bodySmall,
                  ),
                ),
                TextButton(onPressed: onRemove, child: const Text('Retirer')),
              ],
            )
          else
            OutlinedButton.icon(
              onPressed: onPick,
              icon: busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.add_photo_alternate_outlined),
              label: Text(busy ? 'Envoi de la photo…' : 'Ajouter une photo'),
            ),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                error!,
                style: t.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
            ),
          const SizedBox(height: 4),
          Text(
            'JPEG ou PNG, 5 Mo au plus. Une photo jointe demande un devis de la cuisine.',
            style: t.bodySmall,
          ),
        ],
      ),
    );
  }
}
