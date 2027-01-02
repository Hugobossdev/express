import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:miadounou/core/models/group_order.dart';
import 'package:miadounou/core/realtime/order_realtime.dart';
import 'package:miadounou/core/repositories/groups_repository.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/state/group_controller.dart';

import 'fixtures/group_server.dart';
import 'order_realtime_test.dart' show TestSocket;

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 5));

void main() {
  late GroupServer server;
  late GroupController group;
  setUp(() {
    server = GroupServer()..serveView();
    group = GroupController(server.repository, 'g1');
  });
  tearDown(() => group.dispose());

  test(
    'le groupe est lu en entier : membres, lignes, totaux et rôle',
    () async {
      server.view = groupJson(
        members: [
          groupMember(
            'm1',
            'Koffi',
            owner: true,
            me: true,
            lines: [groupLine('l1', was: 3000)],
          ),
          groupMember(
            'm2',
            'Awa',
            done: true,
            lines: [groupLine('l2', mine: false, blocked: 'Épuisé')],
          ),
        ],
      );
      await group.refresh();
      final g = group.group!;
      expect(
        [g.status, g.isOwner, g.code],
        [GroupStatus.open, true, '7KQM4XPA'],
      );
      expect(g.members.map((m) => (m.name, m.done, m.subtotal)), [
        ('Koffi', false, 3500),
        ('Awa', true, 3500),
      ]);
      expect(g.totals!.total, 8000);
      final [mine, other] = [for (final m in g.members) m.lines.single];
      expect(
        [mine.previousUnitPrice, mine.item?.productName],
        [3000, 'Garba royal'],
      );
      expect([other.blocked, other.item], ['Épuisé', null]);
      expect(groupStatusOf('FUTUR'), GroupStatus.unknown);
    },
  );

  test(
    'une lecture partie avant une écriture ne remplace pas son résultat',
    () async {
      final late = Completer<http.Response>();
      server.next.add((_) => late.future);
      final reading = group.refresh();
      await settle();
      server.view = groupJson(version: 3);
      await group.setDone(true);
      expect(group.group!.version, 3);
      late.complete(reply(groupJson(version: 2)));
      await reading;
      expect(group.group!.version, 3);
    },
  );

  test('à version égale, la demande la plus récente gagne', () async {
    final late = Completer<http.Response>();
    server.next.add((_) => late.future);
    final reading = group.refresh();
    await settle();
    server.view = groupJson(
      status: 'ORDERED',
      orderStep: 'preparing',
      orderId: 'o1',
    );
    await group.setDone(true);
    late.complete(reply(groupJson()));
    await reading;
    expect(group.group!.status, GroupStatus.ordered);
  });

  test('compte changé pendant la lecture : rien n’est affiché', () async {
    final late = Completer<http.Response>();
    server.next.add((_) => late.future);
    final reading = group.refresh();
    await settle();
    server.api.setTokens({'accessToken': 'autre', 'refreshToken': 'autre'});
    late.complete(reply(groupJson()));
    await reading;
    expect([group.group, group.error], [null, null]);
  });

  test(
    'accès perdu : le contenu disparaît ; panne : le dernier état reste',
    () async {
      await group.refresh();
      server.next.add((_) => reply('Panne', 503));
      await group.refresh();
      expect(group.group, isNotNull);
      expect(group.error, isNotNull);
      await group.refresh();
      expect(group.error, isNull);
      server.next.add((_) => reply('Groupe introuvable.', 404, 'NOT_FOUND'));
      await group.refresh();
      expect([group.group, group.lost], [null, true]);
    },
  );

  test('envoi sans réponse : la même demande repart avec la même clé, la suivante en change', () async {
    server.next.add((_) => throw http.ClientException('coupé'));
    await expectLater(group.setDone(true), throwsA(isA<ApiException>()));
    await group.setDone(true);
    await group.setDone(true);
    final keys = [for (final r in server.writes) r.headers['idempotency-key']];
    expect(keys, hasLength(3));
    expect(keys[0], isNotNull);
    expect([keys[0] == keys[1], keys[1] == keys[2]], [true, false]);
  });

  test('un refus relit le groupe et rend la main', () async {
    await group.refresh();
    final read = server.reads.length;
    server.next.add(
      (_) => reply('Le groupe est verrouillé.', 409, 'GROUP_LOCKED'),
    );
    server.view = groupJson(status: 'LOCKED', version: 2);
    await expectLater(
      group.setDone(true),
      throwsA(
        isA<ApiException>().having((e) => e.code, 'code', 'GROUP_LOCKED'),
      ),
    );
    await settle();
    expect(server.reads.length, read + 1);
    expect([group.group!.status, group.busy], [GroupStatus.locked, false]);
  });

  test('deux appuis : une seule écriture à la fois', () async {
    final first = group.setDone(true);
    expect(group.busy, isTrue);
    await expectLater(group.setDone(true), throwsStateError);
    await first;
    expect(server.writes, hasLength(1));
  });

  test('chaque action parle à sa route', () async {
    server.view = groupJson(
      members: [
        groupMember(
          'm1',
          'Koffi',
          owner: true,
          me: true,
          lines: [groupLine('l1')],
        ),
      ],
    );
    await group.refresh();
    final line = group.group!.members.single.lines.single;
    await group.add(line.item!);
    await group.update(line, line.item!.copyWith(quantity: 2));
    await group.remove(line);
    await group.removeMember('m2');
    await group.lock(slot: const GroupSlot(null), couponCode: 'MIDI');
    await group.lock();
    await group.reopen(expiresInMinutes: 30);
    await group.cancel();
    expect(
      [
        for (final r in server.writes)
          '${r.method} ${r.url.path.replaceFirst('/api/v1/group-orders/g1', '')}${r.url.hasQuery ? '?${r.url.query}' : ''}',
      ],
      [
        'POST /lines',
        'PUT /lines/l1',
        'DELETE /lines/l1?version=1',
        'DELETE /members/m2',
        'POST /lock',
        'POST /lock',
        'POST /reopen',
        'POST /cancel',
      ],
    );
    Object? body(int i) => jsonDecode(server.writes[i].body);
    expect((body(0)! as Map)['line'], isNot(contains('id')));
    expect((body(1)! as Map)['version'], 1);
    expect(
      [body(4), body(5), body(6)],
      [
        {'requestedTime': null, 'couponCode': 'MIDI'},
        <String, dynamic>{},
        {'expiresInMinutes': 30},
      ],
    );
  });

  test('temps réel : prêt dès la connexion, un signal du groupe relit une fois, les autres non', () async {
    final socket = TestSocket();
    final live = GroupController(
      server.repository,
      'g1',
      realtime: (onChanged, onConnection) => OrderRealtime.group(
        server.api,
        'g1',
        onChanged: onChanged,
        onConnection: onConnection,
        socketFactory: (_, _) => socket,
      ),
    );
    addTearDown(live.dispose);
    live.setVisible(true);
    await settle();
    expect(socket.subscription, isNull);
    final read = server.reads.length;
    socket.handlers['state.changed']!({'groupId': 'autre'});
    socket.handlers['state.changed']!({'orderId': 'o1'});
    await settle();
    expect(server.reads.length, read);
    socket.handlers['state.changed']!({
      'groupId': 'g1',
      'type': 'group.updated',
    });
    await settle();
    expect(server.reads.length, read + 1);
    live.setVisible(false);
    expect(socket.closed, isTrue);
  });

  testWidgets(
    'sans temps réel : relecture toutes les 30 s, seulement à l’écran',
    (tester) async {
      final polled = GroupController(server.repository, 'g1')..setVisible(true);
      await tester.pump();
      expect(server.reads, hasLength(1));
      await tester.pump(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 30));
      expect(server.reads, hasLength(3));
      polled.setVisible(false);
      await tester.pump(const Duration(minutes: 5));
      expect(server.reads, hasLength(3));
      polled.setVisible(true);
      await tester.pump();
      polled.dispose();
      await tester.pump(const Duration(minutes: 5));
      expect(server.reads, hasLength(4));
    },
  );

  testWidgets(
    'en temps réel : l’heure limite passée relit quand même le groupe',
    (tester) async {
      final socket = TestSocket();
      server.view = groupJson(
        expiresAt: DateTime.now().subtract(const Duration(seconds: 1)),
      );
      final live = GroupController(
        server.repository,
        'g1',
        realtime: (onChanged, onConnection) => OrderRealtime.group(
          server.api,
          'g1',
          onChanged: onChanged,
          onConnection: onConnection,
          socketFactory: (_, _) => socket,
        ),
      )..setVisible(true);
      await tester.pump();
      await tester.pump();
      server.view = groupJson(status: 'ADDS_CLOSED');
      final read = server.reads.length;
      await tester.pump(const Duration(seconds: 30));
      await tester.pump();
      expect(server.reads.length, read + 1);
      await tester.pump(const Duration(seconds: 30));
      await tester.pump();
      expect(
        server.reads.length,
        read + 1,
        reason: 'la liaison est vivante et rien n’est échu',
      );
      live.dispose();
    },
  );
}
