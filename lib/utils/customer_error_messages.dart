import 'package:firebase_auth/firebase_auth.dart';

import '../services/customer_service.dart';

String customerErrorMessage(Object error) {
  if (error is CustomerServiceException) {
    return _messageForCode(error.code);
  }
  if (error is FirebaseException) {
    return _messageForCode(error.code);
  }
  if (error is FirebaseAuthException) {
    return _messageForCode(error.code);
  }
  return 'We could not complete that customer action. Please try again.';
}

String _messageForCode(String code) {
  return switch (code) {
    'unauthenticated' =>
      'Your session has expired. Sign in again to manage customers.',
    'permission-denied' =>
      'You do not have permission to access this customer information.',
    'unavailable' || 'network-request-failed' =>
      'The service is temporarily unavailable. Check your connection and try again.',
    'not-found' => 'This customer could not be found. Refresh the list and try again.',
    'failed-precondition' =>
      'The customer data service is not ready. Please try again later.',
    'deadline-exceeded' || 'cancelled' =>
      'The request did not finish. Check your connection and try again.',
    _ => 'We could not complete that customer action. Please try again.',
  };
}
