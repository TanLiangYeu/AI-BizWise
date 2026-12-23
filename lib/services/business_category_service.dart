import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/business_category_model.dart';

class BusinessCategoryServiceException implements Exception {
  const BusinessCategoryServiceException(this.code);

  final String code;
}

class BusinessCategoryService {
  BusinessCategoryService({
    FirebaseFirestore? firestore,
    FirebaseAuth? auth,
  }) : _firestore = firestore ?? FirebaseFirestore.instance,
       _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _categories =>
      _firestore.collection('businessCategories');

  String get _currentUserId {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      throw const BusinessCategoryServiceException('unauthenticated');
    }
    return userId;
  }

  Stream<List<BusinessCategory>> watchCategories() {
    final userId = _currentUserId;
    return _categories
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final categories = snapshot.docs
              .map(BusinessCategory.fromFirestore)
              .toList();
          categories.sort((first, second) {
            final byType = first.type.index.compareTo(second.type.index);
            return byType != 0
                ? byType
                : first.name.toLowerCase().compareTo(
                    second.name.toLowerCase(),
                  );
          });
          return categories;
        });
  }

  Future<List<BusinessCategory>> getCategories({
    BusinessCategoryType? type,
  }) async {
    final userId = _currentUserId;
    try {
      var query = _categories.where('userId', isEqualTo: userId);
      final snapshot = await query.get();
      return snapshot.docs
          .map(BusinessCategory.fromFirestore)
          .where((category) => type == null || category.type == type)
          .toList()
        ..sort(
          (first, second) =>
              first.name.toLowerCase().compareTo(second.name.toLowerCase()),
        );
    } on FirebaseException catch (error) {
      _logFailure('read', error);
      throw BusinessCategoryServiceException(error.code);
    }
  }

  Future<String> createCategory({
    required String name,
    required BusinessCategoryType type,
  }) async {
    final userId = _currentUserId;
    final trimmedName = name.trim();
    if (trimmedName.isEmpty || trimmedName.length > 80) {
      throw const BusinessCategoryServiceException('invalid-category-name');
    }
    try {
      await _ensureNameAvailable(trimmedName, type, userId);
      final document = _categories.doc();
      await document.set({
        'categoryId': document.id,
        'userId': userId,
        'name': trimmedName,
        'type': type.name,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return document.id;
    } on BusinessCategoryServiceException {
      rethrow;
    } on FirebaseException catch (error) {
      _logFailure('create', error);
      throw BusinessCategoryServiceException(error.code);
    }
  }

  Future<void> updateCategory({
    required String categoryId,
    required String name,
  }) async {
    final userId = _currentUserId;
    final trimmedName = name.trim();
    if (trimmedName.isEmpty || trimmedName.length > 80) {
      throw const BusinessCategoryServiceException('invalid-category-name');
    }
    try {
      final document = _categories.doc(categoryId);
      final snapshot = await document.get();
      if (!snapshot.exists || snapshot.data()?['userId'] != userId) {
        throw const BusinessCategoryServiceException('not-found');
      }
      final category = BusinessCategory.fromFirestore(snapshot);
      await _ensureNameAvailable(
        trimmedName,
        category.type,
        userId,
        excludingCategoryId: categoryId,
      );
      await document.update({
        'name': trimmedName,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on BusinessCategoryServiceException {
      rethrow;
    } on FirebaseException catch (error) {
      _logFailure('update', error);
      throw BusinessCategoryServiceException(error.code);
    }
  }

  Future<void> deleteCategory(String categoryId) async {
    final userId = _currentUserId;
    try {
      final document = _categories.doc(categoryId);
      final snapshot = await document.get();
      if (!snapshot.exists || snapshot.data()?['userId'] != userId) {
        throw const BusinessCategoryServiceException('not-found');
      }
      final referenced = await _firestore
          .collection('businessRecords')
          .where('userId', isEqualTo: userId)
          .get();
      if (referenced.docs.any(
        (record) => record.data()['categoryId'] == categoryId,
      )) {
        throw const BusinessCategoryServiceException('category-in-use');
      }
      await document.delete();
    } on BusinessCategoryServiceException {
      rethrow;
    } on FirebaseException catch (error) {
      _logFailure('delete', error);
      throw BusinessCategoryServiceException(error.code);
    }
  }

  Future<BusinessCategory> requireOwnedCategory({
    required String categoryId,
    required BusinessCategoryType type,
  }) async {
    final userId = _currentUserId;
    try {
      final snapshot = await _categories.doc(categoryId).get();
      if (!snapshot.exists || snapshot.data()?['userId'] != userId) {
        throw const BusinessCategoryServiceException('category-not-found');
      }
      final category = BusinessCategory.fromFirestore(snapshot);
      if (category.type != type) {
        throw const BusinessCategoryServiceException('category-type-mismatch');
      }
      return category;
    } on BusinessCategoryServiceException {
      rethrow;
    } on FirebaseException catch (error) {
      _logFailure('read', error);
      throw BusinessCategoryServiceException(error.code);
    }
  }

  Future<void> _ensureNameAvailable(
    String name,
    BusinessCategoryType type,
    String userId, {
    String? excludingCategoryId,
  }) async {
    final snapshot = await _categories
        .where('userId', isEqualTo: userId)
        .get();
    final normalizedName = name.toLowerCase();
    final duplicate = snapshot.docs.any((document) {
      if (document.id == excludingCategoryId) return false;
      final data = document.data();
      final existingName = data['name'];
      return data['type'] == type.name &&
          existingName is String &&
          existingName.trim().toLowerCase() == normalizedName;
    });
    if (duplicate) {
      throw const BusinessCategoryServiceException('duplicate-category');
    }
  }

  void _logFailure(String operation, FirebaseException error) {
    debugPrint('Business category $operation failed: ${error.code}');
  }
}
