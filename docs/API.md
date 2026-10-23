# Miadounou REST contract

Checkout recovery by owned quote is documented in
[CHECKOUT_RECOVERY.md](api/CHECKOUT_RECOVERY.md): the additive read-only
`GET /orders/by-quote/:quoteId` resolves an uncertain creation without a second order.
Persistent Express recovery also uses `POST /checkout/quotes/:quoteId/resolve`
with an idempotency key: return an existing order, or atomically expire the unused quote.

Admin kitchen selection and the additive dispatch filter are documented in
[ADMIN_KITCHEN_SCOPE.md](api/ADMIN_KITCHEN_SCOPE.md): `GET /admin/kitchens`
returns paginated active authorized kitchens; `GET /admin/dispatch/jobs`
accepts an optional authorized `kitchenId` for ADMIN/STAFF.

Admin bounded list pagination, server search fields and additive order/category
filters are documented in [ADMIN_PAGINATION_SEARCH.md](api/ADMIN_PAGINATION_SEARCH.md).

Business timezone, report presets, timestamp metadata and the corrected ledger
date basis for financial metrics are documented in
[ADMIN_REPORTING_METRICS.md](api/ADMIN_REPORTING_METRICS.md). Dashboard order
value is distinct from confirmed collections and refunds.

This document describes the implemented Nest controllers and their service validation. It supplies request examples for routes whose Swagger body type is `unknown`. Express, Dely and the official Flutter Web Admin use the shared Core API; endpoint presence does not imply every screen is wired or production-validated. Current coverage and remaining gaps are recorded in `docs/testing/FUNCTIONAL_AUDIT_2026-10-17.md` and `docs/PROJECT_STATE.md`.

**Payment provider mode is environment-dependent.** `PAYMENT_PROVIDER=mock` is restricted to development/test. Staging/production require a configured real provider, authenticated server verification and provider-backed refunds. A mock payment/refund remains a local simulation, not a real funds transfer. Subscription records and payout requests do not establish a production billing or transfer integration.

## Common conventions

- Base path: `/api/v1`; local API port defaults to `3000`. Swagger UI: `/api/v1/docs`.
- Send JSON with `Content-Type: application/json`. Protected routes require `Authorization: Bearer <accessToken>`.
- Roles: `CUSTOMER`, `DRIVER`, `STAFF`, `ADMIN`. `AUTH` below means any authenticated role; `PUBLIC` means no bearer required. Webhooks instead require their specified signature.
- STAFF permissions are limited to their persisted `kitchenId`. An unassigned STAFF account fails closed. Customer/driver resources are restricted to their owner. ADMIN-only global resources cannot be exposed to STAFF by supplying a kitchen query.
- Money is integer XOF minor units, never floating point. Server pricing, snapshots, reservations and ledgers are authoritative. Product/variant/database IDs are UUIDs. Modifier group/option IDs are catalog strings.
- A route marked **K** requires a UUID `Idempotency-Key` header. Use a fresh key for a new action; retry the exact same action/body with the original key. Reusing a key for another payload returns 409. Financial/stock effects and stored replies commit together in serializable transactions. A rejected transaction does not partially apply its effects.
- DTO routes reject unknown properties; optional fields generally mean omitted, not `null`. Manual commerce validators validate the documented fields and do not accept client totals as authoritative.
- Ordinary POST routes use Nest's default 201 unless marked otherwise in the controller. GET/PUT/PATCH/DELETE generally return 200. Do not infer state changes from a particular 2xx code; inspect the returned resource.

Successful responses wrap the service value:

```json
{"data":{"id":"<resource UUID>"},"meta":{"requestId":"<request UUID>"}}
```

Errors use a different envelope:

```json
{"error":{"code":"CONFLICT","message":"Business rule explanation","requestId":"<request UUID>"}}
```

Validation may include `error.details`. Expected codes include 400 `VALIDATION_ERROR`, 401 `UNAUTHENTICATED`, 403 `FORBIDDEN`, 404 `NOT_FOUND`, 409 `CONFLICT`, 410 `OFFER_EXPIRED`, 429 `RATE_LIMITED`, and 503 `PROVIDER_UNAVAILABLE`. Internal failures do not return stack traces.

Pagination is module-specific:

| Lists | Query | Service value |
| --- | --- | --- |
| Public catalog products | `limit` default 20, max 100; optional UUID `cursor` | Array; use the last product ID as the next cursor, stop when fewer than limit |
| Customer/engagement lists | `limit` default 20, max 100; optional UUID `cursor` | Cursor page; follow returned `nextCursor` |
| Customer orders | `limit` default 20, max 100; optional order UUID `before` | `{items,nextCursor}` |
| Admin module | `page` default 1, max 10000; `limit` default 25, max 100 | `{items,total,page,limit,hasMore}` |
| Driver/dispatch lists | `limit` default 50, max 100; `offset` default 0, max 100000 | List or resource-specific response |

