import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/utils/business_category_validators.dart';

void main() {
  group('BusinessCategoryValidators', () {
    test('requires a category name', () {
      expect(
        BusinessCategoryValidators.name(' '),
        'Please enter a category name.',
      );
      expect(BusinessCategoryValidators.name('Food'), isNull);
    });

    test('limits category name length', () {
      expect(
        BusinessCategoryValidators.name('x' * 81),
        'Category name must be 80 characters or fewer.',
      );
    });
  });
}
