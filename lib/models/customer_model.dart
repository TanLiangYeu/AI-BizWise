import 'package:cloud_firestore/cloud_firestore.dart';

class Customer {
  const Customer({
    required this.customerId,
    required this.userId,
    required this.name,
    required this.phone,
    required this.email,
    required this.address,
    this.createdAt,
    this.updatedAt,
  });

  final String customerId;
  final String userId;
  final String name;
  final String phone;
  final String email;
  final String address;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory Customer.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? const <String, dynamic>{};
    return Customer(
      customerId: data['customerId'] as String? ?? snapshot.id,
      userId: data['userId'] as String? ?? '',
      name: data['name'] as String? ?? '',
      phone: data['phone'] as String? ?? '',
      email: data['email'] as String? ?? '',
      address: data['address'] as String? ?? '',
      createdAt: _dateTime(data['createdAt']),
      updatedAt: _dateTime(data['updatedAt']),
    );
  }

  Map<String, Object?> toFirestore() => {
    'customerId': customerId,
    'userId': userId,
    'name': name,
    'phone': phone,
    'email': email,
    'address': address,
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  };

  static DateTime? _dateTime(Object? value) {
    return switch (value) {
      Timestamp timestamp => timestamp.toDate(),
      DateTime dateTime => dateTime,
      _ => null,
    };
  }
}