Admin date queries accept ISO `from`/`to`, default to the preceding 30 days and allow at most 366 days. Dashboard defaults to the current UTC day. Finance periods use record creation times; there is no dedicated capture timestamp in the current schema.

## Authentication and account

Customer privacy routes are documented in [PRIVACY.md](api/PRIVACY.md):
`GET /me/data-export/:section` exports owner-scoped pages with explicit field
projections; `POST /me/deletion-requests` records an audited support request with
an idempotency key and `{confirm:true}`. It does not delete or deactivate the account.

| Method/path | Role | Request / behavior |
| --- | --- | --- |
| POST `/auth/otp/request` | PUBLIC | `{phone,role?}`; E.164 phone, role CUSTOMER (default) or DRIVER; 200 |
| POST `/auth/otp/verify` | PUBLIC | `{challengeId,code}`; UUID and six-digit string; 200 |
| POST `/auth/login`, `/admin/auth/login` | PUBLIC | `{email,password,totp}`; STAFF/ADMIN password plus six-digit TOTP; 200 |
| POST `/auth/refresh` | PUBLIC | `{refreshToken}`; rotates refresh token; 200 |
| POST `/auth/logout` | AUTH | No body; revokes current session; 200 |
| GET `/me` | AUTH | Safe current profile |
| PATCH `/me` | AUTH | Optional `displayName`, `language:"fr"\|"en"`, `notificationPreferences` boolean map (max 20 keys) |
| GET `/sessions`, `/me/sessions`, `/auth/sessions` | AUTH | Own sessions; aliases |
| DELETE `/sessions/:id`, `/me/sessions/:id`, `/auth/sessions/:id` | AUTH | Revoke an owned session; aliases |

```json
{"phone":"+22890000000","role":"CUSTOMER"}
```

OTP request returns `{challengeId,expiresIn}`; `AUTH_DEV_OTP=true` in a non-production environment may also return `devOtp` (the flag is forbidden in production). Normal OTP delivery requires a configured delivery adapter/webhook. Verification is single-use, expiry checked and attempt limited; OTP cannot grant STAFF/ADMIN. Login requires an already provisioned MFA secret, and consumed TOTP steps cannot be replayed. Creating a staff password alone does not provision MFA; there is currently no public MFA enrollment endpoint.

OTP verification, password login and refresh return `{accessToken,tokenType:"Bearer",expiresIn,refreshToken,refreshExpiresAt}`. Save the newly rotated refresh token atomically; replaying an old token revokes its session family. Session revocation/deactivation is checked server-side, not only at JWT expiry. Rate limits can return 429.

## Public catalog and discovery

| Method/path | Role | Query/body |
| --- | --- | --- |
| GET `/catalog/categories` | PUBLIC | Categories |
| GET `/catalog/products` | PUBLIC | `search`, `categorySlug`, `kitchenId`, `cursor`, `limit` |
| GET `/catalog/products/:id` | PUBLIC | Active product and variants |
| GET `/delivery/zones` | PUBLIC | Served delivery zones |
| GET `/subscriptions/plans` | PUBLIC | Current plan definitions |
| GET `/assistant/recommendations` | PUBLIC | Optional `budget`, `tag`, `kitchenId`, `limit` (1–20, default 4) |
| POST `/assistant/interpret` | PUBLIC | `{text,kitchenId?}`; text 1–1000 characters |

Assistant endpoints provide the implemented local recommendation/interpretation behavior; they are not evidence of a connected external AI provider or completed order placement.

## Customer addresses, support, notifications and loyalty

| Method/path | Role | K | Body / behavior |
| --- | --- | --- | --- |
| GET `/me/addresses`, `/me/addresses/:id` | CUSTOMER | — | Owned addresses |
| POST `/me/addresses` | CUSTOMER | K | Address below |
| PATCH `/me/addresses/:id` | CUSTOMER | — | Partial address fields |
| DELETE `/me/addresses/:id` | CUSTOMER | — | Delete owned address |
| GET `/me/favorites` | CUSTOMER | — | Cursor page |
| POST `/me/favorites` | CUSTOMER | — | `{productId}` |
| PUT, DELETE `/me/favorites/:productId` | CUSTOMER | — | Add/remove favorite |
| GET `/support/tickets` | CUSTOMER, STAFF, ADMIN | — | Cursor page; optional OPEN/IN_PROGRESS/RESOLVED `status`; scoped visibility |
| POST `/support/tickets` | CUSTOMER | K | `{subject,body,orderId?}`; initial body 10–4000 characters |
| GET `/support/tickets/:id` | CUSTOMER, STAFF, ADMIN | — | Authorized ticket |
| GET `/support/tickets/:id/messages` | CUSTOMER, STAFF, ADMIN | — | Authorized cursor page |
| POST `/support/tickets/:id/messages` | CUSTOMER, STAFF, ADMIN | K | `{body}`; 1–4000 characters |
| PATCH `/support/tickets/:id/status` | CUSTOMER, STAFF, ADMIN | — | `{status:"OPEN"\|"IN_PROGRESS"\|"RESOLVED"}`; service enforces actor/transition rules |
| GET `/me/notifications` | CUSTOMER | — | Own cursor page |
| PATCH `/me/notifications/:id/read` | CUSTOMER | — | Mark owned notification read |
| GET `/loyalty/account`, `/loyalty/entries` | CUSTOMER | — | Balance/rewards and cursor-paged ledger |
| POST `/loyalty/redeem` | CUSTOMER | K | `{rewardCode:"FREE_DRINK"\|"FREE_DELIVERY"\|"SIGNATURE_BOWL"}` |

