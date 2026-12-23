import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/gemini_service.dart';
import '../services/meeting_summary_service.dart';

String meetingSummaryErrorMessage(Object error) {
  if (error is GeminiServiceException) return error.message;
  if (error is MeetingSummaryServiceException) {
    return _messageForCode(error.code);
  }
  if (error is FirebaseException) return _messageForCode(error.code);
  return 'Unable to complete this meeting summary action. Check your connection and try again.';
}

String _messageForCode(String code) {
  return switch (code) {
    'unauthenticated' =>
      'Your session has expired. Sign in again to manage meeting summaries.',
    'permission-denied' =>
      'You do not have permission to access this meeting summary.',
    'unavailable' || 'network-request-failed' =>
      'The service is temporarily unavailable. Check your connection and try again.',
    'not-found' =>
      'This meeting summary could not be found. Refresh and try again.',
    'failed-precondition' =>
      'Meeting summary storage is not ready. Please try again later.',
    'deadline-exceeded' || 'cancelled' =>
      'The request did not finish. Check your connection and try again.',
    _ =>
      'Unable to complete this meeting summary action. Check your connection and try again.',
  };
}
