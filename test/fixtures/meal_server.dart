import 'package:http/http.dart' as http;

import 'group_server.dart';

/// Le lundi des semaines d'essai : les dates viennent du serveur, pas de l'horloge du test.
const monday = '2027-01-04',
    wednesday = '2027-01-06',
    nextMonday = '2027-01-11';

Map<String, dynamic> mealLineJson({
  String product = 'meal',
  int quantity = 1,
  List<Map<String, dynamic>> modifiers = const [],
}) => {
  'productId': product,
  'productName': 'Garba royal',
  'imageAsset': '',
  'variantId': null,
  'variantLabel': null,
  'quantity': quantity,
  'unitBasePrice': 3500,
  'unitPrice': 3500,
  'note': null,
  'modifiers': modifiers,
  'removals': <Object>[],
};

/// Un repas, comme `GET /schedules/week` l'écrit.
Map<String, dynamic> mealJson(
  String id, {
  String week = monday,
  String date = wednesday,
  String time = '12:00',
  String name = 'Déjeuner au bureau',
  String state = 'PLANNED',
  String? reason,
  bool recurring = true,
  bool changed = false,
  bool deleted = false,
  bool automatic = false,
  String automation = 'OFF',
  int version = 3,
  int weekVersion = 0,
  int? total = 4500,
  int covered = 0,
  bool orderable = false,
  Map<String, dynamic>? address = const {'id': 'a1', 'label': 'Bureau'},
  List<Map<String, dynamic>>? lines,
  Map<String, dynamic>? order,
}) {
  final dishes = lines ?? [mealLineJson()];
  final end =
      '${time.endsWith('30') ? '${int.parse(time.substring(0, 2)) + 1}'.padLeft(2, '0') : time.substring(0, 2)}:${time.endsWith('30') ? '00' : '30'}';
  return {
    'scheduleId': id,
    'monday': week,
    'version': version,
    'weekVersion': weekVersion,
    'name': name,
    'recurring': recurring,
    'deleted': deleted,
    'dayOfWeek': DateTime.parse('${date}T00:00:00Z').weekday,
    'startsOn': date,
    'endsOn': null,
    'changed': changed,
    'date': date,
    'time': time,
    'startsAt': '${date}T$time:00.000Z',
    'endsAt': '${date}T$end:00.000Z',
    'slotLabel': '$time – $end',
    'timezone': 'Africa/Abidjan',
    'address': address,
    'lines': dishes,
    'items': [
      for (final line in dishes)
        {
          'productId': line['productId'],
          'quantity': line['quantity'],
          'name': line['productName'],
          'imageAsset': '',
          'details': '',
          'lineTotal': 3500,
        },
    ],
    'state': state,
    'reason': reason == null ? null : {'code': 'REASON', 'message': reason},
    'estimate': total == null
        ? null
        : {
            'subtotal': total - 1000,
            'deliveryFee': 1000,
            'total': total,
            'covered': covered,
          },
    'orderable': orderable,
    'automation': automation,
    'automatic': automatic,
    'order': order,
  };
}

Map<String, dynamic> weekJson({
  String week = monday,
  String? previous = '2026-12-28',
  String? next = nextMonday,
  bool enabled = true,
  bool automation = false,
  List<Map<String, dynamic>> meals = const [],
  int total = 0,
  int covered = 0,
}) => {
  'enabled': enabled,
  'automationEnabled': automation,
  'monday': week,
  'previous': previous,
  'next': next,
  'today': monday,
  'lastDate': '2027-03-07',
  'timezone': 'Africa/Abidjan',
  'meals': meals,
  'estimate': {'total': total, 'covered': covered},
};

/// Le planning vu par Express : une semaine, les heures possibles, et chaque écriture acceptée.
class MealRoutes {
  Map<String, dynamic> week = weekJson();
  List<String> times = ['12:00', '12:30', '19:00'];
  List<Map<String, dynamic>> copied = [];

  /// L'accord de la série, tel qu'il est relu après chaque écriture.
  Map<String, dynamic>? automation;

  http.Response call(http.Request r) {
    final path = r.url.path.replaceFirst('/api/v1/schedules', '');
    if (path == '/week') {
      final start = r.url.queryParameters['start'];
      return reply(start == null ? week : {...week, 'monday': start});
    }
    if (path == '/times') {
      return reply({
        'date': r.url.queryParameters['date'],
        'timezone': 'Africa/Abidjan',
        'times': times,
      });
    }
    if (path.endsWith('/automation')) return reply(automation);
    if (path == '/copy') return reply({'items': copied});
    if (r.method == 'DELETE') return reply({'deleted': true});
    return reply(mealJson('new'));
  }
}