Address creation:

```json
{
  "zoneId":"11111111-1111-4111-8111-111111111111",
  "label":"Maison","line1":"12 rue du Marché","district":"Tokoin","city":"Lomé",
  "instructions":"Appeler à l’arrivée","isDefault":true,"lat":6.13,"lng":1.22
}
```

`instructions`, `isDefault`, `lat`, `lng` are optional. Zones must be valid/served according to the service. STAFF support access is tied to orders in its kitchen; global customer records are not thereby granted. Loyalty redemption debits the ledger and creates its reward representation transactionally; clients must not edit balances or send their own reward prices.

## Checkout, orders and test payments

| Method/path | Role | K | Body / result |
| --- | --- | --- | --- |
| POST `/customizations/validate` | CUSTOMER | — | One line object below; `{valid:true,item}`; 200 |
| GET `/cart` | CUSTOMER | — | Current persisted cart; empty if absent |
| PUT `/cart` | CUSTOMER | K | `{items:[line,...]}`; empty array clears cart |
| POST `/checkout/quotes` | CUSTOMER | K | `{addressId,items?,couponCode?,kitchenId?,requestedTime?}` |
| POST `/orders` | CUSTOMER | K | `{quoteId,paymentMethod:"mock",instructions?}` |
| GET `/orders` | CUSTOMER | — | Owned orders; `limit`, `before` |
| GET `/orders/:id` | CUSTOMER | — | Owned order and frozen snapshots |
| GET `/orders/:id/tracking` | CUSTOMER | — | Order status dimensions, safe delivery status and event summaries |
| POST `/orders/:id/cancel` | CUSTOMER | K | `{reason}`; 200; cancellation only before production/fulfillment starts |
| POST `/orders/:id/reorder` | CUSTOMER | K | No body; repriced cart and `requiresNewQuote:true`; 200 |
| POST `/payment-intents` | CUSTOMER | K | `{orderId}`; configured provider checkout intent |
| POST `/orders/:id/refunds` | ADMIN, STAFF | K | `{amount,reason}`; STAFF kitchen scope enforced by commerce; real provider refunds are asynchronous and initially `PENDING` |
| POST `/payments/webhooks/mock` | Signed mock provider | — | Signed callback below; 200 |

A line contains server-catalog identifiers, not trusted prices:

```json
{
  "id":"22222222-2222-4222-8222-222222222222",
  "productId":"33333333-3333-4333-8333-333333333333",
  "variantId":null,
  "quantity":2,
  "modifiers":[{"groupId":"sauce","optionId":"piment"}],
  "note":"Peu épicé"
}
```

Line `id` may be omitted for server generation; variant/note may be omitted. Quantities are 1–20 per line, at most 100 lines. Modifiers must belong to that product, satisfy min/max/single selection, availability and incompatibility rules. The option IDs in this example must be replaced with IDs actually returned by the catalog. Variant prices are absolute; modifier `priceDelta` is added to the selected base/variant price.

Minimal checkout sequence (new UUID idempotency key for each step):

```http
PUT /api/v1/cart
Authorization: Bearer <customer token>
Idempotency-Key: <UUID A>
Content-Type: application/json

{"items":[{"productId":"33333333-3333-4333-8333-333333333333","quantity":1,"modifiers":[]}]}
```

```http
POST /api/v1/checkout/quotes
Authorization: Bearer <customer token>
Idempotency-Key: <UUID B>
Content-Type: application/json

{"addressId":"44444444-4444-4444-8444-444444444444"}
```

