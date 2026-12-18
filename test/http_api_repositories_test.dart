import 'fixtures/api_fixtures.dart';

import 'package:miadounou/core/repositories/repositories.dart';

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:miadounou/core/models/cart_models.dart';
import 'package:miadounou/core/models/order_models.dart';
import 'package:miadounou/core/repositories/http_api_client.dart';
import 'package:miadounou/core/repositories/http_repositories.dart';
import 'package:miadounou/core/repositories/reviews_repository.dart';
import 'package:miadounou/core/state/support_controller.dart';

import 'fixtures/mock_repositories.dart';

import 'package:miadounou/core/state/session_controller.dart';

Map<String, String> _headers() => const {'content-type': 'application/json'};

http.Response _ok(dynamic data) => http.Response(
  encodeApiFixture({
    'data': data,
    'meta': {'requestId': 'test'},
  }),
  200,
  headers: _headers(),
);

void main() {
  test('L09 campaign inbox uses the canonical action instead of defaulting to an order', () async {
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient(
        (r) async => _ok({
          'items': [
            {
              'id': 'campaign-notification',
              'type': 'PROMOTION_AVAILABLE',
              'title': 'Offre synthétique',
              'body': 'Test',
              'createdAt': '2026-10-31T10:00:00Z',
              'action': 'OPEN_PROMOTION',
              'entityType': 'campaign',
              'entityId': 'campaign-id',
              'data': {'action': 'OPEN_ORDER'},
            },
          ],
        }),
      ),
    )..accessToken = 'synthetic';
    final notification = (await HttpEngagementRepository(
      api,
    ).fetchNotifications()).single;
    expect(notification.data['action'], 'OPEN_PROMOTION');
    expect(notification.data['entityType'], 'campaign');
  });

  test('L09 only an explicit offers choice carries consent policy', () async {
    final bodies = <Map<String, dynamic>>[];
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((r) async {
        if (r.method == 'GET') {
          return _ok({
            'notificationPreferences': {'promotions': false},
          });
        }
        final body = jsonDecode(r.body) as Map<String, dynamic>;
        bodies.add(body);
        return _ok({
          'notificationPreferences': body['notificationPreferences'],
        });
      }),
    )..accessToken = 'synthetic';
    final auth = HttpAuthRepository(api);
    await auth.saveNotificationPreferences({
      'promotions': false,
      'loyalty': true,
    });
    expect(bodies.single.containsKey('marketingConsentPolicy'), isFalse);
    await auth.saveNotificationPreferences({
      'promotions': true,
    }, confirmMarketingConsent: true);
    expect(bodies.last['marketingConsentPolicy'], 'offers-v1');
    await auth.saveNotificationPreferences({
      'promotions': false,
    }, confirmMarketingConsent: true);
    expect(bodies.last['notificationPreferences'], {'promotions': false});
  });

  test('preferences preserve unrelated server keys and failed save preserves selection', () async {
    var fail = true;
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        expect(request.headers['Authorization'], 'Bearer token');
        if (request.method == 'GET') {
          return _ok({
            'notificationPreferences': {'promotions': true, 'support': false},
          });
        }
        expect(jsonDecode(request.body), {
          'marketingConsentPolicy': 'offers-v1',
          'notificationPreferences': {'promotions': false, 'support': false},
        });
        if (fail) return http.Response('{}', 503, headers: _headers());
        return _ok({
          'notificationPreferences': {'promotions': false, 'support': false},
        });
      }),
    );
    api.accessToken = 'token';
    final session = SessionController(
      auth: HttpAuthRepository(api),
      delivery: MockDeliveryRepository(),
    );
    session.isAuthenticated = true;
    await session.loadNotificationPreferences();
    expect(session.preferencesReady, isTrue);
    await session.saveNotificationPreference('promotions', false);
    expect(session.notificationPreferences['promotions'], isTrue);
    expect(session.preferencesError, isNotNull);
    expect(session.preferencesLoading, isFalse);
    fail = false;
    await session.saveNotificationPreference('promotions', false);
    expect(session.notificationPreferences, {
      'promotions': false,
      'support': false,
    });
    expect(session.preferencesError, isNull);
    session.dispose();
  });
  test(
    'resume payment authenticates and rejects mock or unsafe provider URLs',
    () async {
      dynamic response = {
        'checkoutUrl': 'https://checkout.example.test/pay',
        'provider': 'saspay',
        'mock': false,
      };
      final keys = <String?>[];
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          expect(request.url.path, '/api/v1/payment-intents');
          expect(request.headers['Authorization'], 'Bearer token');
          expect(jsonDecode(request.body), {'orderId': 'order-1'});
          keys.add(request.headers['Idempotency-Key']);
          return _ok(response);
        }),
      );
      api.accessToken = 'token';
      final repository = HttpOrderRepository(api);
      expect(
        (await repository.resumePayment(
          'order-1',
        ) as RedirectPayment).url.scheme,
        'https',
      );
      for (final value in [
        {
          'provider': 'saspay',
          'checkoutUrl': 'http://checkout.example.test/pay',
        },
        {'provider': 'saspay', 'checkoutUrl': 'javascript:alert(1)'},
        {
          'provider': 'saspay',
          'checkoutUrl': 'https://user:password@checkout.example.test/pay',
        },
        {
          'provider': 'unknown',
          'checkoutUrl': 'https://checkout.example.test/pay',
        },
        {'checkoutUrl': 'https://checkout.example.test/pay', 'mock': true},
        {
          'checkoutUrl': 'https://checkout.example.test/pay',
          'mock': false,
          'provider': 'mock',
        },
        <String, dynamic>{},
      ]) {
        response = value;
        await expectLater(
          repository.resumePayment('order-1'),
          throwsA(isA<ApiException>()),
        );
      }
      expect(keys.first, isNotEmpty);
      expect(keys.toSet(), hasLength(1));
    },
  );

  test(
    'cancellation uses adopted reason contract and retries with the same key',
    () async {
      final keys = <String?>[];
      var calls = 0;
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          calls++;
          expect(request.url.path, '/api/v1/orders/order-1/cancel');
          expect(jsonDecode(request.body), {
            'reason': 'Changement de programme',
          });
          keys.add(request.headers['Idempotency-Key']);
          if (calls == 1) return http.Response('{}', 503, headers: _headers());
          return _ok({
            'id': 'order-1',
            'status': 'CANCELED',
            'paymentStatus': 'PROCESSING',
            'deliveryStatus': 'OFFERED',
          });
        }),
      );
      api.accessToken = 'token';
      final repository = HttpOrderRepository(api);
      await expectLater(
        repository.cancelOrder('order-1', ' '),
        throwsA(isA<ApiException>()),
      );
      expect(calls, 0);
      await expectLater(
        repository.cancelOrder('order-1', ' Changement de programme '),
        throwsA(isA<ApiException>()),
      );
      final cancelled = await repository.cancelOrder(
        'order-1',
        'Changement de programme',
      );
      expect(cancelled.isTerminated, isTrue);
      expect(cancelled.paymentStatus, PaymentStatus.processing);
      expect(keys.first, isNotEmpty);
      expect(keys.toSet(), hasLength(1));
    },
  );
  test(
    'payment retries use the same intent key without recreating the order',
    () async {
      final orderKeys = <String?>[];
      final paymentKeys = <String?>[];
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          if (request.url.path.endsWith('/checkout/payment-options')) {
            return _ok({'provider': 'saspay', 'mode': 'redirect'});
          }
          if (request.method == 'GET') {
            return _ok({'id': 'draft', 'status': 'CREATED', 'items': []});
          }
          if (request.url.path.endsWith('/orders')) {
            expect(jsonDecode(request.body)['instructions'], 'Portail bleu');
            orderKeys.add(request.headers['Idempotency-Key']);
            return _ok({'id': 'order-1', 'paymentStatus': 'PENDING'});
          }
          paymentKeys.add(request.headers['Idempotency-Key']);
          if (paymentKeys.length == 1) {
            return http.Response('{}', 503, headers: _headers());
          }
          return _ok({
            'provider': 'saspay',
            'checkoutUrl': 'https://checkout.example.test/pay',
          });
        }),
      );
      api.accessToken = 'test-token';
      final repository = HttpOrderRepository(api);
      final draft = (await repository.fetchOrder('draft'))!;
      orderKeys.clear();
      paymentKeys.clear();
      final created = await repository.createOrder(
        draft,
        quoteId: 'quote-1',
        instructions: 'Portail bleu',
      );
      expect(paymentKeys, isEmpty);
      await expectLater(
        repository.resumePayment(created.id),
        throwsA(isA<ApiException>()),
      );
      final payment = await repository.resumePayment(created.id);
      expect(orderKeys.length, 1);
      expect(orderKeys.first, isNotEmpty);
      expect(orderKeys.toSet().length, 1);
      expect(paymentKeys.length, 2);
      expect(paymentKeys.first, isNotEmpty);
      expect(paymentKeys.toSet().length, 1);
      expect(
        (payment as RedirectPayment).url.toString(),
        'https://checkout.example.test/pay',
      );
    },
  );
  test('real authentication never presents a development OTP as an actual delivery', () async {
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient(
        (_) async => _ok({'challengeId': 'dev', 'devOtp': '123456'}),
      ),
    );
    final auth = HttpAuthRepository(api);
    await expectLater(
      auth.requestOtp('alice@example.com', channel: 'email'),
      throwsA(isA<ApiException>()),
    );
    expect(api.accessToken, isNull);
  });

  test('email OTP normalizes address, binds challenge and preserves phone-less profile', () async {
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/otp/request')) {
          expect(jsonDecode(request.body), {
            'channel': 'email',
            'email': 'alice@example.com',
          });
          return _ok({'challengeId': 'email-challenge', 'expiresIn': 300});
        }
        if (request.url.path.endsWith('/auth/otp/verify')) {
          expect(jsonDecode(request.body), {
            'challengeId': 'email-challenge',
            'code': '123456',
          });
          return _ok({'accessToken': 'access', 'refreshToken': 'refresh'});
        }
        return _ok({
          'id': 'customer',
          'phone': null,
          'email': 'alice@example.com',
          'displayName': null,
        });
      }),
    );
    final auth = HttpAuthRepository(api);
    await auth.requestOtp(' Alice@Example.com ', channel: 'email');
    await expectLater(
      auth.verifyOtp('other@example.com', '123456'),
      throwsA(isA<ApiException>()),
    );
    expect(await auth.verifyOtp(' Alice@Example.com ', '123456'), isTrue);
    final user = await auth.fetchCurrentUser();
    expect(user!.email, 'alice@example.com');
    expect(user.phone, isEmpty);
    expect(user.fullName, isEmpty);
  });

  test('SMS input formatting is removed before calling Core API', () async {
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        expect(jsonDecode(request.body), {'phone': '+2250700000000'});
        return _ok({'challengeId': 'sms'});
      }),
    );
    await HttpAuthRepository(api).requestOtp('+225 07 00 00 00 00');
  });

  test('OTP repository stores the challenge and bearer tokens', () async {
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/otp/request')) {
          expect(request.method, 'POST');
          expect(jsonDecode(request.body), {'phone': '+2250700000000'});
          return _ok({'challengeId': 'challenge-1', 'expiresIn': 300});
        }
        expect(request.url.path, endsWith('/auth/otp/verify'));
        expect(jsonDecode(request.body), {
          'challengeId': 'challenge-1',
          'code': '123456',
        });
        return _ok({
          'accessToken': 'access-1',
          'refreshToken': 'refresh-1',
          'tokenType': 'Bearer',
          'expiresIn': 900,
        });
      }),
    );
    final auth = HttpAuthRepository(api);

    await auth.requestOtp('+2250700000000');
    expect(await auth.verifyOtp('+2250700000000', '123456'), isTrue);
    expect(api.accessToken, 'access-1');
    expect(api.refreshToken, 'refresh-1');
  });

  test('authenticated requests refresh once after a 401 and retry with the new token', () async {
    var protectedCalls = 0;
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/auth/refresh')) {
          expect(jsonDecode(request.body), {'refreshToken': 'refresh-1'});
          return _ok({'accessToken': 'access-2', 'refreshToken': 'refresh-2'});
        }
        protectedCalls++;
        if (protectedCalls == 1) {
          expect(request.headers['authorization'], 'Bearer access-1');
          return http.Response(
            encodeApiFixture({
              'error': {'code': 'UNAUTHORIZED', 'message': 'Session expirée'},
            }),
            401,
            headers: _headers(),
          );
        }
        expect(request.headers['authorization'], 'Bearer access-2');
        return _ok([
          {
            'id': 'zone-1',
            'name': 'Cocody',
            'city': 'Abidjan',
            'served': true,
            'deliveryFee': 1000,
            'etaMinutes': 35,
          },
        ]);
      }),
    )..accessToken = 'access-1';
    api.refreshToken = 'refresh-1';

    final payload = await api.get('/me/addresses', authenticated: true);

    expect(payload, isList);
    expect(protectedCalls, 2);
    expect(api.accessToken, 'access-2');
  });

  test(
    'delivery repository maps zones and sends idempotent address creation',
    () async {
      String? idempotencyKey;
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          if (request.url.path.endsWith('/delivery/zones')) {
            return _ok([
              {
                'id': 'zone-1',
                'name': 'Cocody',
                'city': 'Abidjan',
                'served': true,
                'deliveryFee': 1000,
                'etaMinutes': 35,
              },
            ]);
          }
          expect(request.url.path, endsWith('/me/addresses'));
          idempotencyKey = request.headers['idempotency-key'];
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['zoneId'], 'zone-1');
          expect(body['isDefault'], isTrue);
          return _ok({
            'id': '7f2c3a1c-7285-4ed4-89d1-8f04246b4b00',
            'userId': 'user-1',
            'label': body['label'],
            'line1': body['line1'],
            'district': body['district'],
            'city': body['city'],
            'zoneId': body['zoneId'],
            'isDefault': true,
            'createdAt': '2026-10-11T10:00:00.000Z',
            'updatedAt': '2026-10-11T10:00:00.000Z',
          });
        }),
      )..accessToken = 'access-1';
      final repository = HttpDeliveryRepository(api);

      final zones = await repository.fetchZones();
      final address = await repository.upsertAddress(
        Address(
          id: 'local-address',
          userId: 'user-1',
          label: 'Maison',
          line1: 'Rue des Jardins',
          district: 'Cocody',
          city: 'Abidjan',
          zoneId: 'zone-1',
          isDefault: true,
          createdAt: DateTime.utc(2026, 10, 11),
          updatedAt: DateTime.utc(2026, 10, 11),
        ),
      );

      expect(zones.single.deliveryFee, 1000);
      expect(address.id, '7f2c3a1c-7285-4ed4-89d1-8f04246b4b00');
      expect(idempotencyKey, matches(RegExp(r'^[0-9a-f-]{36}$')));
    },
  );

  test(
    'delivery repository preserves address coordinates and tracking maps GPS',
    () async {
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          if (request.url.path.endsWith('/me/addresses')) {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['lat'], 5.3599517);
            expect(body['lng'], -4.0082563);
            return _ok({
              'id': '7f2c3a1c-7285-4ed4-89d1-8f04246b4b00',
              'userId': 'user-1',
              'label': 'Maison',
              'line1': 'Rue des Jardins',
              'district': 'Cocody',
              'city': 'Abidjan',
              'zoneId': 'zone-1',
              'lat': 5.3599517,
              'lng': -4.0082563,
              'createdAt': '2026-10-11T10:00:00.000Z',
              'updatedAt': '2026-10-11T10:00:00.000Z',
            });
          }
          expect(request.url.path, endsWith('/orders/order-1/tracking'));
          return _ok({
            'id': 'order-1',
            'deliveryStatus': 'TO_DROPOFF',
            'courierPosition': {
              'latitude': 5.3501,
              'longitude': -4.0122,
              'recordedAt': '2026-10-12T10:05:00.000Z',
            },
          });
        }),
      )..accessToken = 'access-1';
      final delivery = HttpDeliveryRepository(api);
      final saved = await delivery.upsertAddress(
        Address(
          id: 'local-address',
          userId: 'user-1',
          label: 'Maison',
          line1: 'Rue des Jardins',
          district: 'Cocody',
          city: 'Abidjan',
          zoneId: 'zone-1',
          latitude: 5.3599517,
          longitude: -4.0082563,
          createdAt: DateTime.utc(2026, 10, 11),
          updatedAt: DateTime.utc(2026, 10, 11),
        ),
      );
      final tracking = await HttpOrderRepository(api).fetchTracking('order-1');

      expect(saved.latitude, 5.3599517);
      expect(saved.longitude, -4.0082563);
      expect(tracking.hasCourierPosition, isTrue);
      expect(tracking.courierLatitude, 5.3501);
      expect(tracking.courierLongitude, -4.0122);
      expect(tracking.deliveryStatus, 'TO_DROPOFF');
    },
  );

  test(
    'pricing repository sends cart lines to the server quote endpoint',
    () async {
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          expect(request.url.path, endsWith('/checkout/quotes'));
          expect(request.headers['authorization'], 'Bearer access-1');
          expect(
            request.headers['idempotency-key'],
            matches(RegExp(r'^[0-9a-f-]{36}$')),
          );
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['addressId'], 'address-1');
          expect(body['requestedTime'], '2026-11-02T12:30:00.000Z');
          expect((body['items'] as List).single['productId'], 'product-1');
          return _ok({
            'id': 'quote-1',
            'expiresAt': '2026-11-02T12:00:00.000Z',
            'subtotal': 4500,
            'deliveryFee': 1000,
            'serviceFee': 0,
            'discount': 0,
            'total': 5500,
          });
        }),
      )..accessToken = 'access-1';
      final repository = HttpPricingRepository(api);
      final now = DateTime.utc(2026, 10, 11);

      final quote = await repository.quote(
        requestedTime: DateTime.utc(2026, 11, 2, 12, 30),
        addressId: 'address-1',
        zone: null,
        items: [
          CartItem(
            id: 'line-1',
            productId: 'product-1',
            productName: 'Bol',
            imageAsset: '',
            unitBasePrice: 4500,
            quantity: 1,
            createdAt: now,
            updatedAt: now,
          ),
        ],
      );

      expect(quote.quoteId, 'quote-1');
      expect(quote.total, 5500);
      expect(quote.expiresAt, DateTime.utc(2026, 11, 2, 12));
    },
  );

  test(
    'engagement repository reads owned data and redeems idempotently',
    () async {
      final paths = <String>[];
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          paths.add(request.url.path);
          if (request.url.path.endsWith('/me/favorites')) {
            return _ok([
              {
                'productId': 'product-1',
                'product': {'id': 'product-1'},
              },
            ]);
          }
          if (request.url.path.endsWith('/me/notifications')) {
            return _ok([
              {
                'id': 'notification-1',
                'type': 'SUPPORT_REPLY',
                'title': 'Réponse support',
                'body': 'Votre ticket a été mis à jour.',
                'createdAt': '2026-10-11T10:00:00.000Z',
                'readAt': null,
                'data': {'ticketId': 'ticket-1'},
              },
            ]);
          }
          if (request.url.path.endsWith('/loyalty/account')) {
            return _ok({
              'points': 500,
              'rewards': [
                {
                  'code': 'FREE_DELIVERY',
                  'label': 'Livraison offerte',
                  'points': 500,
                  'available': true,
                  'checkoutRedemptionAvailable': true,
                },
              ],
            });
          }
          if (request.url.path.endsWith('/loyalty/entries')) return _ok([]);
          if (request.url.path.endsWith('/me/coupons')) return _ok([]);
          expect(request.url.path, endsWith('/loyalty/redeem'));
          expect(
            request.headers['idempotency-key'],
            matches(RegExp(r'^[0-9a-f-]{36}$')),
          );
          // Forme réelle de customers.service.ts : le coupon est imbriqué.
          return _ok({
            'points': 0,
            'reward': {'id': 'entry-1', 'code': 'FREE_DELIVERY'},
            'coupon': {
              'id': 'coupon-1',
              'code': 'LOYALTY-ABC',
              'label': 'Livraison offerte',
              'freeDelivery': true,
              'expiresAt': '2026-12-31T10:00:00.000Z',
            },
            'checkoutRedemptionAvailable': true,
          });
        }),
      )..accessToken = 'access-1';
      final repository = HttpEngagementRepository(api);

      expect(await repository.fetchFavoriteProductIds(), ['product-1']);
      expect((await repository.fetchNotifications()).single.isRead, isFalse);
      expect((await repository.fetchLoyaltyAccount()).points, 500);
      expect(
        (await repository.redeemReward('FREE_DELIVERY')).code,
        'LOYALTY-ABC',
      );
      expect(paths, contains('/api/v1/me/favorites'));
      expect(paths, contains('/api/v1/loyalty/redeem'));
    },
  );

  test('guest favorite refresh does not call the protected endpoint', () async {
    var calls = 0;
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        calls++;
        return _ok(const []);
      }),
    );
    final repository = HttpEngagementRepository(api);

    expect(await repository.fetchFavoriteProductIds(), isEmpty);
    expect(calls, 0);
  });

  test('engagement repository maps P2/P3 Core API contracts', () async {
    final api = HttpApiClient(
      baseUrl: 'https://api.example.test/api/v1',
      client: MockClient((request) async {
        if (request.url.path.endsWith('/schedules')) {
          return _ok({
            'items': [
              {
                'id': 'schedule-1',
                'name': 'Déjeuner',
                'dayOfWeek': 1,
                'time': '12:30',
                'timezone': 'Africa/Abidjan',
                'enabled': true,
                'items': [],
                'automaticOrderingAvailable': false,
              },
            ],
          });
        }
        if (request.url.path.endsWith('/subscriptions/plans')) {
          return _ok([
            {
              'code': 'ESSENTIAL',
              'name': 'Essentiel',
              'price': 8500,
              'mealsPerWeek': 2,
              'currency': 'XOF',
              'billingPeriod': 'WEEK',
              'paymentIntegrationAvailable': false,
            },
          ]);
        }
        if (request.url.path.endsWith('/assistant/recommendations')) {
          return _ok({
            'items': [
              {
                'id': 'product-1',
                'name': 'Jollof Rice',
                'basePriceMinor': 4500,
                'configurable': true,
                'tags': ['réconfortant'],
              },
            ],
          });
        }
        fail('Appel inattendu : ${request.url.path}');
      }),
    )..accessToken = 'access-1';
    final repository = HttpEngagementRepository(api);

    final schedules = await repository.fetchSchedules();
    final plans = await repository.fetchSubscriptionPlans();
    final recommendations = await repository.fetchRecommendations(
      budget: 5000,
      tag: 'réconfortant',
    );

    expect(schedules.single.automaticOrderingAvailable, isFalse);
    expect(plans.single.paymentIntegrationAvailable, isFalse);
    expect(recommendations.single.id, 'product-1');
  });

  test(
    'support : la réponse de l\'équipe apparaît après rechargement du ticket',
    () async {
      final paths = <String>[];
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          paths.add('${request.method} ${request.url.path}');
          final path = request.url.path;
          if (request.method == 'POST') return _ok({'id': 'm3'});
          if (path.endsWith('/messages')) {
            // Du plus récent au plus ancien, comme customers.service.ts.
            return _ok({
              'items': [
                {
                  'id': 'm2',
                  'ticketId': 't1',
                  'authorId': 'staff',
                  'body': 'Nous vérifions.',
                  'fromUser': false,
                  'createdAt': '2026-12-01T10:05:00.000Z',
                },
                {
                  'id': 'm1',
                  'ticketId': 't1',
                  'authorId': 'me',
                  'body': 'Il manque une frite.',
                  'fromUser': true,
                  'createdAt': '2026-12-01T10:00:00.000Z',
                },
              ],
              'nextCursor': null,
            });
          }
          final ticket = {
            'id': 't1',
            'userId': 'me',
            'orderId': null,
            'subject': 'Commande',
            'status': 'IN_PROGRESS',
            'createdAt': '2026-12-01T10:00:00.000Z',
            'updatedAt': '2026-12-01T10:05:00.000Z',
          };
          if (path.endsWith('/tickets/t1')) return _ok(ticket);
          return _ok({
            'items': [ticket],
            'nextCursor': null,
          });
        }),
      )..accessToken = 'access-1';
      final controller = SupportController(HttpSupportRepository(api));

      await controller.load();
      expect(controller.byId('t1')!.messages, isEmpty);
      await controller.loadTicket('t1');

      final messages = controller.byId('t1')!.messages;
      expect(messages.map((m) => m.body), [
        'Il manque une frite.',
        'Nous vérifions.',
      ]);
      expect(messages.map((m) => m.fromUser), [true, false]);

      await controller.sendMessage('t1', 'Merci');
      expect(paths, contains('POST /api/v1/support/tickets/t1/messages'));
      expect(controller.byId('t1')!.messages, hasLength(2));
      // Un rechargement de la liste ne vide pas la conversation déjà chargée.
      await controller.load();
      expect(controller.byId('t1')!.messages, hasLength(2));
    },
  );

  test(
    'support : création de ticket avec les messages de la réponse',
    () async {
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          expect(request.url.path, endsWith('/support/tickets'));
          return _ok({
            'id': 't2',
            'userId': 'me',
            'orderId': 'o1',
            'subject': 'Retard',
            'status': 'OPEN',
            'createdAt': '2026-12-01T10:00:00.000Z',
            'updatedAt': '2026-12-01T10:00:00.000Z',
            'messages': [
              {
                'id': 'm1',
                'body': 'Ma commande est en retard.',
                'fromUser': true,
                'createdAt': '2026-12-01T10:00:00.000Z',
              },
            ],
          });
        }),
      )..accessToken = 'access-1';
      final ticket = await HttpSupportRepository(api)
          .createTicket('Retard', 'Ma commande est en retard.', orderId: 'o1');
      expect(ticket.orderId, 'o1');
      expect(ticket.messages.single.fromUser, isTrue);
    },
  );

  test(
    'fidélité : l\'historique affiche le motif calculé par le serveur',
    () async {
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          expect(request.url.path, endsWith('/loyalty/entries'));
          return _ok({
            'items': [
              {
                'id': 'e2',
                'userId': 'me',
                'points': -500,
                'reference': 'reward:FREE_DELIVERY:c1',
                'reason': 'Livraison offerte',
                'createdAt': '2026-12-02T10:00:00.000Z',
              },
              {
                'id': 'e1',
                'userId': 'me',
                'points': 40,
                'reference': 'delivery-loyalty:o1',
                'reason': 'Points gagnés sur une commande',
                'createdAt': '2026-12-01T10:00:00.000Z',
              },
            ],
            'nextCursor': null,
          });
        }),
      )..accessToken = 'access-1';
      final entries = await HttpEngagementRepository(api).fetchLoyaltyEntries();
      expect(entries.map((e) => e.reason), [
        'Livraison offerte',
        'Points gagnés sur une commande',
      ]);
    },
  );

  test(
    'avis : liste publique, liste personnelle et envoi (formes réelles)',
    () async {
      final paths = <String>[];
      final api = HttpApiClient(
        baseUrl: 'https://api.example.test/api/v1',
        client: MockClient((request) async {
          paths.add('${request.method} ${request.url.path}');
          if (request.method == 'POST') {
            expect(jsonDecode(request.body), {
              'rating': 5,
              'comment': 'Délicieux',
            });
            return _ok({
              'id': 'r1',
              'rating': 5,
              'comment': 'Délicieux',
              'createdAt': '2026-12-01T10:00:00.000Z',
              'orderId': 'o1',
              'status': 'PENDING',
              'version': 1,
              'updatedAt': '2026-12-01T10:00:00.000Z',
              'author': 'Client vérifié',
            });
          }
          if (request.url.path.endsWith('/me/reviews')) {
            return _ok({
              'items': [
                {
                  'id': 'r1',
                  'rating': 5,
                  'comment': 'Délicieux',
                  'createdAt': '2026-12-01T10:00:00.000Z',
                  'orderId': 'o1',
                  'status': 'PUBLISHED',
                  'version': 2,
                  'updatedAt': '2026-12-01T11:00:00.000Z',
                  'author': 'Client vérifié',
                },
              ],
              'nextCursor': 'r1',
            });
          }
          return _ok({
            'items': [
              {
                'id': 'r9',
                'rating': 4,
                'comment': 'Très bon',
                'createdAt': '2026-11-30T10:00:00.000Z',
                'author': 'Client vérifié',
              },
            ],
            'nextCursor': null,
          });
        }),
      )..accessToken = 'access-1';
      final repository = ReviewsRepository(api);

      final publicPage = await repository.page();
      expect(publicPage.items.single.comment, 'Très bon');
      expect(publicPage.items.single.orderId, isNull);
      final mine = await repository.page(mine: true);
      expect(mine.items.single.statusLabel, 'Publié');
      expect(mine.nextCursor, 'r1');
      final sent = await repository.submit('o1', 5, 'Délicieux', 'key-1');
      expect(sent.statusLabel, 'En attente de modération');
      expect(paths, contains('POST /api/v1/orders/o1/review'));
    },
  );
}
