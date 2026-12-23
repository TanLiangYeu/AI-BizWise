import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/utils/validators.dart';

void main() {
  group('AppValidators', () {
    test('requires values and checks email format', () {
      expect(AppValidators.required('  '), 'This field is required.');
      expect(
        AppValidators.email('not-an-email'),
        'Enter a valid email address.',
      );
      expect(AppValidators.email('owner@example.com'), isNull);
    });

    test('checks password length and confirmation', () {
      expect(
        AppValidators.password('12345'),
        'Password must be at least 6 characters.',
      );
      expect(AppValidators.password('123456'), isNull);
      expect(
        AppValidators.confirmPassword('different', '123456'),
        'Passwords do not match.',
      );
      expect(AppValidators.confirmPassword('123456', '123456'), isNull);
    });
  });
}
