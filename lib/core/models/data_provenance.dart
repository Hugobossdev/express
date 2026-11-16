import 'package:flutter/foundation.dart';

@immutable
class DataProvenance {
  const DataProvenance({
    this.stockStatus,
    this.priceStatus,
    this.allergensStatus,
    this.reviewRequired,
    this.photoCredit,
  });
  final String? stockStatus, priceStatus, allergensStatus;

  /// Author and licence of an illustration photo (attribution is mandatory).
  final String? photoCredit;
  final bool? reviewRequired;
  bool get isTest => stockStatus == 'TEST_DATA';
  bool get allergensVerified => allergensStatus == 'VERIFIED';
  List<String> get notices => [
    if (isTest) 'Stock TEST : essais locaux uniquement.',
    if (priceStatus != 'CONFIRMED')
      priceStatus == 'PROPOSED'
          ? 'Prix proposé, à confirmer.'
          : 'Statut du prix non renseigné.',
    if (!allergensVerified)
      'Allergènes non vérifiés : demander confirmation à la cuisine.',
    if (reviewRequired == true) 'Relecture des informations demandée.',
  ];
  Map<String, dynamic> toJson() => {
    'stockStatus': stockStatus,
    'priceStatus': priceStatus,
    'allergensStatus': allergensStatus,
    'reviewRequired': reviewRequired,
    if (photoCredit != null) 'photoCredit': photoCredit,
  };
  factory DataProvenance.fromJson(dynamic value) {
    if (value == null) return const DataProvenance();
    if (value is! Map) throw const FormatException('Provenance invalide.');
    for (final key in ['stockStatus', 'priceStatus', 'allergensStatus']) {
      if (value[key] != null && value[key] is! String) {
        throw const FormatException('Provenance invalide.');
      }
    }
    if (value['reviewRequired'] != null && value['reviewRequired'] is! bool) {
      throw const FormatException('Provenance invalide.');
    }
    // Catalog metadata carries `photo`; a persisted copy carries `photoCredit`.
    final photo = value['photo'];
    final author = photo is Map ? photo['author'] : null;
    final license = photo is Map ? photo['license'] : null;
    final stored = value['photoCredit'];
    return DataProvenance(
      photoCredit: author is String && license is String
          ? 'Photo d’illustration : $author, $license'
          : stored is String
          ? stored
          : null,
      stockStatus: value['stockStatus'],
      priceStatus: value['priceStatus'],
      allergensStatus: value['allergensStatus'],
      reviewRequired: value['reviewRequired'],
    );
  }
}