Quote `data` contains its `id`, `expiresAt`, immutable `snapshot` and `totals`, plus top-level `subtotal`, `discount`, `deliveryFee`, `serviceFee`, `total`, `currency`. Omitting `items` uses the stored cart. The address determines the kitchen; all products must be served there. Quotes expire after 10 minutes. Optional scheduled `requestedTime` is a full ISO timestamp with explicit timezone, allowing preparation/delivery lead time and no more than 180 days ahead; omit it for immediate ordering. Kitchen capacity currently counts all active orders, including future orders; there is no separate slot-capacity calendar. Coupons are consumed at order creation and are not restored on cancellation.

```http
POST /api/v1/orders
Authorization: Bearer <customer token>
Idempotency-Key: <UUID C>
Content-Type: application/json

{"quoteId":"<quote UUID>","paymentMethod":"mock","instructions":"Sonner une fois"}
```

Order creation atomically claims the quote, rechecks availability/capacity/coupon/recipe requirements, and reserves finished-product and ingredient quantities. It preserves quoted prices and delivery/address/item snapshots. A changed recipe requires a new quote. Initial state is CREATED/PENDING/NOT_STARTED/UNASSIGNED; the payment window is 15 minutes. Unsupported payment methods are rejected; the frontend must not present its demo payment choices as integrated providers.

```http
POST /api/v1/payment-intents
Authorization: Bearer <customer token>
Idempotency-Key: <UUID D>
Content-Type: application/json

{"orderId":"<order UUID>"}
```

An intent alone does not mark the order paid. Only a valid signed mock callback can simulate payment success. Success consumes reserved stocks, writes paired ledger entries and creates the production ticket/delivery. Failure or expiry cancels eligible unpaid orders and releases reservations. Reorder recomputes current prices and never copies a previous payment.

### Mock callback HMAC

Set `PAYMENT_WEBHOOK_SECRET` to a server-side secret of at least 32 characters. Do not embed it in a Flutter client. The API must retain the exact raw request body (`rawBody:true`, already configured in bootstrap).

Headers:

```text
x-payment-timestamp: <10-digit Unix epoch seconds>
x-payment-signature: v1=<lowercase HMAC-SHA256 hex>
Content-Type: application/json
```

The signature input is the UTF-8 timestamp, a literal `.`, then the **exact raw body bytes**. Timestamp tolerance is ±300 seconds; maximum body size is 64 KiB. Supported callback statuses are SUCCEEDED and FAILED. Amount and currency must match the stored intent/order. Callback event IDs are deduplicated per provider; reusing an event ID with different content is a conflict.

Node ES-module example for a local integration test (save as `.mjs`; use the returned intent ID and amount):

```js
import { createHmac } from 'node:crypto';
const timestamp = String(Math.floor(Date.now() / 1000));
const raw = JSON.stringify({
  id: 'test-payment-event-1',
  paymentIntentId: process.env.TEST_PAYMENT_INTENT_ID,
  status: 'SUCCEEDED',
  amount: Number(process.env.TEST_PAYMENT_AMOUNT),
  currency: 'XOF'
});
const signature = createHmac('sha256', process.env.PAYMENT_WEBHOOK_SECRET)
  .update(timestamp + '.').update(Buffer.from(raw, 'utf8')).digest('hex');
const response = await fetch('http://localhost:3000/api/v1/payments/webhooks/mock', {
  method: 'POST',
  headers: {
    'content-type': 'application/json',
    'x-payment-timestamp': timestamp,
    'x-payment-signature': 'v1=' + signature
  },
  body: raw
});
console.log(response.status, await response.json());
```

Do not reserialize/reformat the body after signing. Use a fresh provider event ID for a new event. The callback returns `received:true` and can indicate `duplicate`, `ignored` or `mock:true`; an ignored terminal/expired callback must not revive the order.

## Admin operations and KDS

All paths in this table have `/admin` prefix. `A/S` means ADMIN or kitchen-scoped STAFF; `A` means ADMIN only. The admin controller exposes explicit business operations, not arbitrary status/table writes.

