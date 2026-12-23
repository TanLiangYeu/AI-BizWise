import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

import '../models/ai_meeting_summary_model.dart';
import '../models/meeting_summary_model.dart';

class MeetingSummaryServiceException implements Exception {
  const MeetingSummaryServiceException(this.code);

  final String code;
}

class MeetingSummaryService {
  MeetingSummaryService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  CollectionReference<Map<String, dynamic>> get _summaries =>
      _firestore.collection('meetingSummaries');

  String get _currentUserId {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw const MeetingSummaryServiceException('unauthenticated');
    }
    return uid;
  }

  Stream<List<MeetingSummary>> watchMeetingSummaries() {
    final userId = _currentUserId;
    return _summaries.where('userId', isEqualTo: userId).snapshots().map((
      snapshot,
    ) {
      final summaries = snapshot.docs
          .map(MeetingSummary.fromFirestore)
          .toList();
      summaries.sort(
        (first, second) => second.meetingDate.compareTo(first.meetingDate),
      );
      return summaries;
    });
  }

  Stream<MeetingSummary?> watchMeetingSummary(String summaryId) {
    final userId = _currentUserId;
    return _summaries.doc(summaryId).snapshots().map((snapshot) {
      if (!snapshot.exists) return null;
      final summary = MeetingSummary.fromFirestore(snapshot);
      return summary.userId == userId ? summary : null;
    });
  }

  Future<String> createMeetingSummary({
    required String title,
    required DateTime meetingDate,
    required String meetingNotes,
    required AiMeetingSummary aiSummary,
    required MeetingSummaryInputMethod inputMethod,
  }) async {
    final userId = _currentUserId;
    final document = _summaries.doc();
    try {
      await document.set({
        ..._summaryFields(
          title: title,
          meetingDate: meetingDate,
          meetingNotes: meetingNotes,
          aiSummary: aiSummary,
          inputMethod: inputMethod,
        ),
        'summaryId': document.id,
        'userId': userId,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return document.id;
    } on FirebaseException catch (error) {
      _logFailure('create', error);
      throw MeetingSummaryServiceException(error.code);
    }
  }

  Future<void> updateMeetingSummary({
    required String summaryId,
    required String title,
    required DateTime meetingDate,
    required String meetingNotes,
    required AiMeetingSummary aiSummary,
    required MeetingSummaryInputMethod inputMethod,
  }) async {
    await _requireOwnedSummary(summaryId);
    try {
      await _summaries.doc(summaryId).update({
        ..._summaryFields(
          title: title,
          meetingDate: meetingDate,
          meetingNotes: meetingNotes,
          aiSummary: aiSummary,
          inputMethod: inputMethod,
        ),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException catch (error) {
      _logFailure('update', error);
      throw MeetingSummaryServiceException(error.code);
    }
  }

  Future<void> deleteMeetingSummary(String summaryId) async {
    await _requireOwnedSummary(summaryId);
    try {
      await _summaries.doc(summaryId).delete();
    } on FirebaseException catch (error) {
      _logFailure('delete', error);
      throw MeetingSummaryServiceException(error.code);
    }
  }

  Future<void> _requireOwnedSummary(String summaryId) async {
    final userId = _currentUserId;
    try {
      final snapshot = await _summaries.doc(summaryId).get();
      final data = snapshot.data();
      if (!snapshot.exists ||
          data?['summaryId'] != summaryId ||
          data?['userId'] != userId) {
        throw const MeetingSummaryServiceException('not-found');
      }
    } on FirebaseException catch (error) {
      _logFailure('read', error);
      throw MeetingSummaryServiceException(error.code);
    }
  }

  Map<String, Object> _summaryFields({
    required String title,
    required DateTime meetingDate,
    required String meetingNotes,
    required AiMeetingSummary aiSummary,
    required MeetingSummaryInputMethod inputMethod,
  }) {
    return {
      'title': title.trim(),
      'meetingDate': Timestamp.fromDate(
        DateTime(meetingDate.year, meetingDate.month, meetingDate.day),
      ),
      'meetingNotes': meetingNotes.trim(),
      'inputMethod': inputMethod.name,
      'summary': aiSummary.summary,
      'keyDiscussionPoints': aiSummary.keyDiscussionPoints,
      'decisions': aiSummary.decisions,
      'actionItems': aiSummary.actionItems,
      'followUpItems': aiSummary.followUpItems,
    };
  }

  void _logFailure(String operation, FirebaseException error) {
    debugPrint('Meeting summary $operation failed: ${error.code}');
  }
}
