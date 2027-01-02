import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'package:miadounou/core/models/meal_week.dart';
import 'package:miadounou/core/repositories/compositions_repository.dart';
import 'package:miadounou/core/state/meal_week_controller.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/core/validation/user_error_message.dart';
import 'package:miadounou/shared/widgets/accessible_actions.dart';
import 'package:miadounou/shared/widgets/app_state_views.dart';
import 'package:miadounou/theme.dart';

import 'meal_edit_page.dart';

/// Copie un jour ou une semaine, après avoir montré ce qui sera ajouté.
class CopyWeekSheet extends StatefulWidget {
  const CopyWeekSheet({super.key, this.day});

  /// Nul : toute la semaine affichée.
  final String? day;

  static Future<void> show(BuildContext context, {String? day}) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => CopyWeekSheet(day: day),
      );

  @override
  State<CopyWeekSheet> createState() => _CopyWeekSheetState();
}

class _CopyWeekSheetState extends State<CopyWeekSheet> {
  late final _controller = context.read<MealWeekController>();
  late final _week = _controller.week!;
  late final bool _whole = widget.day == null;
  late final String _from = widget.day ?? _week.monday;
  late String _to = _start();
  List<CopiedMeal>? _preview;
  bool _busy = false, _unconfirmed = false;
  String? _error;
  int _reads = 0;

  /// La semaine ou le jour qui suit, jamais dans le passé.
  String _start() {
    final next = Formatters.addDays(_from, _whole ? 7 : 1);
    final first = _whole ? Formatters.mondayOf(_week.today) : _week.today;
    final last = _whole ? Formatters.mondayOf(_week.lastDate) : _week.lastDate;
    return next.compareTo(first) < 0
        ? first
        : next.compareTo(last) > 0
        ? last
        : next;
  }

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    final read = ++_reads;
    setState(() {
      _preview = null;
      _error = null;
    });
    try {
      final items = await _controller.repository.copy(
        wholeWeek: _whole,
        from: _from,
        to: _to,
        preview: true,
      );
      if (mounted && read == _reads) setState(() => _preview = items);
    } catch (error) {
      if (mounted && read == _reads) {
        setState(() => _error = userErrorMessage(error));
      }
    }
  }

  Future<void> _copy() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      final items = await _controller.copy(
        wholeWeek: _whole,
        from: _from,
        to: _to,
      );
      if (!mounted) return;
      Navigator.of(context).pop();
      final added = items.where((i) => i.result == CopyResult.added).length;
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            added == 0
                ? 'Aucun repas ajouté.'
                : added == 1
                ? '1 repas ajouté.'
                : '$added repas ajoutés.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _unconfirmed = unconfirmed(error);
        _error = _unconfirmed
            ? 'La réponse n’est pas confirmée. La même demande sera renvoyée sans créer de doublon.'
            : userErrorMessage(error);
      });
    }
  }

  void _target(String? to) {
    if (to == null || to == _to) return;
    _to = to;
    _read();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final items = _preview;
    final added = items?.where((i) => i.result == CopyResult.added).length ?? 0;
    return AccessibleActions(
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.m,
            0,
            AppSpacing.m,
            AppSpacing.m,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Semantics(
                header: true,
                child: Text(
                  _whole
                      ? 'Copier la semaine du ${Formatters.week(_from)}'
                      : 'Copier ${Formatters.day(_from)}',
                  style: t.titleLarge,
                ),
              ),
              const SizedBox(height: AppSpacing.m),
              IgnorePointer(
                ignoring: _busy || _unconfirmed,
                child: _whole
                    ? DropdownButtonFormField<String>(
                        initialValue: _to,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Vers'),
                        items: [
                          for (
                            var monday = Formatters.mondayOf(_week.today);
                            monday.compareTo(_week.lastDate) <= 0;
                            monday = Formatters.addDays(monday, 7)
                          )
                            DropdownMenuItem(
                              value: monday,
                              child: Text(Formatters.week(monday)),
                            ),
                        ],
                        onChanged: _target,
                      )
                    : OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(
                          'Vers : ${Formatters.dayLabel(_to, today: _week.today)}',
                        ),
                        onPressed: () async => _target(
                          await pickDay(
                            context,
                            value: _to,
                            first: _week.today,
                            last: _week.lastDate,
                          ),
                        ),
                      ),
              ),
              const SizedBox(height: AppSpacing.m),
              if (_error != null) ...[
                Semantics(
                  liveRegion: true,
                  child: AppNotice(
                    tone: AppNoticeTone.danger,
                    icon: Icons.error_outline,
                    message: _error!,
                  ),
                ),
                if (items == null)
                  TextButton(onPressed: _read, child: const Text('Réessayer')),
              ] else if (items == null)
                const LinearProgressIndicator(),
              for (final item in items ?? const <CopiedMeal>[])
                MergeSemantics(
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(item.name),
                    subtitle: Text(
                      '${Formatters.dayLabel(item.date, today: _week.today)} à ${item.time}\n${item.result.label}',
                    ),
                  ),
                ),
              if (items != null) ...[
                const SizedBox(height: AppSpacing.s),
                if (added == 0)
                  const Text('Rien à ajouter', textAlign: TextAlign.center)
                else
                  ElevatedButton(
                    onPressed: _busy ? null : _copy,
                    child: Text(
                      _busy
                          ? 'Copie…'
                          : _unconfirmed
                          ? 'Vérifier l’envoi'
                          : 'Ajouter $added repas',
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
