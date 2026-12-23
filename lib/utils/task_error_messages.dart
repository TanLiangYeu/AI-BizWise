import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/task_service.dart';

String taskErrorMessage(Object error) {
  if (error is TaskServiceException) {
    return _messageForCode(error.code);
  }
  if (error is FirebaseException) {
    return _messageForCode(error.code);
  }
  return 'Unable to complete this task action. Check your connection and try again.';
}

String _messageForCode(String code) {
  return switch (code) {
    'unauthenticated' =>
      'Your session has expired. Sign in again to manage tasks.',
    'permission-denied' =>
      'You do not have permission to access this task.',
    'unavailable' || 'network-request-failed' =>
      'The service is temporarily unavailable. Check your connection and try again.',
    'not-found' => 'This task could not be found. Refresh and try again.',
    'failed-precondition' =>
      'Task storage is not ready. Please try again later.',
    'deadline-exceeded' || 'cancelled' =>
      'The request did not finish. Check your connection and try again.',
    _ => 'Unable to complete this task action. Check your connection and try again.',
  };
}
