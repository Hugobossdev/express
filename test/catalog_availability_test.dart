import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/data_provenance.dart';

void main() {
  test('photo credit comes from catalog metadata and survives persistence', () {
    final fromApi = DataProvenance.fromJson({
      'priceStatus': 'CONFIRMED',
      'photo': {
        'author': 'Zakouski',
        'license': 'CC BY-SA 4.0',
        'sourceUrl': 'https://example.test',
      },
    });
    expect(
      fromApi.photoCredit,
      'Photo d’illustration : Zakouski, CC BY-SA 4.0',
    );
    expect(
      DataProvenance.fromJson(fromApi.toJson()).photoCredit,
      fromApi.photoCredit,
    );
    // No photo, or an incomplete credit: nothing is invented.
    expect(DataProvenance.fromJson({'photo': null}).photoCredit, isNull);
    expect(
      DataProvenance.fromJson({
        'photo': {'author': 'Zakouski'},
      }).photoCredit,
      isNull,
    );
    expect(const DataProvenance().toJson().containsKey('photoCredit'), isFalse);
  });
}
