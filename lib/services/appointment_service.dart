import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/appointment_model.dart';

class AppointmentServiceException implements Exception {
  const AppointmentServiceException(this.code);

  final String code;
}

class AppointmentService {
  AppointmentService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _appointments =>
      _firestore.collection('appointments');

  String get _currentUserId {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const AppointmentServiceException('unauthenticated');
    }
    return uid;
  }

  Stream<List<Appointment>> watchAppointments({String? customerId}) {
    final userId = _auth.currentUser?.uid;
    if (userId == null) {
      return Stream.error(const AppointmentServiceException('unauthenticated'));
    }
    var query = _appointments.where('userId', isEqualTo: userId);
    if (customerId != null) {
      query = query.where('customerId', isEqualTo: customerId);
    }
    return query.snapshots().map((snapshot) {
      final appointments = snapshot.docs
          .map(Appointment.fromFirestore)
          .toList();
      appointments.sort(
        (a, b) => customerId == null
            ? a.scheduledAt.compareTo(b.scheduledAt)
            : b.scheduledAt.compareTo(a.scheduledAt),
      );
      return appointments;
    });
  }

  Stream<Appointment?> watchAppointment(String appointmentId) {
    final userId = _currentUserId;
    return _appointments.doc(appointmentId).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final appointment = Appointment.fromFirestore(snapshot);
      return appointment.userId == userId ? appointment : null;
    });
  }

  Future<Appointment?> findConflict(DateTime start, {String? editingId}) async {
    final owner = _currentUserId;
    if (EffectiveStatus.calculate(
          AppointmentStatus.scheduled,
          start,
          DateTime.now(),
        ) !=
        EffectiveStatus.scheduled) {
      return null;
    }
    // Both write paths store local midnight separately from the clock time.
    final day = DateTime(start.year, start.month, start.day);
    final result = await _appointments
        .where('userId', isEqualTo: owner)
        .where('date', isEqualTo: Timestamp.fromDate(day))
        .get(const GetOptions(source: Source.server));
    return result.docs
        .map(Appointment.fromFirestore)
        .where((item) => item.conflictsWith(start, owner, editingId))
        .firstOrNull;
  }

  Future<String> createAppointment({
    required String customerId,
    required DateTime date,
    required String time,
    required String location,
    AppointmentStatus status = AppointmentStatus.scheduled,
  }) async {
    final userId = _currentUserId;
    await _requireOwnedCustomer(customerId, userId);

    final document = _appointments.doc();
    try {
      await document.set({
        'appointmentId': document.id,
        'userId': userId,
        'customerId': customerId,
        'date': Timestamp.fromDate(DateTime(date.year, date.month, date.day)),
        'time': time,
        'location': location.trim(),
        'status': status.name,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return document.id;
    } on FirebaseException catch (error) {
      _logFailure('create', error);
      throw AppointmentServiceException(error.code);
    }
  }

  Future<void> updateAppointment({
    required String appointmentId,
    required String customerId,
    required DateTime date,
    required String time,
    required String location,
    required AppointmentStatus status,
  }) async {
    final userId = _currentUserId;
    await _requireOwnedAppointment(appointmentId, userId);
    await _requireOwnedCustomer(customerId, userId);

    try {
      await _appointments.doc(appointmentId).update({
        'customerId': customerId,
        'date': Timestamp.fromDate(DateTime(date.year, date.month, date.day)),
        'time': time,
        'location': location.trim(),
        'status': status.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      _logFailure('update', error);
      throw AppointmentServiceException(error.code);
    }
  }

  Future<void> cancelAppointment(String appointmentId) =>
      _setStatus(appointmentId, AppointmentStatus.cancelled);
  Future<void> completeAppointment(String appointmentId) =>
      _setStatus(appointmentId, AppointmentStatus.completed);
  Future<void> _setStatus(
    String appointmentId,
    AppointmentStatus status,
  ) async {
    final userId = _currentUserId;
    await _requireOwnedAppointment(appointmentId, userId);
    try {
      await _appointments.doc(appointmentId).update({
        'status': status.name,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      _logFailure(status.name, error);
      throw AppointmentServiceException(error.code);
    }
  }

  Future<void> _requireOwnedAppointment(
    String appointmentId,
    String userId,
  ) async {
    try {
      final snapshot = await _appointments.doc(appointmentId).get();
      final data = snapshot.data();
      if (!snapshot.exists ||
          data?['appointmentId'] != appointmentId ||
          data?['userId'] != userId) {
        throw const AppointmentServiceException('not-found');
      }
    } on FirebaseException catch (error) {
      _logFailure('load', error);
      throw AppointmentServiceException(error.code);
    }
  }

  Future<void> _requireOwnedCustomer(String customerId, String userId) async {
    try {
      final snapshot = await _firestore
          .collection('customers')
          .doc(customerId)
          .get();
      final data = snapshot.data();
      if (!snapshot.exists ||
          data?['customerId'] != customerId ||
          data?['userId'] != userId) {
        throw const AppointmentServiceException('customer-not-found');
      }
    } on FirebaseException catch (error) {
      _logFailure('customer lookup', error);
      throw AppointmentServiceException(error.code);
    }
  }

  void _logFailure(String operation, FirebaseException error) {
    debugPrint('Appointment $operation failed: ${error.code}');
  }
}
