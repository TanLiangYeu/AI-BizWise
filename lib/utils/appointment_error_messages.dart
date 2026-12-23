import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/appointment_service.dart';

String appointmentErrorMessage(Object error) {
  if (error is AppointmentServiceException) {
    return _messageForCode(error.code);
  }
  if (error is FirebaseException) {
    return _messageForCode(error.code);
  }
  return 'Unable to complete this appointment action. Check your connection and try again.';
}

String _messageForCode(String code) {
  return switch (code) {
    'unauthenticated' =>
      'Your session has expired. Sign in again to manage appointments.',
    'permission-denied' =>
      'You do not have permission to access this appointment.',
    'unavailable' || 'network-request-failed' =>
      'The service is temporarily unavailable. Check your connection and try again.',
    'not-found' => 'This appointment could not be found. Refresh and try again.',
    'customer-not-found' =>
      'The selected customer is no longer available. Choose another customer.',
    'failed-precondition' =>
      'Appointment storage is not ready. Please try again later.',
    'deadline-exceeded' || 'cancelled' =>
      'The request did not finish. Check your connection and try again.',
    _ => 'Unable to complete this appointment action. Check your connection and try again.',
  };
}
