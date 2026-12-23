import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/utils/business_record_validators.dart';

void main() {
  group('BusinessRecordValidators', () {
    test('requires numeric sales and expense amounts', () {
      expect(
        BusinessRecordValidators.salesAmount(''),
        'Please enter a sales amount.',
      );
      expect(
        BusinessRecordValidators.salesAmount('abc'),
        'Please enter a valid sales amount.',
      );
      expect(
        BusinessRecordValidators.expenseAmount('1.2.3'),
        'Please enter a valid expense amount.',
      );
    });

    test('rejects negative amounts and allows zero', () {
      expect(
        BusinessRecordValidators.salesAmount('-100'),
        'Sales amount cannot be negative.',
      );
      expect(
        BusinessRecordValidators.expenseAmount('-0.50'),
        'Expense amount cannot be negative.',
      );
      expect(BusinessRecordValidators.salesAmount('0'), isNull);
      expect(BusinessRecordValidators.expenseAmount('0.00'), isNull);
    });

    test('accepts whole and decimal amounts with up to two decimal places', () {
      expect(BusinessRecordValidators.salesAmount('1500'), isNull);
      expect(BusinessRecordValidators.salesAmount('150.50'), isNull);
      expect(
        BusinessRecordValidators.expenseAmount('0.001'),
        'Please enter a valid expense amount.',
      );
    });

    test('requires a record date', () {
      expect(
        BusinessRecordValidators.recordDate(null),
        'Please select a record date.',
      );
      expect(
        BusinessRecordValidators.recordDate(DateTime(2026, 10, 15)),
        isNull,
      );
    });
  });
}
