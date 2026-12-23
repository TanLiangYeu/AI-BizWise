import 'package:cloud_firestore/cloud_firestore.dart';

import 'ai_meeting_summary_model.dart';

enum MeetingSummaryInputMethod {
  text('Typed notes'),
  voice('Voice dictation'),
  audio('Audio recording'),
  video('Video recording');

  const MeetingSummaryInputMethod(this.label);

  final String label;
}

class MeetingSummary {
  const MeetingSummary({
    required this.summaryId,
    required this.userId,
    required this.title,
    required this.meetingDate,
    required this.meetingNotes,
    required this.aiSummary,
    this.inputMethod = MeetingSummaryInputMethod.text,
    this.createdAt,
    this.updatedAt,
  });

  final String summaryId;
  final String userId;
  final String title;
  final DateTime meetingDate;
  final String meetingNotes;
  final AiMeetingSummary aiSummary;
  final MeetingSummaryInputMethod inputMethod;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory MeetingSummary.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? const <String, dynamic>{};
    return MeetingSummary(
      summaryId: data['summaryId'] as String? ?? snapshot.id,
      userId: data['userId'] as String? ?? '',
      title: data['title'] as String? ?? '',
      meetingDate:
          _asDateTime(data['meetingDate']) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      meetingNotes: data['meetingNotes'] as String? ?? '',
      inputMethod: _asInputMethod(data['inputMethod']),
      aiSummary: AiMeetingSummary(
        summary: data['summary'] as String? ?? '',
        keyDiscussionPoints: _asStringList(data['keyDiscussionPoints']),
        decisions: _asStringList(data['decisions']),
        actionItems: _asStringList(data['actionItems']),
        followUpItems: _asStringList(data['followUpItems']),
      ),
      createdAt: _asDateTime(data['createdAt']),
      updatedAt: _asDateTime(data['updatedAt']),
    );
  }

  static List<String> _asStringList(Object? value) {
    if (value is! List) return const [];
    return value.whereType<String>().toList(growable: false);
  }

  static DateTime? _asDateTime(Object? value) {
    return switch (value) {
      Timestamp timestamp => timestamp.toDate(),
      DateTime dateTime => dateTime,
      _ => null,
    };
  }

  static MeetingSummaryInputMethod _asInputMethod(Object? value) {
    return MeetingSummaryInputMethod.values.firstWhere(
      (method) => method.name == value,
      orElse: () => MeetingSummaryInputMethod.text,
    );
  }
}
