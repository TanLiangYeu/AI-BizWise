import 'package:cloud_firestore/cloud_firestore.dart';

class BusinessRecord {
  const BusinessRecord({
    required this.businessRecordId,
    required this.userId,
    required this.recordDate,
    this.type,
    this.categoryId,
    this.categoryName,
    this.amount,
    this.note = '',
    this.legacySalesAmount,
    this.legacyExpenseAmount,
    this.createdAt,
    this.updatedAt,
  });

  final String businessRecordId;
  final String userId;
  final String? type;
  final String? categoryId;
  final String? categoryName;
  final double? amount;
  final DateTime recordDate;
  final String note;
  final double? legacySalesAmount;
  final double? legacyExpenseAmount;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isLegacy => type == null;

  double get salesValue =>
      isLegacy ? legacySalesAmount ?? 0 : type == 'sales' ? amount! : 0;

  double get expenseValue =>
      isLegacy ? legacyExpenseAmount ?? 0 : type == 'expense' ? amount! : 0;

  factory BusinessRecord.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data();
    if (data == null) {
      throw const FormatException('Business record has no data.');
    }
    final recordDate = _dateTime(data['recordDate'], 'recordDate')!;
    final type = data['type'];
    if (type == null) {
      return BusinessRecord(
        businessRecordId: data['businessRecordId'] as String? ?? snapshot.id,
        userId: data['userId'] as String? ?? '',
        recordDate: recordDate,
        legacySalesAmount: _amount(data['salesAmount'], 'salesAmount'),
        legacyExpenseAmount: _amount(data['expenseAmount'], 'expenseAmount'),
        createdAt: _dateTime(data['createdAt'], 'createdAt', required: false),
        updatedAt: _dateTime(data['updatedAt'], 'updatedAt', required: false),
      );
    }
    if (type != 'sales' && type != 'expense') {
      throw const FormatException('Business record type is invalid.');
    }
    return BusinessRecord(
      businessRecordId: data['businessRecordId'] as String? ?? snapshot.id,
      userId: data['userId'] as String? ?? '',
      type: type as String,
      categoryId: data['categoryId'] as String?,
      categoryName: data['categoryName'] as String?,
      amount: _amount(data['amount'], 'amount'),
      recordDate: recordDate,
      note: data['note'] as String? ?? '',
      createdAt: _dateTime(data['createdAt'], 'createdAt', required: false),
      updatedAt: _dateTime(data['updatedAt'], 'updatedAt', required: false),
    );
  }

  static double _amount(Object? value, String field) {
    if (value is num && value.isFinite && value >= 0) {
      return value.toDouble();
    }
    throw FormatException('Business record $field must be a valid amount.');
  }

  static DateTime? _dateTime(
    Object? value,
    String field, {
    bool required = true,
  }) {
    final date = switch (value) {
      Timestamp timestamp => timestamp.toDate(),
      DateTime dateTime => dateTime,
      _ => null,
    };
    if (date == null && required) {
      throw FormatException('Business record $field must be a date.');
    }
    return date;
  }
}
