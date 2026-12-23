import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/business_category_service.dart';
import '../services/business_record_service.dart';

String businessRecordErrorMessage(Object error) {
  if (error is FormatException) {
    return 'Some stored business data is invalid and could not be loaded.';
  }
  if (error is BusinessCategoryServiceException) {
    return _categoryMessageForCode(error.code);
  }
  if (error is BusinessRecordServiceException) {
    return _messageForCode(error.code);
  }
  if (error is FirebaseException) {
    return _messageForCode(error.code);
  }
  return 'Unable to complete this business record action. Check your connection and try again.';
}

String _messageForCode(String code) {
  return switch (code) {
    'unauthenticated' =>
      'Your session has expired. Sign in again to manage business records.',
    'permission-denied' =>
      'You do not have permission to access this business record.',
    'unavailable' || 'network-request-failed' =>
      'The service is temporarily unavailable. Check your connection and try again.',
    'not-found' =>
      'This business record could not be found. Refresh and try again.',
    'category-not-found' =>
      'The selected category could not be found. Choose a valid category.',
    'category-type-mismatch' =>
      'Choose a category that matches this record type.',
    'legacy-record' =>
      'This older record cannot be edited until it is manually categorized.',
    'invalid-type' => 'Select a valid record type.',
    'invalid-amount' => 'Enter a valid non-negative amount.',
    'failed-precondition' =>
      'Business record storage is not ready. Please try again later.',
    'deadline-exceeded' || 'cancelled' =>
      'The request did not finish. Check your connection and try again.',
    _ =>
      'Unable to complete this business record action. Check your connection and try again.',
  };
}

String _categoryMessageForCode(String code) {
  return switch (code) {
    'unauthenticated' =>
      'Your session has expired. Sign in again to manage categories.',
    'permission-denied' =>
      'You do not have permission to manage this category.',
    'category-in-use' =>
      'This category is currently used by existing business records and cannot be deleted.',
    'duplicate-category' =>
      'A category with this name already exists for this type.',
    'invalid-category-name' => 'Enter a category name of 1 to 80 characters.',
    'not-found' => 'This category could not be found. Refresh and try again.',
    'unavailable' || 'network-request-failed' =>
      'The service is temporarily unavailable. Check your connection and try again.',
    _ =>
      'Unable to complete this category action. Check your connection and try again.',
  };
}
