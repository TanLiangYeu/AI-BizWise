import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/models/ai_meeting_summary_model.dart';
import 'package:fyp2/services/gemini_service.dart';

void main() {
  group('AiMeetingSummary.fromGeneratedText', () {
    test('parses all required sections and bullet points', () {
      final summary = AiMeetingSummary.fromGeneratedText('''
## Meeting Summary
Discussed the December promotion.

Key Discussion Points
- The promotion was discussed.

Decisions:
- Promotion starts on 1 December.

4. Action Items
- John: Prepare the poster.

Follow-up Items
- Check the advertising budget.
''');

      expect(summary.summary, 'Discussed the December promotion.');
      expect(summary.keyDiscussionPoints, ['The promotion was discussed.']);
      expect(summary.decisions, ['Promotion starts on 1 December.']);
      expect(summary.actionItems, ['John: Prepare the poster.']);
      expect(summary.followUpItems, ['Check the advertising budget.']);
    });

    test('rejects a response missing a required section', () {
      expect(
        () => AiMeetingSummary.fromGeneratedText('''
Meeting Summary
Discussed sales.
Decisions
No specific information was provided.
'''),
        throwsFormatException,
      );
    });
  });

  group('GeminiService.generateMeetingSummary input validation', () {
    final service = GeminiService();

    test('rejects empty notes before accessing the AI model', () async {
      await expectLater(
        service.generateMeetingSummary(meetingNotes: '  \n '),
        throwsA(
          isA<GeminiServiceException>().having(
            (error) => error.message,
            'message',
            'Please enter meeting notes before generating a summary.',
          ),
        ),
      );
    });

    test('rejects notes over the maximum length without truncating', () async {
      await expectLater(
        service.generateMeetingSummary(
          meetingNotes: 'a' * (GeminiService.maxMeetingNotesLength + 1),
        ),
        throwsA(isA<GeminiServiceException>()),
      );
    });
  });
}