| Method/path under `/admin` | Role | K | Body / purpose |
| --- | --- | --- | --- |
| GET `/dashboard` | A/S | — | Dashboard metrics, scoped kitchen/recent-order data |
| GET `/orders`, `/orders/:id` | A/S | — | List/detail; list filters `status`, `productionStatus`, `paymentStatus`, `from`, `to`, `kitchenId`, `search` |
| POST `/orders/:id/cancel` | A/S | K | `{reason}`; delegates to commerce; see integration note below |
| POST `/orders/:id/refunds` | A | K | `{amount,reason}`; delegates to commerce/provider refund processing |
| GET `/kds/tickets` | A/S | — | Default QUEUED/PREPARING/READY; optional production `status` |
| POST `/kds/tickets/:id/start` | A/S | K | No body; QUEUED → PREPARING |
| POST `/kds/tickets/:id/complete` | A/S | K | No body; PREPARING → READY |
| POST `/orders/:id/ready` | A/S | K | Same READY operation using order UUID |
| GET, POST `/catalog/products` | A/S | — | List/create; create starts with zero stock |
| GET, PUT, DELETE `/catalog/products/:id` | A/S | — | Read/full update/archive; DELETE `{reason}` |
| PATCH `/catalog/products/:id/availability` | A/S | — | `{available:boolean}` |
| POST `/catalog/products/:id/stock-adjustments` | A/S | K | Signed `{quantity,reason}` |
| GET `/catalog/categories` | A/S | — | Reference categories |
| POST `/catalog/categories`; PUT `/catalog/categories/:id` | A | — | `{name,slug,sortOrder}` |
| DELETE `/catalog/categories/:id` | A | — | `{reason}`; only unused categories |
| GET, POST `/ingredients`; PUT `/ingredients/:id` | A/S | — | List/create/update metadata; body below |
| POST `/ingredients/:id/adjustments` | A/S | K | Signed `{quantity,reason}`; cannot reduce below reservations |
| GET `/stock-movements` | A/S | — | Ingredient stock ledger; period filters |
| GET, POST `/recipes`; PUT `/recipes/:id` | A/S | — | List/create/full update; body below |
| DELETE `/recipes/:id` | A/S | — | `{reason}`; pending stock reservations block deletion |
| GET, POST `/suppliers`; PUT `/suppliers/:id` | A | — | `{name,phone,email?,active}` for writes; E.164 phone |
| GET `/purchase-orders` | A/S | — | Supplier orders |
| POST `/purchase-orders` | A/S | K | `{kitchenId,supplierId,items:[{ingredientId,quantity,unitCostMinor}]}` |
| POST `/purchase-orders/:id/receive` | A/S | K | `{reason}`; full ORDERED → RECEIVED receipt exactly once |
| GET `/coupons`; POST `/coupons`; PUT `/coupons/:id` | A | Writes K | Coupon body below; `usedCount` server-managed |
| GET, POST `/campaigns`; PUT `/campaigns/:id` | A | — | Draft body `{name,title,body}`; no arbitrary campaign status |
| DELETE `/campaigns/:id` | A | — | `{reason}`; archive draft |
| GET, POST `/staff` | A | — | Safe staff list / create body below |
| PATCH `/staff/:id` | A | — | `{reason,displayName?,role?,kitchenId?,active?,password?}` |
| GET `/customers` | A | — | CRM list and completed-order statistics |
| GET `/payments`, `/refunds` | A | — | Period-filtered records; optional kitchen |
| GET `/finance`, `/finance/reconciliation` | A | — | Captured/refunded/net totals, ledger and discrepancy checks; optional kitchen |
| GET `/analytics` | A/S | — | Scoped grouped kitchen/order/payment/production statistics |
| GET `/audit-logs` | A | — | Immutable audit records; period and action/resource search |

KDS only accepts synchronized order/ticket transitions on a confirmed/fulfilling paid order. Start consumes any still-reserved stock atomically and skips quantities already consumed by commerce payment. Ingredient consumption uses checkout reservation snapshots, never the current mutable recipe, and checks reservation kitchen ownership. Scheduled orders cannot start before `requestedAt − (maximum quoted item prepMinutes + quoted zone etaMinutes)`. Audit, order event and outbox event share the transaction. Replaying the same key does not consume twice; a new key cannot repeat a completed transition. READY creates a missing UNASSIGNED delivery and preserves any existing assignment; dispatch remains a separate module.

For an E2E test: complete signed mock payment, GET `/admin/kds/tickets`, POST `/:ticketId/start` with a fresh UUID key, then POST `/:ticketId/complete` with another. Inspect `order.productionStatus`, `ProductionTicket.status`, stock/movement rows and `order.ready` outbox. STAFF from another kitchen must receive 403 without writes.

**Cancellation integration note:** the admin route delegates to `CommerceService.cancel`. The commerce helper reviewed during implementation was CUSTOMER-only; its scoped ADMIN/STAFF authorization must be completed/verified during integration before the admin cancel route is treated as operational. Do not bypass it by impersonating the customer.

Minimal product create/full-update body:

```json
{
  "kitchenId":"55555555-5555-4555-8555-555555555555",
  "name":"Poulet braisé","slug":"poulet-braise","status":"ACTIVE",
  "basePriceMinor":2000,"available":true,"prepMinutes":20,"configurable":false,
  "allergens":[],"tags":[],"variants":[],"modifierGroups":[]
}
```

Optional product metadata: `brandId`, `categoryId`, `description`, HTTPS `imageUrl`. Variants are `{id?,name,sku,priceMinor,isDefault,available}`; supplied UUIDs must already belong to this product. At most one available default variant. PUT supplies the full variant/group arrays; omitted existing variants are removed from the live catalog while historical order snapshots remain intact. Product kitchen is immutable; DELETE archives the product.

