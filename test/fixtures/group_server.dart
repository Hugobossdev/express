import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:miadounou/core/repositories/groups_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';

/// Une ligne de groupe, comme le serveur l'envoie à son auteur ou à l'organisateur.
Map<String, dynamic> groupLine(
  String id, {
  String product = 'Garba royal',
  int quantity = 1,
  int price = 3500,
  int? was,
  String? blocked,
  bool mine = true,
  String? note,
}) => {
  'id': id,
  'version': 1,
  'productId': 'meal',
  'productName': product,
  'imageAsset': '',
  'variantLabel': null,
  'options': <String>['Arachide'],
  'quantity': quantity,
  'unitPrice': price,
  'lineTotal': price * quantity,
  'previousUnitPrice': was,
  'blocked': blocked == null
      ? null
      : {'code': 'GROUP_LINE_SOLD_OUT', 'message': blocked},
  if (mine)
    'line': {
      'id': id,
      'productId': 'meal',
      'productName': product,
      'imageAsset': '',
      'variantId': null,
      'variantLabel': null,
      'quantity': quantity,
      'unitBasePrice': price,
      'unitPrice': price,
      'note': note,
      'modifiers': <Object>[],
      'removals': <Object>[],
    },
};

Map<String, dynamic> groupMember(
  String id,
  String name, {
  bool done = false,
  bool owner = false,
  bool me = false,
  List<Map<String, dynamic>> lines = const [],
}) => {
  'id': id,
  'name': name,
  'done': done,
  'owner': owner,
  'me': me,
  'subtotal': lines.fold<int>(0, (sum, l) => sum + (l['lineTotal'] as int)),
  'lines': lines,
};

/// La vue d'un groupe, telle que le serveur la renvoie à l'organisateur ou à un participant.
Map<String, dynamic> groupJson({
  String id = 'g1',
  String status = 'OPEN',
  bool owner = true,
  int version = 1,
  List<Map<String, dynamic>>? members,
  DateTime? expiresAt,
  String? requestedTime,
  String? slotLabel,
  String? orderId,
  String? orderStep,
  bool canResume = false,
  Map<String, dynamic>? quote,
  Map<String, dynamic>? totals,
}) {
  final people =
      members ??
      [
        groupMember('m1', 'Koffi', owner: true, me: owner),
        groupMember('m2', 'Awa', me: !owner),
      ];
  final me = people.firstWhere((m) => m['me'] == true);
  final subtotal = people.fold<int>(0, (s, m) => s + (m['subtotal'] as int));
  return {
    'id': id,
    'name': 'Midi bureau',
    'status': status,
    'role': owner ? 'OWNER' : 'MEMBER',
    'version': version,
    'createdAt': '2027-01-01T09:00:00.000Z',
    'expiresAt': (expiresAt ?? DateTime.now().add(const Duration(hours: 1)))
        .toUtc()
        .toIso8601String(),
    'deadlineLabel': 'Aujourd’hui 11:30',
    'closesAt': DateTime.now()
        .add(const Duration(hours: 3))
        .toUtc()
        .toIso8601String(),
    'requestedTime': requestedTime,
    'slotLabel': slotLabel,
    'timezone': 'Africa/Abidjan',
    'kitchen': {'id': 'k1', 'name': 'Cuisine Cocody'},
    'area': 'Cocody',
    'ownerName': 'Koffi',
    'me': {'id': me['id'], 'name': me['name'], 'done': me['done']},
    'members': people,
    'orderStep': orderStep,
    if (owner || orderStep == null) ...{
      'totals':
          totals ??
          {
            'subtotal': subtotal,
            'deliveryFee': 1000,
            'discount': 0,
            'serviceFee': 0,
            'total': subtotal + 1000,
            'currency': 'XOF',
          },
      'portions': 2,
      'slotPortions': null,
    },
    if (owner) ...{
      'code': '7KQM4XPA',
      'link': 'https://express.example.test/#/groupe/rejoindre?code=7KQM4XPA',
      'addressId': 'a1',
      'orderId': orderId,
      'canResume': canResume,
      'quote': quote,
    },
  };
}

http.Response reply(Object? data, [int status = 200, String code = 'ERROR']) =>
    http.Response(
      jsonEncode(
        status < 400
            ? {'data': data}
            : {
                'error': {'code': code, 'message': data},
              },
      ),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// Un faux serveur : chaque demande est notée, puis reçoit la prochaine réponse prévue ou [view].
class GroupServer {
  GroupServer([Map<String, dynamic>? view]) : view = view ?? groupJson();
  Map<String, dynamic> view;
  final calls = <http.Request>[];

  /// Réponses prévues, dans l'ordre ; une `Future` jamais finie garde la demande en attente.
  final next = <FutureOr<http.Response> Function(http.Request)>[];

  late final api = HttpApiClient(
    baseUrl: 'https://api.example.test/api/v1',
    client: MockClient((r) async {
      calls.add(r);
      return next.isEmpty ? answer(r) : await next.removeAt(0)(r);
    }),
  )..accessToken = 'token';
  late final repository = GroupsRepository(api);

  /// Réponse ordinaire ; un test d'écran la remplace pour ajouter des routes.
  http.Response Function(http.Request) answer = (_) => reply(null);

  void serveView() => answer = (_) => reply(view);

  List<http.Request> get reads =>
      calls.where((r) => r.method == 'GET').toList();
  List<http.Request> get writes =>
      calls.where((r) => r.method != 'GET').toList();
}
