import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import 'user_service.dart';

class RegistrationException implements Exception {
  const RegistrationException({required this.accountRemoved});

  final bool accountRemoved;
}

class AuthService {
  AuthService({FirebaseAuth? auth, UserService? userService})
    : _auth = auth ?? FirebaseAuth.instance,
      _userService = userService ?? UserService();

  final FirebaseAuth _auth;
  final UserService _userService;

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final credential = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw FirebaseAuthException(
        code: 'user-not-found',
        message: 'Firebase did not return the newly created account.',
      );
    }

    try {
      await _userService.createProfile(
        uid: user.uid,
        fullName: fullName.trim(),
        email: user.email ?? email.trim(),
      );
    } catch (error) {
      debugPrint('Could not create Firestore profile: $error');
      try {
        await user.delete();
        throw const RegistrationException(accountRemoved: true);
      } on RegistrationException {
        rethrow;
      } catch (cleanupError) {
        debugPrint('Could not remove incomplete auth account: $cleanupError');
        throw const RegistrationException(accountRemoved: false);
      }
    }
  }

  Future<void> signIn({required String email, required String password}) {
    return _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
  }

  Future<void> signOut() => _auth.signOut();
}