Modifier group shape matches commerce and the seed, including string IDs:

```json
{
  "id":"sauce","title":"Sauce","selection":"single","min":1,"max":1,
  "options":[{
    "id":"piment","label":"Piment","priceDelta":100,"available":true,
    "allergens":[],"incompatibleWith":[]
  }]
}
```

Use `selection:"multiple"` for multiple choices. Duplicate IDs/SKUs, impossible min/max, unavailable required choices and unknown/self incompatibilities are rejected. Groups/options/variants have bounded array sizes.

Inventory/recipe examples:

```json
{"kitchenId":"<UUID>","name":"Riz","unit":"g","threshold":500,"costMinor":2,"allergens":[]}
```

```json
{"quantity":2000,"reason":"Inventaire initial vérifié"}
```

```json
{"kitchenId":"<UUID>","productId":"<UUID>","name":"Riz signature","instructions":"Cuire puis dresser.","ingredients":[{"ingredientId":"<UUID>","quantity":150}]}
```

Ingredient units are integer smallest units: `g`, `ml`, `piece`; send 3400 g for 3.4 kg. Unit/kitchen cannot be changed after creation. Initial stock is zero. Purchase receipt adds stock from immutable purchase-line snapshots and updates weighted average unit cost; it does not accept replacement lines/quantities at reception. Corrections use explicit adjustment with a reason.

Coupon create/full-update:

```json
{"code":"BIENVENUE","label":"Offre de bienvenue","discount":500,"freeDelivery":false,"minimumTotal":2000,"maxUses":100,"startsAt":"2026-10-01T00:00:00Z","expiresAt":"2026-11-01T00:00:00Z","active":true}
```

Staff creation:

```json
{"displayName":"Opérateur cuisine","email":"cook@example.com","role":"STAFF","kitchenId":"<UUID>","password":"a-long-unique-password"}
```

Optional `phone` is E.164. Roles are STAFF or ADMIN; STAFF requires a kitchen. Passwords are 12–128 characters and hashed with the identity scrypt helper. Responses omit password hashes and MFA secrets. Role/kitchen/password changes and deactivation revoke sessions; self-demotion/deactivation and removal of the last active ADMIN are rejected. MFA provisioning is additionally required for password login.

Campaign endpoints manage drafts only; they do not claim to send notifications. Finance reconciliation compares local order, payment, refund and paired ledger records, not an external provider statement.

## Driver onboarding, dispatch and fulfillment

Driver routes require DRIVER unless specified. Onboarding profile/vehicle/documents must be valid before submit; operational availability and payouts require approval. Assigned work is restricted to the assigned driver.

| Method/path | Role | K | Body / behavior |
| --- | --- | --- | --- |
| GET `/driver/profile` | DRIVER | — | Own application/profile |
| PATCH `/driver/profile` | DRIVER | — | `{fullName,city}` |
| PATCH `/driver/vehicle` | DRIVER | — | `{vehicleType:"MOTORCYCLE"\|"BICYCLE"\|"CAR",vehiclePlate}` |
| PATCH `/driver/documents` | DRIVER | — | `{documents:[{kind,fileId}]}`; 1–4 verified owned files |
| POST `/driver/application/submit` | DRIVER | K | No body; validates application/documents; SUBMITTED |
| PATCH `/driver/availability` | DRIVER | — | `{availability:"AVAILABLE"\|"OFFLINE"}`; BUSY is server-managed |
| PATCH `/driver/tracking-consent` | DRIVER | — | `{consentTracking:boolean}` |
| GET `/driver/offers` | DRIVER | — | Own offers |
| POST `/driver/offers/:id/accept`, `/reject` | DRIVER | K | No body; atomic offer response |
| GET `/driver/deliveries/active`, `/history`, `/:id` | DRIVER | — | Own projected delivery records, no proof hashes |
| POST `/driver/deliveries/:id/arrive-pickup` | DRIVER | K | No body; ASSIGNED/TO_PICKUP → AT_PICKUP |
| POST `/driver/deliveries/:id/confirm-pickup` | DRIVER | K | `{code}`; READY production and valid pickup proof; AT_PICKUP → PICKED_UP |
| POST `/driver/deliveries/:id/arrive-dropoff` | DRIVER | K | No body; PICKED_UP/TO_DROPOFF → ARRIVED |
| POST `/driver/deliveries/:id/confirm-dropoff` | DRIVER | K | `{code}`; valid customer proof; ARRIVED → DELIVERED |
| POST `/driver/deliveries/:id/incidents` | DRIVER | K | `{type,description}`; description 3–2000 characters |
| POST `/driver/deliveries/:id/location` | DRIVER | — | `{latitude,longitude}`; active assignment, explicit consent and valid coordinate ranges |
| GET `/driver/earnings`, `/driver/payouts` | DRIVER | — | Own ledger/balance and payout requests; limit/offset |
| POST `/driver/payouts` | DRIVER | K | `{amount}` positive integer within available earnings; creates REQUESTED payout |
| GET `/admin/drivers` | ADMIN | — | limit/offset, optional DRAFT/SUBMITTED/APPROVED/REJECTED `status` |
| POST `/admin/drivers/:id/approve`, `/reject` | ADMIN | K | `{reason}`; id is driver user UUID |
| GET `/admin/dispatch/jobs` | ADMIN, STAFF | — | Scoped deliveries; limit/offset |
| GET `/admin/dispatch/jobs/:id/offers` | ADMIN, STAFF | — | Scoped delivery offers; limit/offset |
| POST `/admin/dispatch/jobs/:id/offers` | ADMIN, STAFF | K | `{driverId,expiresInSeconds?}`; expiry 15–300 seconds |
| POST `/admin/dispatch/jobs/:id/assign`, `/reassign` | ADMIN, STAFF | K | `{driverId,reason}`; service enforces availability/transition constraints |
| POST `/admin/dispatch/jobs/:id/expire-offers` | ADMIN, STAFF | — | No body; expire eligible offers |
| POST `/admin/dispatch/orders/:id/pickup-code` | ADMIN, STAFF | — | No body; READY order and pre-pickup delivery; returns fresh `{code}` |
| POST `/orders/:id/delivery-proof-code` | CUSTOMER | — | No body; own order after pickup; `{code,expiresAt}` |

