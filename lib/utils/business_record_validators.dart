class BusinessRecordValidators {
  static String? salesAmount(String? value) =>
      _validateAmount(value, 'sales');

  static String? expenseAmount(String? value) =>
      _validateAmount(value, 'expense');

  static String? recordDate(DateTime? value) {
    if (value == null) return 'Please select a record date.';
    return null;
  }

  static String? _validateAmount(String? value, String type) {
    final label = type == 'sales' ? 'sales' : 'expense';
    final displayLabel = type == 'sales' ? 'Sales' : 'Expense';
    final input = value?.trim() ?? '';
    if (input.isEmpty) return 'Please enter a $label amount.';
    final amount = double.tryParse(input);
    if (amount == null || !amount.isFinite) {
      return 'Please enter a valid $label amount.';
    }
    if (amount < 0) return '$displayLabel amount cannot be negative.';
    if (!RegExp(r'^\d+(?:\.\d{1,2})?$').hasMatch(input)) {
      return 'Please enter a valid $label amount.';
    }
    return null;
  }
}
