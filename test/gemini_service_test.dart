import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/services/gemini_service.dart';

void main() {
  group('GeminiService.parseGeneratedInsight', () {
    final formats = {
      'plain headings': '''
Key Insight:
Test key insight.

Sales Insight:
Test sales insight.

Expense Insight:
Test expense insight.

Profit Insight:
Test profit insight.

Recommendation:
Test recommendation.
''',
      'bold headings with inline content': '''
**Key Insight** Test key insight.

**Sales Insight** Test sales insight.

**Expense Insight** Test expense insight.

**Profit Insight** Test profit insight.

**Recommendation** Test recommendation.
''',
      'bold headings with colon inside formatting': '''
**Key Insight:** Test key insight.

**Sales Insight:** Test sales insight.

**Expense Insight:** Test expense insight.

**Profit Insight:** Test profit insight.

**Recommendation:** Test recommendation.
''',
    };

    for (final entry in formats.entries) {
      test('separates all sections from ${entry.key}', () {
        final insight = GeminiService.parseGeneratedInsight(entry.value);

        expect(insight.keyInsight, 'Test key insight.');
        expect(insight.salesInsight, 'Test sales insight.');
        expect(insight.expenseInsight, 'Test expense insight.');
        expect(insight.profitInsight, 'Test profit insight.');
        expect(insight.recommendation, 'Test recommendation.');
      });
    }

    test('rejects responses with missing sections', () {
      expect(
        () =>
            GeminiService.parseGeneratedInsight('Key Insight: only one field'),
        throwsA(isA<GeminiServiceException>()),
      );
    });

    test('supports multiple bold sections on the same line', () {
      final insight = GeminiService.parseGeneratedInsight(
        '**Key Insight** Key content. **Sales Insight:** Sales content. '
        '**Expense Insight** Expense content. **Profit Insight:** Profit content. '
        '**Recommendation** Recommendation content.',
      );

      expect(insight.keyInsight, 'Key content.');
      expect(insight.salesInsight, 'Sales content.');
      expect(insight.expenseInsight, 'Expense content.');
      expect(insight.profitInsight, 'Profit content.');
      expect(insight.recommendation, 'Recommendation content.');
    });
  });

  group('GeminiService.transcribeMeetingMedia validation', () {
    final service = GeminiService();

    test('rejects video MIME types before making an AI request', () async {
      await expectLater(
        service.transcribeMeetingMedia(
          mediaBytes: Uint8List.fromList([1]),
          mimeType: 'video/mp4',
        ),
        throwsA(
          isA<GeminiServiceException>().having(
            (error) => error.message,
            'message',
            'Please select an audio file. '
                'Supported formats: MP3, M4A, WAV, AAC, and FLAC.',
          ),
        ),
      );
    });

    test(
      'rejects audio larger than 10 MB before making an AI request',
      () async {
        await expectLater(
          service.transcribeMeetingMedia(
            mediaBytes: Uint8List(GeminiService.maxMeetingMediaBytes + 1),
            mimeType: 'audio/mp3',
          ),
          throwsA(
            isA<GeminiServiceException>().having(
              (error) => error.message,
              'message',
              'Audio file size must not exceed 10 MB.',
            ),
          ),
        );
      },
    );
  });
}
