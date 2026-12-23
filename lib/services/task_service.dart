import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/task_model.dart';

class TaskServiceException implements Exception {
  const TaskServiceException(this.code);

  final String code;
}

class TaskService {
  TaskService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _tasks =>
      _firestore.collection('tasks');

  String get _currentUserId {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const TaskServiceException('unauthenticated');
    return uid;
  }

  Stream<List<BusinessTask>> watchTasks() {
    final userId = _currentUserId;
    return _tasks.where('userId', isEqualTo: userId).snapshots().map((
      snapshot,
    ) {
      final tasks = snapshot.docs.map(BusinessTask.fromFirestore).toList();
      tasks.sort(BusinessTask.compareDueDate);
      return tasks;
    });
  }

  Stream<BusinessTask?> watchTask(String taskId) {
    final userId = _currentUserId;
    return _tasks.doc(taskId).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final task = BusinessTask.fromFirestore(snapshot);
      return task.userId == userId ? task : null;
    });
  }

  Future<BusinessTask?> getTask(String taskId) async {
    final userId = _currentUserId;
    try {
      final snapshot = await _tasks.doc(taskId).get();
      if (!snapshot.exists) return null;
      final task = BusinessTask.fromFirestore(snapshot);
      return task.userId == userId ? task : null;
    } on FirebaseException catch (error) {
      _logFailure('read', error);
      throw TaskServiceException(error.code);
    }
  }

  Future<String> createTask({
    required String title,
    required String description,
    required DateTime dueDate,
    required TaskPriority priority,
    bool completionStatus = false,
    String? actionId,
  }) async {
    final userId = _currentUserId;
    final document = _tasks.doc(actionId);
    try {
      final data = <String, dynamic>{
        'taskId': document.id,
        'userId': userId,
        'title': title.trim(),
        'description': description.trim(),
        'dueDate': Timestamp.fromDate(
          DateTime(dueDate.year, dueDate.month, dueDate.day),
        ),
        'priority': priority.label,
        'completionStatus': completionStatus,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      };
      // Rules deny reads of absent tasks. A deterministic document ID
      // and immutable createdAt reject competing creates as invalid updates.
      await document.set(data);
      return document.id;
    } on FirebaseException catch (error) {
      if (actionId != null && error.code == 'permission-denied') {
        final existing = await _tasks
            .where('userId', isEqualTo: userId)
            .where('taskId', isEqualTo: actionId)
            .limit(1)
            .get();
        if (existing.docs.isNotEmpty) {
          throw const TaskServiceException('already-exists');
        }
      }
      _logFailure('create', error);
      throw TaskServiceException(error.code);
    }
  }

  Future<void> updateTask({
    required String taskId,
    required String title,
    required String description,
    required DateTime dueDate,
    required TaskPriority priority,
    required bool completionStatus,
  }) async {
    await _requireOwnedTask(taskId);
    try {
      await _tasks.doc(taskId).update({
        'title': title.trim(),
        'description': description.trim(),
        'dueDate': Timestamp.fromDate(
          DateTime(dueDate.year, dueDate.month, dueDate.day),
        ),
        'priority': priority.label,
        'completionStatus': completionStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      _logFailure('update', error);
      throw TaskServiceException(error.code);
    }
  }

  Future<void> updateCompletionStatus({
    required String taskId,
    required bool completionStatus,
  }) async {
    final data = await _requireOwnedTask(taskId);
    try {
      await _tasks.doc(taskId).update({
        if (!data.containsKey('priority'))
          'priority': TaskPriority.medium.label,
        'completionStatus': completionStatus,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      _logFailure('completion update', error);
      throw TaskServiceException(error.code);
    }
  }

  Future<void> deleteTask(String taskId) async {
    await _requireOwnedTask(taskId);
    try {
      await _tasks.doc(taskId).delete();
    } on FirebaseException catch (error) {
      _logFailure('delete', error);
      throw TaskServiceException(error.code);
    }
  }

  Future<Map<String, dynamic>> _requireOwnedTask(String taskId) async {
    final userId = _currentUserId;
    try {
      final snapshot = await _tasks.doc(taskId).get();
      final data = snapshot.data();
      if (!snapshot.exists ||
          data?['taskId'] != taskId ||
          data?['userId'] != userId) {
        throw const TaskServiceException('not-found');
      }
      return data!;
    } on FirebaseException catch (error) {
      _logFailure('read', error);
      throw TaskServiceException(error.code);
    }
  }

  void _logFailure(String operation, FirebaseException error) {
    debugPrint('Task $operation failed: ${error.code}');
  }
}
