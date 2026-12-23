import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';

class UserService {
  UserService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  Future<void> createProfile({
    required String uid,
    required String fullName,
    required String email,
  }) {
    final now = FieldValue.serverTimestamp();
    return _firestore.collection('users').doc(uid).set({
      'uid': uid,
      'fullName': fullName,
      'email': email,
      'role': 'businessUser',
      'createdAt': now,
      'updatedAt': now,
    });
  }

  Stream<UserModel?> watchProfile(String uid) {
    return _firestore
        .collection('users')
        .doc(uid)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.exists ? UserModel.fromFirestore(snapshot) : null,
        );
  }
}
