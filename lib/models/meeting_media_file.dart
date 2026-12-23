enum MeetingMediaKind { audio }

class MeetingMediaFile {
  const MeetingMediaFile._({required this.mimeType, required this.kind});

  static const maxBytes = 10 * 1024 * 1024;
  static const supportedExtensions = <String>[
    'mp3',
    'wav',
    'm4a',
    'aac',
    'flac',
  ];

  final String mimeType;
  final MeetingMediaKind kind;

  static MeetingMediaFile? fromFileName(String fileName) {
    final separator = fileName.lastIndexOf('.');
    if (separator < 0 || separator == fileName.length - 1) return null;

    final extension = fileName.substring(separator + 1).toLowerCase();
    final mimeType = switch (extension) {
      'mp3' => 'audio/mp3',
      'wav' => 'audio/wav',
      'm4a' => 'audio/m4a',
      'aac' => 'audio/aac',
      'flac' => 'audio/flac',
      _ => null,
    };
    if (mimeType == null) return null;

    return MeetingMediaFile._(mimeType: mimeType, kind: MeetingMediaKind.audio);
  }
}
