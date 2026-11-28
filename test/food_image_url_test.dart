import 'package:flutter_test/flutter_test.dart';
import 'package:miadounou/shared/widgets/product_widgets.dart';

void main() {
  const photo =
      'http://127.0.0.1:3000/assets/images/catalogue/dishes/frites/main.jpg';

  test('loopback photo is served from the device-reachable API host', () {
    expect(
      FoodImage.resolveUrl(photo, 'http://192.168.1.166:3000/api/v1'),
      'http://192.168.1.166:3000/assets/images/catalogue/dishes/frites/main.jpg',
    );
    expect(
      FoodImage.resolveUrl(photo, 'http://10.0.2.2:3000/api/v1'),
      'http://10.0.2.2:3000/assets/images/catalogue/dishes/frites/main.jpg',
    );
  });

  test('other URLs are left untouched', () {
    const wiki = 'https://upload.wikimedia.org/wikipedia/commons/6/64/a.jpg';
    expect(FoodImage.resolveUrl(wiki, 'http://10.0.2.2:3000/api/v1'), wiki);
    expect(FoodImage.resolveUrl(photo, 'http://localhost:3000/api/v1'), photo);
    expect(FoodImage.resolveUrl(photo, ''), photo);
    expect(
      FoodImage.resolveUrl('assets/images/fries.jpg', 'http://10.0.2.2:3000'),
      'assets/images/fries.jpg',
    );
  });
}