Incident types: ACCIDENT, BREAKDOWN, CUSTOMER_UNREACHABLE, ADDRESS_ISSUE, DAMAGED_ORDER, OTHER. Latitude range −90…90, longitude −180…180. Location retention and rate controls are server-enforced; turning off consent or completing delivery clears operational location data according to the driver service.

IDs differ by route: KDS start/complete use a production-ticket ID; `/driver/deliveries/:id` and dispatch `jobs/:id` use a delivery ID; proof-code issuance paths use an order ID. Do not substitute the order ID for the delivery ID.

An integration fulfillment sequence after KDS READY:

1. ADMIN approves a submitted driver with a reason and idempotency key. DRIVER sets AVAILABLE.
2. ADMIN/scoped STAFF offers or assigns the delivery; DRIVER accepts an offer if used. Competing accepts cannot assign one job twice or give an unavailable driver conflicting work.
3. DRIVER calls arrive-pickup. Scoped kitchen staff calls pickup-code and hands the returned code to the driver, who confirms pickup with `{code}` and a fresh key.
4. CUSTOMER obtains a six-digit delivery-proof code for the owned order after pickup. DRIVER calls arrive-dropoff, obtains the customer's code at handoff, then confirms dropoff with `{code}` and a fresh key.
5. Completion atomically updates delivery/order, credits one earning ledger entry and customer loyalty, and releases driver availability. A payout request reserves available earnings but does not send real money.

Proof values are freshly generated; there are no fixed demo codes or environment bypasses. Pickup proof is rotated/consumed by its workflow. Customer dropoff proof expires after 10 minutes and has a persisted attempt limit. Drivers cannot retrieve either proof through list/detail APIs. A failed proof attempt remains recorded even though the HTTP response is an error; replaying the same idempotency key does not grant a fresh attempt.

## Private driver document storage

| Method/path | Role | Body / result |
| --- | --- | --- |
| POST `/driver/documents/upload-url` | DRIVER, ADMIN | `{mimeType,size,kind}` → `{fileId,uploadUrl,method:"PUT",headers,expiresIn:300}` |
| POST `/driver/documents/:id/complete` | DRIVER owner, ADMIN | No body; verifies uploaded object and returns safe file metadata |
| GET `/driver/documents/:id/download-url` | DRIVER owner, ADMIN | `{url,expiresIn:120}` for a verified private file |

MIME types: `image/jpeg`, `image/png`, `application/pdf`. Size: 1–5,242,880 bytes. Kinds: IDENTITY, LICENSE, ATTESTATION, VEHICLE. Upload the binary directly to `uploadUrl` using its method/headers, then call complete, then reference `fileId` in PATCH `/driver/documents`. Completion validates declared size, MIME and file signature and freezes the verified object under a private key. Document URLs are short-lived bearer capabilities; they are not public catalog image URLs.

## Groups, schedules and subscriptions

All routes below require CUSTOMER; plans were listed under public discovery.

