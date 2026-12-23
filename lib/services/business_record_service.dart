import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/business_category_model.dart';
import '../models/business_record_model.dart';
import 'business_category_service.dart';

class BusinessRecordServiceException implements Exception {
  const BusinessRecordServiceException(this.code);

  final String code;
}

class BusinessRecordService {
  BusinessRecordService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _records =>
      _firestore.collection('businessRecords');

  String get _currentUserId {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const BusinessRecordServiceException('unauthenticated');
    }
    return uid;
  }

  Stream<List<BusinessRecord>> watchRecords() {
    final userId = _currentUserId;
    return _records.where('userId', isEqualTo: userId).snapshots().map((
      snapshot,
    ) {
      final records = snapshot.docs.map(BusinessRecord.fromFirestore).toList();
      records.sort(
        (first, second) => second.recordDate.compareTo(first.recordDate),
      );
      return records;
    });
  }

  Stream<BusinessRecord?> watchRecord(String businessRecordId) {
    final userId = _currentUserId;
    return _records.doc(businessRecordId).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final record = BusinessRecord.fromFirestore(snapshot);
      return record.userId == userId ? record : null;
    });
  }

  Future<BusinessRecord?> getRecord(String businessRecordId) async {
    final userId = _currentUserId;
    try {
      final snapshot = await _records.doc(businessRecordId).get();
      if (!snapshot.exists) return null;
      final record = BusinessRecord.fromFirestore(snapshot);
      return record.userId == userId ? record : null;
    } on FirebaseException catch (error) {
      _logFailure('read', error);
      throw BusinessRecordServiceException(error.code);
    }
  }

  Future<String> createRecord({
    required String type,
    required String categoryId,
    required double amount,
    required DateTime recordDate,
    String note = '',
  }) async {
    final userId = _currentUserId;
    final categoryType = _categoryType(type);
    _validateAmount(amount);
    final category = await BusinessCategoryService(
      firestore: _firestore,
      auth: _auth,
    ).requireOwnedCategory(categoryId: categoryId, type: categoryType);
    final document = _records.doc();
    try {
      await document.set({
        'businessRecordId': document.id,
        'userId': userId,
        'type': type,
        'categoryId': category.categoryId,
        'categoryName': category.name,
        'amount': amount,
        'recordDate': Timestamp.fromDate(
          DateTime(recordDate.year, recordDate.month, recordDate.day),
        ),
        'note': note.trim(),
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return document.id;
    } on FirebaseException catch (error) {
      _logFailure('create', error);
      throw BusinessRecordServiceException(error.code);
    }
  }

  Future<void> updateRecord({
    required String businessRecordId,
    required String categoryId,
    required double amount,
    required DateTime recordDate,
    required String note,
  }) async {
    final userId = _currentUserId;
    final existing = await _requireOwnedRecord(businessRecordId, userId);
    if (existing.isLegacy) {
      throw const BusinessRecordServiceException('legacy-record');
    }
    _validateAmount(amount);
    final category =
        await BusinessCategoryService(
          firestore: _firestore,
          auth: _auth,
        ).requireOwnedCategory(
          categoryId: categoryId,
          type: BusinessCategoryType.fromValue(existing.type),
        );
    try {
      await _records.doc(businessRecordId).update({
        'categoryId': category.categoryId,
        'categoryName': category.name,
        'amount': amount,
        'recordDate': Timestamp.fromDate(
          DateTime(recordDate.year, recordDate.month, recordDate.day),
        ),
        'note': note.trim(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      _logFailure('update', error);
      throw BusinessRecordServiceException(error.code);
    }
  }

  Future<void> deleteRecord(String businessRecordId) async {
    final userId = _currentUserId;
    await _requireOwnedRecord(businessRecordId, userId);
    try {
      await _records.doc(businessRecordId).delete();
    } on FirebaseException catch (error) {
      _logFailure('delete', error);
      throw BusinessRecordServiceException(error.code);
    }
  }

  Future<BusinessRecord> _requireOwnedRecord(
    String businessRecordId,
    String userId,
  ) async {
    try {
      final snapshot = await _records.doc(businessRecordId).get();
      if (!snapshot.exists) {
        throw const BusinessRecordServiceException('not-found');
      }
      final record = BusinessRecord.fromFirestore(snapshot);
      if (record.businessRecordId != businessRecordId ||
          record.userId != userId) {
        throw const BusinessRecordServiceException('not-found');
      }
      return record;
    } on BusinessRecordServiceException {
      rethrow;
    } on FirebaseException catch (error) {
      _logFailure('read', error);
      throw BusinessRecordServiceException(error.code);
    }
  }

  BusinessCategoryType _categoryType(String value) {
    if (value == 'sales' || value == 'expense') {
      return BusinessCategoryType.fromValue(value);
    }
    throw const BusinessRecordServiceException('invalid-type');
  }

  void _validateAmount(double amount) {
    if (!amount.isFinite || amount < 0) {
      throw const BusinessRecordServiceException('invalid-amount');
    }
  }

  void _logFailure(String operation, FirebaseException error) {
    debugPrint('Business record $operation failed: ${error.code}');
  }
}
