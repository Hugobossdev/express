import 'package:flutter/foundation.dart';

@immutable
class DataProvenance {
  const DataProvenance({
    this.stockStatus,
    this.priceStatus,
    this.allergensStatus,
    this.reviewRequired,
  });
  final String? stockStatus, priceStatus, allergensStatus;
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
    return DataProvenance(
      stockStatus: value['stockStatus'],
      priceStatus: value['priceStatus'],
      allergensStatus: value['allergensStatus'],
      reviewRequired: value['reviewRequired'],
    );
  }
}
