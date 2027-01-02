import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:latlong2/latlong.dart';
import 'package:miadounou/core/maps/maps_config.dart';
import 'package:miadounou/core/maps/maps_repository.dart';
import 'package:miadounou/features/address/address_map_picker.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/state/cart_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/core/validation/form_validators.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

import '../../core/validation/user_error_message.dart';

/// EX-19 — Liste et sélection des adresses de livraison.
class AddressesPage extends StatelessWidget {
  const AddressesPage({super.key, this.picking = false});

  /// Opened by the checkout: choosing or adding an address goes back to it.
  final bool picking;

  void _done(BuildContext context) =>
      context.canPop() ? context.pop() : context.go(AppRoutes.checkout);

  Future<void> _add(BuildContext context) async {
    final saved = await context.push<bool>(AppRoutes.addressEdit);
    if (picking && saved == true && context.mounted) _done(context);
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionController>();
    final t = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.account),
        title: const Text('Mes adresses'),
      ),
      body: session.addressesLoading
          ? const Padding(
              padding: EdgeInsets.all(AppSpacing.m),
              child: CatalogSkeleton(itemCount: 2),
            )
          : session.addressesError != null
          ? AppStateMessage(
              icon: Icons.wifi_off,
              tone: AppStateTone.danger,
              title: 'Chargement impossible',
              message: session.addressesError!,
              actionLabel: 'Réessayer',
              onAction: () => context.read<SessionController>().loadAddresses(),
            )
          : session.addresses.isEmpty
          ? AppStateMessage(
              icon: Icons.home_work_outlined,
              title: 'Aucune adresse enregistrée',
              message: 'Ajoute une adresse pour commencer à commander.',
              actionLabel: 'Ajouter une adresse',
              onAction: () => _add(context),
            )
          : ListView(
              padding: const EdgeInsets.all(AppSpacing.m),
              children: [
                ...session.addresses.map((a) {
                  final selected = session.selectedAddress?.id == a.id;
                  final zone = session.allZones
                      .where((z) => z.id == a.zoneId)
                      .firstOrNull;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.s + 4),
                    child: AppCard(
                      onTap: () {
                        context.read<SessionController>().selectAddress(a);
                        context.read<CartController>().setAddress(a);
                        if (zone != null) {
                          context.read<CartController>().setZone(zone);
                        }
                        if (picking) _done(context);
                      },
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            selected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_unchecked,
                            color: selected
                                ? AppColors.primaryDeep
                                : AppColors.secondaryText,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(a.label, style: t.titleSmall),
                                    if (a.isDefault) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppColors.surfaceSoft,
                                          borderRadius: BorderRadius.circular(
                                            AppRadius.pill,
                                          ),
                                        ),
                                        child: Text(
                                          'Par défaut',
                                          style: t.labelSmall?.copyWith(
                                            color: AppColors.primaryDark,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${a.line1}\n${a.district}, ${a.city}',
                                  style: t.bodySmall?.copyWith(
                                    color: AppColors.secondaryText,
                                  ),
                                ),
                                if (zone != null)
                                  Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Text(
                                      zone.served
                                          ? 'Livraison ${Formatters.price(zone.deliveryFee)} · ~${zone.etaMinutes} min'
                                          : 'Zone non desservie',
                                      style: t.labelSmall?.copyWith(
                                        color: zone.served
                                            ? AppColors.success
                                            : AppColors.danger,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          PopupMenuButton<String>(
                            icon: const Icon(
                              Icons.more_vert,
                              color: AppColors.secondaryText,
                            ),
                            onSelected: (v) {
                              if (v == 'edit') {
                                context.push(
                                  '${AppRoutes.addressEdit}?id=${a.id}',
                                );
                              } else if (v == 'delete') {
                                _confirmDelete(context, a);
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Text('Modifier'),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Supprimer'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ],
            ),
      bottomNavigationBar: StickyActionBar(
        child: ElevatedButton.icon(
          onPressed: () => _add(context),
          icon: const Icon(Icons.add_location_alt_outlined, size: 18),
          label: const Text('Ajouter une adresse'),
        ),
      ),
    );
  }
}

Future<void> _confirmDelete(BuildContext context, Address address) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Supprimer cette adresse ?'),
      content: Text(
        '« ${address.label} » sera retirée de tes adresses.'
        '${switch (address.plannedMeals) {
          0 => '',
          1 => ' 1 repas prévu perdra son adresse : tu devras en choisir une autre.',
          final n => ' $n repas prévus perdront leur adresse : tu devras en choisir une autre.',
        }}',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Annuler'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Supprimer'),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;
  final messenger = ScaffoldMessenger.of(context);
  try {
    await context.read<SessionController>().deleteAddress(address.id);
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(
        content: Text('Suppression impossible : ${userErrorMessage(e)}'),
      ),
    );
  }
}

/// EX-20 — Création / modification d'adresse avec validations.
class AddressEditPage extends StatefulWidget {
  const AddressEditPage({super.key, this.addressId});
  final String? addressId;

  @override
  State<AddressEditPage> createState() => _AddressEditPageState();
}

class _AddressEditPageState extends State<AddressEditPage> {
  final _formKey = GlobalKey<FormState>();
  final _label = TextEditingController();
  final _line1 = TextEditingController();
  final _district = TextEditingController();
  final _instructions = TextEditingController();
  String _zoneId = '';
  bool _isDefault = false;
  bool _saving = false;
  Address? _existing;
  LatLng? _point;
  List<String>? _coveredZoneIds;
  Set<String> _pinZoneIds = const {};

  /// The server refuses an address without GPS in a zone that has a perimeter.
  bool get _needsPin => _point == null && _pinZoneIds.contains(_zoneId);

  @override
  void initState() {
    super.initState();
    context.read<MapsRepository>().areas().then((areas) {
      if (mounted) setState(() => _pinZoneIds = areas.zoneIds);
    }, onError: (_) {}); // Unknown perimeters: the server still checks on save.
    final session = context.read<SessionController>();
    final zones = session.allZones;
    if (zones.isNotEmpty) {
      _zoneId = zones.any((z) => z.id == session.zone.id)
          ? session.zone.id
          : zones.first.id;
    }
    final id = widget.addressId;
    if (id != null) {
      final found = context
          .read<SessionController>()
          .addresses
          .where((a) => a.id == id)
          .firstOrNull;
      if (found != null) {
        _existing = found;
        if (found.latitude != null && found.longitude != null) {
          _point = LatLng(found.latitude!, found.longitude!);
        }
        _label.text = found.label;
        _line1.text = found.line1;
        _district.text = found.district;
        _instructions.text = found.instructions ?? '';
        _zoneId = found.zoneId;
        _isDefault = found.isDefault;
      }
    }
  }

  @override
  void dispose() {
    _label.dispose();
    _line1.dispose();
    _district.dispose();
    _instructions.dispose();
    super.dispose();
  }

  /// The map fills an empty field, or one it filled itself; never what the
  /// customer typed.
  final _fromMap = <TextEditingController, String>{};
  void _suggest(TextEditingController field, String value) {
    if (value.isEmpty) return;
    if (field.text.trim().isNotEmpty && field.text != _fromMap[field]) return;
    field.text = value;
    _fromMap[field] = value;
  }

  Future<void> _pickLocation() async {
    final result = await showModalBottomSheet<AddressMapSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => SizedBox(
        height: MediaQuery.sizeOf(context).height * .92,
        child: AddressMapPicker(initialPoint: _point),
      ),
    );
    if (result == null || !mounted) return;
    setState(() {
      _point = result.place.point;
      _suggest(_line1, result.place.address);
      _suggest(_district, result.place.district);
      _coveredZoneIds = result.coverage.configured
          ? result.coverage.zoneIds
          : null;
      final covered = _coveredZoneIds;
      if (covered != null && covered.isNotEmpty && !covered.contains(_zoneId)) {
        _zoneId = covered.first;
      }
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final zones = context.read<SessionController>().allZones;
    if (!zones.any((z) => z.id == _zoneId) ||
        (_coveredZoneIds != null && !_coveredZoneIds!.contains(_zoneId))) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choisis une zone desservant ce repère.')),
      );
      return;
    }
    if (_needsPin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Place le repère sur la carte : cette zone en a besoin.',
          ),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    final now = DateTime.now();
    final session = context.read<SessionController>();
    final zone = session.allZones.firstWhere((z) => z.id == _zoneId);
    final address = Address(
      id: _existing?.id ?? 'addr_${now.microsecondsSinceEpoch}',
      userId: session.user?.id ?? '',
      label: _label.text.trim(),
      line1: _line1.text.trim(),
      district: _district.text.trim(),
      city: zone.city,
      zoneId: _zoneId,
      instructions: _instructions.text.trim().isEmpty
          ? null
          : _instructions.text.trim(),
      isDefault: _isDefault,
      latitude: _point?.latitude,
      longitude: _point?.longitude,
      createdAt: _existing?.createdAt ?? now,
      updatedAt: now,
    );
    try {
      await context.read<SessionController>().saveAddress(address);
      if (!mounted) return;
      final savedAddress = context.read<SessionController>().selectedAddress;
      // Saving again from this page edits this address, it adds no other one.
      _existing = savedAddress;
      context.read<CartController>().setAddress(savedAddress);
      context.read<CartController>().setZone(zone);
      if (!zone.served) {
        context.push(
          '${AppRoutes.zoneUnavailable}?zone=${Uri.encodeComponent(zone.name)}',
        );
      } else {
        context.canPop() ? context.pop(true) : context.go(AppRoutes.addresses);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Enregistrement impossible : ${userErrorMessage(e)}'),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final zones = context.watch<SessionController>().allZones;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        leading: const AppBackButton(fallback: AppRoutes.account),
        title: Text(
          _existing == null ? 'Nouvelle adresse' : 'Modifier l\'adresse',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.m),
          children: [
            OutlinedButton.icon(
              // Search and GPS go through the server: usable even without map tiles.
              onPressed: _saving ? null : _pickLocation,
              icon: const Icon(Icons.map_outlined),
              label: Text(
                _point == null
                    ? 'Choisir sur la carte'
                    : 'Modifier le repère sur la carte',
              ),
            ),
            if (!MapsConfig.enabled) const SizedBox(height: AppSpacing.s),
            if (!MapsConfig.enabled)
              const Text(
                'Carte non affichée : recherche ton adresse ou utilise ta position pour placer le repère.',
              ),
            if (_needsPin)
              Text(
                'Cette zone demande un repère sur la carte pour être livrée.',
                style: t.bodySmall?.copyWith(color: AppColors.danger),
              ),
            if (_point != null)
              Text(
                'Repère : ${_point!.latitude.toStringAsFixed(5)}, ${_point!.longitude.toStringAsFixed(5)}',
              ),
            const SizedBox(height: AppSpacing.m),
            TextFormField(
              controller: _label,
              maxLength: 80,
              decoration: const InputDecoration(
                labelText: 'Nom de l\'adresse',
                hintText: 'Maison, Bureau…',
              ),
              validator: (v) =>
                  FormValidators.text(v, label: 'Nom', min: 2, max: 80),
            ),
            const SizedBox(height: AppSpacing.m),
            TextFormField(
              controller: _line1,
              maxLength: 250,
              decoration: const InputDecoration(
                labelText: 'Adresse',
                hintText: 'Rue, résidence, numéro de porte',
              ),
              validator: (v) =>
                  FormValidators.text(v, label: 'Adresse', min: 5, max: 250),
            ),
            const SizedBox(height: AppSpacing.m),
            TextFormField(
              controller: _district,
              maxLength: 120,
              decoration: const InputDecoration(labelText: 'Quartier'),
              validator: (v) =>
                  FormValidators.text(v, label: 'Quartier', max: 120),
            ),
            const SizedBox(height: AppSpacing.m),
            Text('Zone de livraison', style: t.titleSmall),
            const SizedBox(height: AppSpacing.s),
            RadioGroup<String>(
              groupValue: _zoneId,
              onChanged: (v) => setState(() => _zoneId = v ?? _zoneId),
              child: Column(
                children: [
                  for (final z in zones)
                    RadioListTile<String>(
                      value: z.id,
                      activeColor: AppColors.primary,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        z.name,
                        style: t.titleSmall?.copyWith(fontSize: 14),
                      ),
                      subtitle: Text(
                        z.served
                            ? '${Formatters.price(z.deliveryFee)} · ~${z.etaMinutes} min'
                            : 'Non desservie actuellement',
                        style: t.bodySmall?.copyWith(
                          color: z.served
                              ? AppColors.secondaryText
                              : AppColors.danger,
                        ),
                      ),
                      enabled:
                          _coveredZoneIds == null ||
                          _coveredZoneIds!.contains(z.id),
                    ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            TextFormField(
              controller: _instructions,
              maxLength: 1000,
              validator: (v) => FormValidators.text(
                v,
                label: 'Instructions',
                min: 0,
                max: 1000,
                multiline: true,
              ),
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Instructions pour le livreur (optionnel)',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: AppSpacing.s),
            SwitchListTile(
              value: _isDefault,
              activeThumbColor: AppColors.primary,
              contentPadding: EdgeInsets.zero,
              title: Text(
                'Définir comme adresse par défaut',
                style: t.titleSmall?.copyWith(fontSize: 14),
              ),
              onChanged: (v) => setState(() => _isDefault = v),
            ),
          ],
        ),
      ),
      bottomNavigationBar: StickyActionBar(
        child: ElevatedButton(
          onPressed: _saving ? null : _save,
          child: _saving
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('Enregistrer'),
        ),
      ),
    );
  }
}

/// EX-21 — Zone non desservie.
class ZoneUnavailablePage extends StatelessWidget {
  const ZoneUnavailablePage({super.key, this.zoneName});
  final String? zoneName;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      leading: const AppBackButton(fallback: AppRoutes.account),
      title: const Text('Zone non desservie'),
    ),
    body: AppStateMessage(
      icon: Icons.location_off_outlined,
      tone: AppStateTone.danger,
      title: '${zoneName ?? 'Cette zone'} n\'est pas encore livrée',
      message: 'Notre cuisine ne livre pas encore cette zone. Choisis une autre adresse ou reviens bientôt.',
      actionLabel: 'Choisir une autre zone',
      onAction: () =>
          context.canPop() ? context.pop() : context.go(AppRoutes.home),
    ),
  );
}
