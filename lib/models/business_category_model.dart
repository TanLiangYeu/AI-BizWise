import 'package:cloud_firestore/cloud_firestore.dart';

enum BusinessCategoryType {
  sales,
  expense;

  String get label => this == sales ? 'Sales' : 'Expense';

  static BusinessCategoryType fromValue(Object? value) {
    return switch (value) {
      'sales' => BusinessCategoryType.sales,
      'expense' => BusinessCategoryType.expense,
      _ => throw const FormatException('Business category type is invalid.'),
    };
  }
}

class BusinessCategory {
  const BusinessCategory({
    required this.categoryId,
    required this.userId,
    required this.name,
    required this.type,
    this.createdAt,
    this.updatedAt,
  });

  final String categoryId;
  final String userId;
  final String name;
  final BusinessCategoryType type;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory BusinessCategory.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data();
    if (data == null) {
      throw const FormatException('Business category has no data.');
    }
    return BusinessCategory(
      categoryId: data['categoryId'] as String? ?? snapshot.id,
      userId: data['userId'] as String? ?? '',
      name: data['name'] as String? ?? '',
      type: BusinessCategoryType.fromValue(data['type']),
      createdAt: _dateTime(data['createdAt']),
      updatedAt: _dateTime(data['updatedAt']),
    );
  }

  static DateTime? _dateTime(Object? value) {
    return switch (value) {
      Timestamp timestamp => timestamp.toDate(),
      DateTime dateTime => dateTime,
      _ => null,
    };
  }
}
