import 'cart_models.dart';

enum GroupStatus {
  open('OPEN', 'Ouvert'),
  addsClosed('ADDS_CLOSED', 'Ajouts terminés'),
  locked('LOCKED', 'Verrouillé'),
  awaitingPayment('AWAITING_PAYMENT', 'En attente de paiement'),
  ordered('ORDERED', 'Commandé'),
  expired('EXPIRED', 'Expiré'),
  canceled('CANCELED', 'Annulé'),

  /// État ajouté par un serveur plus récent : on montre le groupe, sans action.
  unknown('', 'État non reconnu');

  const GroupStatus(this.code, this.label);
  final String code, label;

  /// Il reste quelque chose à faire avant la commande : à montrer en haut du panier.
  bool get ongoing => index <= awaitingPayment.index;

  /// L'organisateur peut verrouiller, ou renouveler son devis.
  bool get payable => index <= locked.index;
}

GroupStatus groupStatusOf(Object? code) =>
    GroupStatus.values.where((s) => s.code == code).firstOrNull ??
    GroupStatus.unknown;

/// Une ligne de « Mes groupes ».
class GroupSummary {
  GroupSummary.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['name'] as String,
      status = groupStatusOf(j['status']),
      isOwner = j['role'] == 'OWNER',
      ownerName = j['ownerName'] as String?,
      deadlineLabel = j['deadlineLabel'] as String?,
      slotLabel = j['slotLabel'] as String?,
      memberCount = j['memberCount'] as int;

  final String id, name;
  final GroupStatus status;
  final bool isOwner;
  final String? ownerName, deadlineLabel, slotLabel;
  final int memberCount;
}

/// Ce qu'on montre avant de rejoindre.
class GroupPreview {
  GroupPreview.fromJson(Map<String, dynamic> j)
    : name = j['name'] as String,
      ownerName = j['ownerName'] as String?,
      kitchenName = j['kitchenName'] as String?,
      area = j['area'] as String?,
      deadlineLabel = j['deadlineLabel'] as String?,
      slotLabel = j['slotLabel'] as String?,
      alreadyMember = j['alreadyMember'] == true;

  final String name;
  final String? ownerName, kitchenName, area, deadlineLabel, slotLabel;
  final bool alreadyMember;
}

class GroupLine {
  GroupLine.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      version = j['version'] as int,
      productId = j['productId'] as String,
      productName = j['productName'] as String,
      imageAsset = j['imageAsset'] as String? ?? '',
      variantLabel = j['variantLabel'] as String?,
      options = (j['options'] as List).cast<String>(),
      quantity = j['quantity'] as int,
      lineTotal = j['lineTotal'] as int,
      unitPrice = j['unitPrice'] as int,
      previousUnitPrice = j['previousUnitPrice'] as int?,
      blocked = (j['blocked'] as Map?)?['message'] as String?,
      item = j['line'] == null
          ? null
          : CartItem.fromJson({
              ...Map<String, dynamic>.from(j['line'] as Map),
              'id': j['id'],
              // Le groupe ne date pas ses lignes ; personne ne lit ces deux champs ici.
              'createdAt': '1970-01-01T00:00:00.000Z',
              'updatedAt': '1970-01-01T00:00:00.000Z',
            });

  final String id, productId, productName, imageAsset;
  final int version, quantity, unitPrice, lineTotal;
  final String? variantLabel;
  final List<String> options;

  /// Prix au moment de l'ajout, s'il a changé depuis.
  final int? previousUnitPrice;

  /// Pourquoi ce plat ne peut plus être commandé.
  final String? blocked;

  /// Choix et consignes : seulement pour leur auteur et l'organisateur.
  final CartItem? item;

  String get details => [?variantLabel, ...options].join(' • ');
}

class GroupMember {
  GroupMember.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['name'] as String,
      done = j['done'] == true,
      isOwner = j['owner'] == true,
      isMe = j['me'] == true,
      subtotal = j['subtotal'] as int,
      lines = [
        for (final line in j['lines'] as List)
          GroupLine.fromJson(Map<String, dynamic>.from(line as Map)),
      ];

  final String id, name;
  final bool done, isOwner, isMe;
  final int subtotal;
  final List<GroupLine> lines;
}

class GroupTotals {
  GroupTotals.fromJson(Map<String, dynamic> j)
    : subtotal = j['subtotal'] as int,
      deliveryFee = j['deliveryFee'] as int,
      discount = j['discount'] as int,
      serviceFee = j['serviceFee'] as int,
      total = j['total'] as int;

  final int subtotal, deliveryFee, discount, serviceFee, total;
}

class GroupQuote {
  GroupQuote.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      expiresAt = DateTime.parse(j['expiresAt'] as String),
      validFor = Duration(seconds: j['validForSeconds'] as int),
      couponCode = j['couponCode'] as String?;

  final String id;
  final DateTime expiresAt;

  /// Compté par le serveur : l'horloge du téléphone n'y change rien.
  final Duration validFor;
  final String? couponCode;
}

/// Le groupe tel que cette personne a le droit de le voir.
class GroupOrder {
  GroupOrder.fromJson(Map<String, dynamic> j)
    : id = j['id'] as String,
      name = j['name'] as String,
      status = groupStatusOf(j['status']),
      isOwner = j['role'] == 'OWNER',
      version = j['version'] as int,
      expiresAt = DateTime.parse(j['expiresAt'] as String),
      closesAt = DateTime.parse(j['closesAt'] as String),
      deadlineLabel = j['deadlineLabel'] as String?,
      requestedTime = j['requestedTime'] == null
          ? null
          : DateTime.parse(j['requestedTime'] as String),
      slotLabel = j['slotLabel'] as String?,
      kitchenId = (j['kitchen'] as Map)['id'] as String,
      kitchenName = (j['kitchen'] as Map)['name'] as String,
      area = j['area'] as String?,
      ownerName = j['ownerName'] as String?,
      members = [
        for (final member in j['members'] as List)
          GroupMember.fromJson(Map<String, dynamic>.from(member as Map)),
      ],
      orderStep = j['orderStep'] as String?,
      totals = j['totals'] == null
          ? null
          : GroupTotals.fromJson(Map<String, dynamic>.from(j['totals'] as Map)),
      portions = j['portions'] as int?,
      slotPortions = j['slotPortions'] as int?,
      code = j['code'] as String?,
      link = j['link'] as String?,
      addressId = j['addressId'] as String?,
      orderId = j['orderId'] as String?,
      canResume = j['canResume'] == true,
      quote = j['quote'] == null
          ? null
          : GroupQuote.fromJson(Map<String, dynamic>.from(j['quote'] as Map));

  final String id, name, kitchenId, kitchenName;
  final GroupStatus status;
  final bool isOwner, canResume;
  final int version;
  final DateTime expiresAt, closesAt;
  final DateTime? requestedTime;
  final String? deadlineLabel, slotLabel, area, ownerName, orderStep;
  final List<GroupMember> members;
  final GroupTotals? totals;
  final int? portions, slotPortions;

  /// Seulement chez l'organisateur.
  final String? code, link, addressId, orderId;
  final GroupQuote? quote;

  GroupMember get me => members.firstWhere((member) => member.isMe);
}
