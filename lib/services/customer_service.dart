import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/customer_model.dart';

class CustomerServiceException implements Exception {
  const CustomerServiceException(this.code);

  final String code;
}

class CustomerService {
  CustomerService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _customers =>
      _firestore.collection('customers');

  String get _currentUserId {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const CustomerServiceException('unauthenticated');
    return uid;
  }

  Stream<List<Customer>> watchCustomers() {
    final userId = _currentUserId;
    return _customers
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final customers = snapshot.docs
              .map(Customer.fromFirestore)
              .toList();
          customers.sort(
            (first, second) =>
                first.name.toLowerCase().compareTo(second.name.toLowerCase()),
          );
          return customers;
        });
  }

  Stream<Customer?> watchCustomer(String customerId) {
    final userId = _currentUserId;
    return _customers.doc(customerId).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final customer = Customer.fromFirestore(snapshot);
      return customer.userId == userId ? customer : null;
    });
  }

  Future<Customer?> getCustomer(String customerId) async {
    final userId = _currentUserId;
    try {
      final snapshot = await _customers.doc(customerId).get();
      if (!snapshot.exists) return null;
      final customer = Customer.fromFirestore(snapshot);
      return customer.userId == userId ? customer : null;
    } on FirebaseException catch (error) {
      _logFailure('load', error);
      throw CustomerServiceException(error.code);
    }
  }

  Future<String> addCustomer({
    required String name,
    required String phone,
    required String email,
    required String address,
  }) async {
    final userId = _currentUserId;
    final document = _customers.doc();
    final customer = Customer(
      customerId: document.id,
      userId: userId,
      name: name.trim(),
      phone: phone.trim(),
      email: email.trim(),
      address: address.trim(),
    );

    try {
      await document.set(customer.toFirestore());
      return document.id;
    } on FirebaseException catch (error) {
      _logFailure('create', error);
      throw CustomerServiceException(error.code);
    }
  }

  Future<void> updateCustomer({
    required String customerId,
    required String name,
    required String phone,
    required String email,
    required String address,
  }) async {
    final userId = _currentUserId;
    try {
      final document = _customers.doc(customerId);
      final existing = await document.get();
      if (!existing.exists ||
          existing.data()?['userId'] != userId ||
          existing.data()?['customerId'] != customerId) {
        throw const CustomerServiceException('not-found');
      }
      await document.update({
        'name': name.trim(),
        'phone': phone.trim(),
        'email': email.trim(),
        'address': address.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on CustomerServiceException {
      rethrow;
    } on FirebaseException catch (error) {
      _logFailure('update', error);
      throw CustomerServiceException(error.code);
    }
  }

  Future<void> deleteCustomer(String customerId) async {
    final userId = _currentUserId;
    try {
      final document = _customers.doc(customerId);
      final existing = await document.get();
      if (!existing.exists ||
          existing.data()?['userId'] != userId ||
          existing.data()?['customerId'] != customerId) {
        throw const CustomerServiceException('not-found');
      }
      await document.delete();
    } on CustomerServiceException {
      rethrow;
    } on FirebaseException catch (error) {
      _logFailure('delete', error);
      throw CustomerServiceException(error.code);
    }
  }

  void _logFailure(String operation, FirebaseException error) {
    debugPrint('Customer $operation failed: ${error.code}');
  }
}
