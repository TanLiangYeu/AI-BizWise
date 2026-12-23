import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/models/meeting_media_file.dart';

void main() {
  group('MeetingMediaFile', () {
    test('maps supported audio file extensions to MIME types', () {
      expect(
        MeetingMediaFile.fromFileName('meeting.MP3')?.mimeType,
        'audio/mp3',
      );
      expect(
        MeetingMediaFile.fromFileName('meeting.m4a')?.mimeType,
        'audio/m4a',
      );
      expect(
        MeetingMediaFile.fromFileName('meeting.wav')?.mimeType,
        'audio/wav',
      );
      expect(
        MeetingMediaFile.fromFileName('meeting.aac')?.mimeType,
        'audio/aac',
      );
      expect(
        MeetingMediaFile.fromFileName('meeting.flac')?.mimeType,
        'audio/flac',
      );
      expect(
        MeetingMediaFile.fromFileName('meeting.wav')?.kind,
        MeetingMediaKind.audio,
      );
    });

    test('rejects video, unsupported extensions, and missing extensions', () {
      for (final fileName in [
        'meeting.mp4',
        'meeting.mov',
        'meeting.avi',
        'meeting.mkv',
        'meeting.mpeg',
        'meeting.webm',
        'meeting.wmv',
        'meeting.3gp',
      ]) {
        expect(
          MeetingMediaFile.fromFileName(fileName),
          isNull,
          reason: fileName,
        );
      }
      expect(MeetingMediaFile.fromFileName('meeting.txt'), isNull);
      expect(MeetingMediaFile.fromFileName('meeting'), isNull);
      expect(MeetingMediaFile.fromFileName('meeting.'), isNull);
    });

    test('keeps inline media below Firebase AI Logic request limit', () {
      expect(MeetingMediaFile.maxBytes, 10 * 1024 * 1024);
    });
  });
}
