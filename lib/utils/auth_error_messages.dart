import 'package:firebase_auth/firebase_auth.dart';

import '../services/auth_service.dart';

String authErrorMessage(Object error) {
  if (error is FirebaseAuthException) {
    return switch (error.code) {
      'invalid-email' => 'Enter a valid email address.',
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' => 'Email or password is incorrect.',
      'email-already-in-use' => 'An account already exists for this email.',
      'weak-password' =>
        'Choose a stronger password with at least 6 characters.',
      'network-request-failed' =>
        'Unable to connect. Check your internet connection and try again.',
      'unauthorized-domain' =>
        'This website is not authorized for Firebase sign-in. Add its domain in Firebase Authentication settings.',
      'app-not-authorized' =>
        'This app is not authorized to use Firebase Authentication. Check its Firebase configuration.',
      'configuration-not-found' =>
        'Firebase Authentication is not configured for this project. Check the Email/Password sign-in provider.',
      'web-storage-unsupported' =>
        'This browser is blocking storage required for sign-in. Enable cookies/site data and try again.',
      'quota-exceeded' =>
        'Account creation is temporarily unavailable because a service limit was reached. Please try again later.',
      'internal-error' =>
        'Firebase could not complete account creation. Check the browser console for details, then try again.',
      'too-many-requests' =>
        'Too many attempts. Please wait a while and try again.',
      'operation-not-allowed' =>
        'Email and password sign-in is not enabled for this Firebase project.',
      _ => 'We could not complete your request. Please try again.',
    };
  }
  if (error is RegistrationException) {
    return error.accountRemoved
        ? 'Your profile could not be saved, so the new account was removed. Please try again.'
        : 'Your account was created, but its profile could not be saved or cleaned up. Contact support before trying to register again.';
  }
  return 'Something went wrong. Please try again.';
}