| Method/path | K | Body / behavior |
| --- | --- | --- |
| GET `/group-orders`, `/group-orders/:id` | — | Own/member groups; list cursor page |
| POST `/group-orders` | K | `{name,expiresInMinutes?}`; 15–10080 minutes, default 1440 |
| POST `/group-orders/join` | K | `{code}`; use returned `MIA-` invite code |
| POST `/group-orders/:id/close` | — | No body; authorized owner action |
| GET `/schedules`, `/schedules/:id` | — | Own schedules; list cursor page |
| POST `/schedules` | K | `{name,dayOfWeek,time,timezone?,enabled?,items?}` |
| PATCH `/schedules/:id` | — | Partial schedule fields |
| PATCH `/schedules/:id/enabled` | — | `{enabled:boolean}` |
| DELETE `/schedules/:id` | — | Delete own schedule |
| GET `/subscriptions` | — | Own subscription records; cursor page |
| POST `/subscriptions` | K | `{plan:"ESSENTIEL"\|"CONFORT"\|"TRIBU"}` |
| POST `/subscriptions/:id/pause`, `/cancel` | — | No body; allowed subscription transition |

Group invite codes match `MIA-` followed by 24 uppercase hexadecimal characters; use the generated code, not an invented short code. Schedule `dayOfWeek` is 1–7 and `time` is `HH:mm`; default timezone is `Africa/Abidjan`. Optional items are up to 50 `{productId,quantity}` entries, quantity 1–20. The services explicitly report `sharedCheckoutAvailable:false` for groups, `automaticOrderingAvailable:false` for schedules, and `paymentIntegrationAvailable:false` for plans/new subscriptions. Use the normal validated checkout/payment workflow for actual orders. Clients must not infer a production recurring-payment provider from plan prices.

## Health, verification and remaining integration work

- PUBLIC GET `/health/live`: process liveness. PUBLIC GET `/health/ready`: PostgreSQL/Redis checks; 503 when a dependency is down.
- Admin tests: from `backend`, run `node --test src/modules/admin/test/admin.test.cjs`. The suite uses in-memory TypeScript compilation and transaction fakes; PostgreSQL concurrency and HTTP guards require integration tests.
- Type-check: `node node_modules/typescript/bin/tsc -p tsconfig.build.json --noEmit --incremental false` after generating Prisma from the shared current schema.
- The shared schema/client must include commerce `IngredientReservation` (including kitchen ownership) and requested-order-time fields. KDS and commerce must use the same stock lifecycle.
- Before treating the whole platform as production-ready, complete the real payment/payout provider, staff MFA provisioning, production OTP delivery, and frontend HTTP/auth/error/retry wiring. Mock callbacks and demo UI actions do not establish those integrations.

Source map: `backend/src/modules/{identity,catalog,customers,commerce,admin,drivers,engagement,storage,health}`; response/error behavior in `backend/src/common/http`; shared transaction/idempotency behavior in `backend/src/common/business.ts`. Keep this contract aligned with the controller and service implementations when changing routes.

## KDS : préparation des articles et contrôle final

POST /api/v1/admin/kds/tickets/:id/checklist ajoute les actions initialize, complete_line et verify, avec expectedVersion et Idempotency-Key UUID. La permission production.write et le périmètre cuisine sont obligatoires. GET /admin/kds/tickets expose la checklist et sa version. Les routes complete/ready exigent toutes les lignes terminées et le contrôle final persistant. Voir [contrat et migration KDS](api/KDS_CHECKLIST.md).

Extension 3B : les recettes acceptent productionSteps ordonné (station/label), figé dans le devis puis la commande. Le schéma 2 ajoute steps à chaque ligne ; complete_step exige lineIndex/stepIndex et upgrade convertit le schéma 1 en préservant sa progression. complete_line ne contourne pas plusieurs étapes. Une modification du plan de recette impose expectedVersion ; un vrai changement entre devis et commande impose un nouveau devis. Voir [étapes de production KDS](api/KDS_PRODUCTION_STEPS.md).

Extension 3C : GET tickets accepte station et taskState (pending/available/blocked/completed). Recherche et filtres sont appliqués avant pagination ; total en tickets, stationTasks par ticket. Droits cuisine existants et mutations versionnées conservés. Voir [file par poste KDS](api/KDS_STATION_QUEUE.md).

Admin A3 : le registre de reprise accepte purchase.create avec resourceId égal à la cuisine et payload PurchaseOrderDto. Création sans effet stock, reçu contenant le bon créé, réception totale existante conservée. Voir [bons d’achat et reprise](api/ADMIN_PURCHASE_ORDERS.md).

Admin A4.1–A4.2 : API des règlements manuels, finance.payout, transitions versionnées/idempotentes et preuve privée PAYOUT_PROOF. Solde commun Dely/Finance avec montants réservés et payés distincts. Migration additive, interface Finance encore à raccorder. Voir [règlements manuels](api/ADMIN_MANUAL_PAYOUTS.md).
