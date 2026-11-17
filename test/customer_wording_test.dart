import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/data_provenance.dart';
import 'package:miadounou/core/utils/formatters.dart';
import 'package:miadounou/shared/widgets/data_notices.dart';

void main() {
  test('order and ticket ids read as a short uppercase reference', () {
    expect(
      Formatters.shortId('04ed7838-d684-4baa-8111-374954df834c'),
      '04ED7838',
    );
    expect(Formatters.shortId('abc'), 'ABC');
  });

  test('customers never see price or review workflow statuses', () {
    const draft = DataProvenance(
      priceStatus: 'PROPOSED',
      allergensStatus: 'TO_CONFIRM',
      reviewRequired: true,
    );
    final all = [...draft.notices, ...ProvenanceNotice.compactLines(draft)];
    expect(all.where((l) => l.contains('Prix')), isEmpty);
    expect(all.where((l) => l.contains('Relecture')), isEmpty);
    expect(draft.notices, [
      'Allergènes non vérifiés : demander confirmation à la cuisine.',
    ]);
    expect(ProvenanceNotice.compactLines(draft), ['Allergènes à confirmer']);
  });
}
