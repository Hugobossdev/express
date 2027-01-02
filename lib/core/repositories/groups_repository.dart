import '../models/cart_models.dart';
import '../models/group_order.dart';
import 'compositions_repository.dart';
import 'http_api_client.dart';
import 'http_repositories.dart';

/// Une plage choisie ; `null` à l'intérieur : dès que possible.
/// Ne pas donner de [GroupSlot] garde la plage du groupe.
class GroupSlot {
  const GroupSlot(this.start);
  final DateTime? start;
}

class GroupsRepository {
  GroupsRepository(this._api) : _writes = RetriedWrites(_api);
  final HttpApiClient _api;
  final RetriedWrites _writes;

  bool get signedIn => _api.accessToken != null;

  /// Change avec le compte connecté.
  int get session => _api.sessionGeneration;

  /// Les groupes les plus récents. Ceux d'avant le panier commun n'ont pas d'écran ici.
  Future<({bool enabled, List<GroupSummary> items, String? nextCursor})> list({
    String? cursor,
  }) async {
    final data = await _api.get(
      '/group-orders${cursor == null ? '' : '?cursor=${Uri.encodeQueryComponent(cursor)}'}',
      authenticated: true,
    ) as Map;
    return (
      enabled: data['enabled'] == true,
      nextCursor: data['nextCursor'] as String?,
      items: [
        for (final row in data['items'] as List)
          if ((row as Map)['role'] != null)
            GroupSummary.fromJson(Map<String, dynamic>.from(row)),
      ],
    );
  }

  Future<GroupOrder> detail(String id) async =>
      _parse(await _api.get(_path(id), authenticated: true));

  Future<GroupOrder> create({
    required String name,
    required String memberName,
    required String addressId,
    required int expiresInMinutes,
    DateTime? requestedTime,
    List<CartItem> items = const [],
  }) => _write('POST', '/group-orders', {
    'name': name,
    'memberName': memberName,
    'addressId': addressId,
    'expiresInMinutes': expiresInMinutes,
    if (requestedTime != null) ..._time(GroupSlot(requestedTime)),
    if (items.isNotEmpty) 'items': [for (final item in items) _line(item)],
  });

  /// Le code part dans le corps : une adresse finirait dans un journal.
  Future<GroupPreview> preview(String code) async => GroupPreview.fromJson(
    Map<String, dynamic>.from(
      await _api.post(
        '/group-orders/preview',
        body: {'code': code},
        authenticated: true,
      ) as Map,
    ),
  );

  Future<GroupOrder> join(String code, String name) =>
      _write('POST', '/group-orders/join', {'code': code, 'name': name});

  Future<GroupOrder> edit(
    String id, {
    String? name,
    int? expiresInMinutes,
    GroupSlot? slot,
    String? addressId,
  }) => _write('PATCH', _path(id), {
    'name': ?name,
    'expiresInMinutes': ?expiresInMinutes,
    ..._time(slot),
    'addressId': ?addressId,
  });

  Future<GroupOrder> replaceCode(String id) =>
      _write('POST', '${_path(id)}/code');

  Future<GroupOrder> updateMe(String id, {bool? done, String? name}) =>
      _write('PUT', '${_path(id)}/me', {'done': ?done, 'name': ?name});

  Future<void> leave(String id) => _writes.send('POST', '${_path(id)}/leave');

  Future<GroupOrder> removeMember(String id, String memberId) =>
      _write('DELETE', '${_path(id)}/members/$memberId');

  Future<GroupOrder> addLine(String id, CartItem item) =>
      _write('POST', '${_path(id)}/lines', {'line': _line(item)});

  Future<GroupOrder> updateLine(String id, GroupLine line, CartItem item) =>
      _write('PUT', '${_path(id)}/lines/${line.id}', {
        'version': line.version,
        'line': _line(item),
      });

  Future<GroupOrder> deleteLine(String id, GroupLine line) =>
      _write('DELETE', '${_path(id)}/lines/${line.id}?version=${line.version}');

  Future<GroupOrder> lock(String id, {GroupSlot? slot, String? couponCode}) =>
      _write('POST', '${_path(id)}/lock', {
        ..._time(slot),
        'couponCode': ?couponCode,
      });

  Future<GroupOrder> reopen(
    String id, {
    int? expiresInMinutes,
    GroupSlot? slot,
  }) => _write('POST', '${_path(id)}/reopen', {
    'expiresInMinutes': ?expiresInMinutes,
    ..._time(slot),
  });

  Future<GroupOrder> cancel(String id) => _write('POST', '${_path(id)}/cancel');

  String _path(String id) => '/group-orders/${Uri.encodeComponent(id)}';

  Map<String, dynamic> _time(GroupSlot? slot) => {
    if (slot != null) 'requestedTime': slot.start?.toUtc().toIso8601String(),
  };

  Map<String, dynamic> _line(CartItem item) =>
      cartLineRequestJson(item)..remove('id');

  Future<GroupOrder> _write(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async => _parse(await _writes.send(method, path, body));

  GroupOrder _parse(Object? row) =>
      GroupOrder.fromJson(Map<String, dynamic>.from(row as Map));
}
