import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/repositories/compositions_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/meal_draft.dart';
import 'package:miadounou/core/state/meal_week_controller.dart';
import 'package:miadounou/core/state/session_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/nav.dart';
import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:miadounou/shared/widgets/app_back_button.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/shared/widgets/brand_widgets.dart';
import 'package:miadounou/theme.dart';

import 'meal_scope.dart';

/// Demande un jour parmi ceux que le serveur accepte.
Future<String?> pickDay(
  BuildContext context, {
  required String value,
  required String first,
  required String last,
}) async {
  final from = DateTime.parse(first), to = DateTime.parse(last);
  final wanted = DateTime.parse(value);
  final day = await showDatePicker(
    context: context,
    initialDate: wanted.isBefore(from)
        ? from
        : wanted.isAfter(to)
        ? to
        : wanted,
    firstDate: from,
    lastDate: to,
  );
  if (day == null) return null;
  return DateTime.utc(
    day.year,
    day.month,
    day.day,
  ).toIso8601String().substring(0, 10);
}

/// Un repas prévu : ses plats, son jour, son heure et son adresse.
class MealEditPage extends StatefulWidget {
  const MealEditPage({super.key});
  @override
  State<MealEditPage> createState() => _MealEditPageState();
}

class _MealEditPageState extends State<MealEditPage> {
  late final _draft = context.read<MealDraft>();
  late final _week = context.read<MealWeekController>();
  late final _name = TextEditingController(text: _draft.meal?.name);
  bool _busy = false;

  /// Un envoi sans réponse : rien ne change, la même demande repart.
  bool _unconfirmed = false;

  /// Le repas a changé ailleurs : cet écran ne peut plus l'enregistrer.
  bool _stale = false;
  String? _error;

  /// Débuts de plage possibles ; nul : en cours de lecture.
  List<String>? _times;
  String? _timesError, _timesFor;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Une série se règle sur sa prochaine date : celle de cette semaine est peut-être passée.
  String get _timesDate {
    final today = _week.week!.today;
    return _draft.meal?.recurring == true &&
            _draft.everyWeek &&
            _draft.date.compareTo(today) <= 0
        ? Formatters.addDays(_draft.date, 7)
        : _draft.date;
  }

  Future<void> _loadTimes({bool again = false}) async {
    final address = addressOf(context.read<SessionController>(), _draft);
    if (address == null) return;
    final date = _timesDate, key = '${address.id}|$date';
    if (key == _timesFor && !again) return;
    setState(() {
      _timesFor = key;
      _times = null;
      _timesError = null;
    });
    try {
      final times = await _week.repository.times(address.id, date);
      if (!mounted || _timesFor != key) return;
      setState(() => _times = times);
      if (!times.contains(_draft.time)) _draft.edit(() => _draft.time = null);
    } catch (error) {
      if (!mounted || _timesFor != key) return;
      setState(() => _timesError = userErrorMessage(error));
    }
  }

