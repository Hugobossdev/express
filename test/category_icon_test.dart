import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/core/models/catalog_models.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';

Category _c(String name, String slug) =>
    Category(id: slug, name: name, imageAsset: '', tagline: '', slug: slug);

void main() {
  test('home category glyphs follow the live category names', () {
    expect(
      CategoryBubble.iconFor(_c('Braisés et alloco', 'braises-et-alloco')),
      Icons.outdoor_grill,
    );
    expect(
      CategoryBubble.iconFor(
        _c('Accompagnements', 'accompagnements-africains'),
      ),
      Icons.tapas,
    );
    expect(CategoryBubble.iconFor(_c('Pâtisserie', 'cat_cakes')), Icons.cake);
    expect(
      CategoryBubble.iconFor(_c('Petit-déjeuner', 'petit-dejeuner')),
      Icons.free_breakfast,
    );
    expect(CategoryBubble.iconFor(_c('Inconnue', 'x')), Icons.restaurant);
  });
}
