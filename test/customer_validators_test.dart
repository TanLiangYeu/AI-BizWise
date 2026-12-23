import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/utils/customer_validators.dart';

void main() {
  group('CustomerValidators', () {
    test('requires customer name and address', () {
      expect(CustomerValidators.name(' '), 'Name is required.');
      expect(CustomerValidators.name('Aina'), isNull);
      expect(CustomerValidators.address(''), 'Address is required.');
      expect(CustomerValidators.address('Kuala Lumpur'), isNull);
    });

    test('checks phone values without over-restricting formatting', () {
      expect(CustomerValidators.phone(''), 'Phone number is required.');
      expect(CustomerValidators.phone('+60 12-345 6789'), isNull);
      expect(CustomerValidators.phone('123456'), 'Enter a valid phone number.');
      expect(
        CustomerValidators.phone('call me maybe'),
        'Enter a valid phone number.',
      );
    });

    test('requires a valid email address', () {
      expect(
        CustomerValidators.email('not-an-email'),
        'Enter a valid email address.',
      );
      expect(CustomerValidators.email('customer@example.com'), isNull);
    });
  });
}