  Future<void> _save() async {
    final address = addressOf(context.read<SessionController>(), _draft);
    final refusal = _draft.dishes.isEmpty
        ? 'Ajoute au moins un plat.'
        : address == null
        ? 'Choisis une adresse de livraison.'
        : _draft.time == null
        ? 'Choisis une heure.'
        : null;
    if (refusal != null) return setState(() => _error = refusal);
    setState(() {
      _busy = true;
      _error = null;
    });
    final meal = _draft.meal, changes = _draft.changes;
    final typed = _name.text.trim();
    final name = typed.isEmpty || typed == meal?.name ? null : typed;
    try {
      if (meal == null) {
        await _week.create(
          changes,
          name: name,
          weekly: _draft.weekly,
          endsOn: _draft.weekly ? _draft.endsOn : null,
        );
      } else if (_draft.everyWeek) {
        final end = _draft.endsOn == meal.endsOn ? null : (date: _draft.endsOn);
        if (name != null || end != null || !changes.isEmpty) {
          await _week.update(meal, changes, name: name, endsOn: end);
        }
      } else if (!changes.isEmpty) {
        await _week.setWeek(meal, changes: changes);
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Repas enregistré.')));
      _leave();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _unconfirmed = unconfirmed(error);
        _stale =
            error is ApiException &&
            (error.code == 'MEAL_CHANGED' || error.statusCode == 404);
        _error = _unconfirmed
            ? 'La réponse n’est pas confirmée. La même demande sera renvoyée sans créer de doublon.'
            : userErrorMessage(error);
      });
    }
  }

  void _leave() => !_draft.handed && context.canPop()
      ? context.pop()
      : context.pushReplacement(AppRoutes.mealWeek);

  @override
  Widget build(BuildContext context) {
    final draft = context.watch<MealDraft>();
    final session = context.watch<SessionController>();
    final t = Theme.of(context).textTheme;
    final meal = draft.meal;
    final frozen = _busy || _unconfirmed || _stale;
    final address = addressOf(session, draft);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _loadTimes();
    });
    return AccessibleActions(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          leading: const AppBackButton(fallback: AppRoutes.mealWeek),
          title: Text(meal == null ? 'Nouveau repas' : 'Modifier le repas'),
        ),
        body: IgnorePointer(
          ignoring: frozen,
          child: ListView(
            padding: const EdgeInsets.all(AppSpacing.m),
            children: [
              if (meal != null && meal.recurring && meal.open) ...[
                RadioGroup<bool>(
                  groupValue: draft.everyWeek,
                  onChanged: (every) => draft.edit(() {
                    draft.everyWeek = every!;
                    if (!every && draft.date.compareTo(_week.week!.today) < 0) {
                      draft.date = meal.date;
                    }
                  }),
                  child: const Column(
                    children: [
                      RadioListTile(
                        contentPadding: EdgeInsets.zero,
                        value: false,
                        title: Text('Seulement cette semaine'),
                      ),
                      RadioListTile(
                        contentPadding: EdgeInsets.zero,
                        value: true,
                        title: Text('Toutes les semaines'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.s),
              ],
              if (meal != null && meal.changed && draft.everyWeek) ...[
                const AppNotice(
                  message: 'Cette semaine a été modifiée à part. Seuls les champs que tu changes ici s’appliqueront aux autres semaines.',
                ),
                const SizedBox(height: AppSpacing.m),
              ],
              _heading('Plats', t),
              for (final dish in draft.dishes) _dish(context, dish),
              if (draft.dishes.length < MealDraft.maxDishes)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => context.push(AppRoutes.mealMenu),
                    icon: const Icon(Icons.add),
                    label: const Text('Ajouter un plat'),
                  ),
                ),
              const SizedBox(height: AppSpacing.m),
              _heading('Livraison', t),
              const SizedBox(height: AppSpacing.s),
              if (session.addresses.isNotEmpty)
                DropdownButtonFormField<String>(
                  key: ValueKey('adresse-${address?.id}'),
                  initialValue: address?.id,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Adresse'),
                  items: [
                    for (final choice in session.addresses)
                      DropdownMenuItem(
                        value: choice.id,
                        child: Text('${choice.label}, ${choice.district}'),
                      ),
                  ],
                  onChanged: (id) => draft.edit(() => draft.addressId = id),
                )
              else if (session.addressesLoading)
                const LinearProgressIndicator()
              else
                TextButton.icon(
                  onPressed: () => context.push(AppRoutes.addresses),
                  icon: const Icon(Icons.add_location_alt_outlined),
                  label: const Text('Ajouter une adresse'),
                ),
              const SizedBox(height: AppSpacing.m),
              _day(context, draft),
              const SizedBox(height: AppSpacing.m),
              if (address != null) _time(draft),
              if (meal == null)
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: draft.weekly,
                  title: const Text('Chaque semaine'),
                  subtitle: const Text(
                    'Le même repas, le même jour. Rien n’est commandé tout seul.',
                  ),
                  onChanged: (weekly) =>
                      draft.edit(() => draft.weekly = weekly),
                ),
              if (draft.weekly || (meal?.recurring == true && draft.everyWeek))
                _end(context, draft),
              if (meal == null || draft.everyWeek) ...[
                const SizedBox(height: AppSpacing.m),
                TextField(
                  controller: _name,
                  enabled: !frozen,
                  maxLength: 120,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Nom du repas (facultatif)',
                    hintText: 'Déjeuner au bureau',
                  ),
                ),
              ],
            ],
          ),
        ),
        bottomNavigationBar: StickyActionBar(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null) ...[
                Semantics(
                  liveRegion: true,
                  child: AppNotice(
                    message: _error!,
                    tone: AppNoticeTone.danger,
                    icon: Icons.error_outline,
                  ),
                ),
                const SizedBox(height: AppSpacing.s),
              ],
              ElevatedButton(
                onPressed: _busy
                    ? null
                    : _stale
                    ? _leave
                    : _save,
                child: Text(
                  _busy
                      ? 'Enregistrement…'
                      : _stale
                      ? 'Revoir la semaine'
                      : _unconfirmed
                      ? 'Vérifier l’envoi'
                      : 'Enregistrer',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _heading(String text, TextTheme t) =>
      Semantics(header: true, child: Text(text, style: t.titleMedium));

  Widget _dish(BuildContext context, CartItem dish) {
    final t = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.s),
      child: AppCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${dish.quantity} × ${dish.productName}',
                    style: t.titleSmall,
                  ),
                  if (dish.summaryLine.isNotEmpty)
                    Text(
                      dish.summaryLine,
                      style: t.bodySmall?.copyWith(
                        color: AppColors.secondaryText,
                      ),
                    ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Modifier ${dish.productName}',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push(
                AppRoutes.mealDish(dish.productId, lineId: dish.id),
              ),
            ),
            IconButton(
              tooltip: 'Retirer ${dish.productName}',
              icon: const Icon(Icons.delete_outline, color: AppColors.danger),
              onPressed: () => _draft.remove(dish),
            ),
          ],
        ),
      ),
    );
  }

  Widget _day(BuildContext context, MealDraft draft) {
    final week = _week.week!, meal = draft.meal;
    if (meal != null && meal.recurring) {
      final days = [
        for (var i = 0; i < 7; i++) Formatters.addDays(meal.monday, i),
      ].where((day) => draft.everyWeek || day.compareTo(week.today) >= 0);
      return DropdownButtonFormField<String>(
        key: ValueKey('jour-${draft.everyWeek}'),
        initialValue: draft.date,
        isExpanded: true,
        decoration: const InputDecoration(labelText: 'Jour'),
        items: [
          for (final day in days)
            DropdownMenuItem(
              value: day,
              child: Text(
                draft.everyWeek
                    ? 'Chaque ${Formatters.day(day).split(' ').first}'
                    : Formatters.dayLabel(day, today: week.today),
              ),
            ),
        ],
        onChanged: (day) => draft.edit(() => draft.date = day!),
      );
    }
    return _DateField(
      label: 'Jour',
      text: Formatters.dayLabel(draft.date, today: week.today),
      onTap: () async {
        final day = await pickDay(
          context,
          value: draft.date,
          first: week.today,
          last: week.lastDate,
        );
        if (day != null) draft.edit(() => draft.date = day);
      },
    );
  }

  Widget _time(MealDraft draft) {
    final times = _times;
    if (_timesError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppNotice(
            tone: AppNoticeTone.warning,
            title: 'Heures indisponibles',
            message: _timesError!,
          ),
          TextButton(
            onPressed: () => _loadTimes(again: true),
            child: const Text('Réessayer'),
          ),
        ],
      );
    }
    if (times == null) return const LinearProgressIndicator();
    if (times.isEmpty) {
      return const AppNotice(
        tone: AppNoticeTone.warning,
        message: 'La cuisine est fermée ce jour-là. Choisis un autre jour.',
      );
    }
    return DropdownButtonFormField<String>(
      key: ValueKey('heure-$_timesFor-${draft.time}'),
      initialValue: times.contains(draft.time) ? draft.time : null,
      isExpanded: true,
      decoration: const InputDecoration(labelText: 'Heure'),
      items: [
        for (final time in times)
          DropdownMenuItem(value: time, child: Text(_slot(time))),
      ],
      onChanged: (time) => draft.edit(() => draft.time = time),
    );
  }

  /// Une plage de trente minutes, comme le serveur l'écrira.
  static String _slot(String time) {
    final end = DateTime.parse('2000-01-01T$time:00Z')
        .add(const Duration(minutes: 30))
        .toIso8601String()
        .substring(11, 16);
    return '$time – $end';
  }

  Widget _end(BuildContext context, MealDraft draft) => Row(
    children: [
      Expanded(
        child: _DateField(
          label: 'Dernier jour (facultatif)',
          text: draft.endsOn == null
              ? 'Sans fin'
              : '${Formatters.day(draft.endsOn!)} ${draft.endsOn!.substring(0, 4)}',
          onTap: () async {
            final day = await pickDay(
              context,
              value: draft.endsOn ?? draft.date,
              first: _week.week!.today,
              last: Formatters.addDays(_week.week!.today, 365),
            );
            if (day != null) draft.edit(() => draft.endsOn = day);
          },
        ),
      ),
      if (draft.endsOn != null)
        IconButton(
          tooltip: 'Retirer la date de fin',
          icon: const Icon(Icons.close),
          onPressed: () => draft.edit(() => draft.endsOn = null),
        ),
    ],
  );
}

/// Une date à toucher, à l'aspect des autres champs.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.label,
    required this.text,
    required this.onTap,
  });
  final String label, text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: InkWell(
      onTap: onTap,
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today_outlined, size: 18),
        ),
        child: Text(text),
      ),
    ),
  );
}
