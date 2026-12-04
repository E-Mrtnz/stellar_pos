import 'package:flutter_test/flutter_test.dart';
import 'package:stellar_pos/core/utils/product_utils.dart';

void main() {
  test('products without a positive purchase cost have no calculable profit', () {
    final products = <Map<String, dynamic>>[
      {'price': 1.25},
      {'cost': null, 'price': 1.25},
      {'cost': '', 'price': 1.25},
      {'cost': 0, 'price': 1.25},
      {'cost': '0.00', 'price': 1.25},
      {'cost': -1, 'price': 1.25},
    ];

    for (final product in products) {
      expect(ProductUtils.hasPurchaseCost(product), isFalse);
      expect(ProductUtils.profit(product), 0);
      expect(ProductUtils.profitPercentage(product), 0);
    }
  });

  test('products with a positive purchase cost retain normal profit', () {
    final product = <String, dynamic>{'cost': 1.00, 'price': 1.25};

    expect(ProductUtils.hasPurchaseCost(product), isTrue);
    expect(ProductUtils.profit(product), closeTo(0.25, 0.000001));
    expect(ProductUtils.profitPercentage(product), closeTo(25, 0.000001));
  });

  test('legacy map pricing adapter uses centralized group pricing', () {
    final product = <String, dynamic>{
      'id': 'p1',
      'name': 'Bubbaloo',
      'unit': 'unidad',
      'cost': 0.05,
      'price': 0.10,
      'stock': 10,
      'minStock': 1,
      'maxStock': 20,
      'hasGroupPricing': true,
      'groupQuantity': 3,
      'groupPrice': 0.25,
    };

    expect(ProductUtils.priceForQuantity(product, 5), 0.45);
    expect(ProductUtils.priceForQuantity(product, 6), 0.50);
  });
}
