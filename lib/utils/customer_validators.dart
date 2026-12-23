import 'validators.dart';

class CustomerValidators {
  static String? name(String? value) =>
      AppValidators.required(value, label: 'Name');

  static String? phone(String? value) {
    final requiredError = AppValidators.required(value, label: 'Phone number');
    if (requiredError != null) return requiredError;
    final normalized = value!.trim();
    final allowedCharacters = RegExp(r'^[0-9+().\-\s]+$');
    final digits = normalized.replaceAll(RegExp(r'\D'), '');
    if (!allowedCharacters.hasMatch(normalized) ||
        digits.length < 7 ||
        digits.length > 15) {
      return 'Enter a valid phone number.';
    }
    return null;
  }

  static String? email(String? value) => AppValidators.email(value);

  static String? address(String? value) =>
      AppValidators.required(value, label: 'Address');
}
