class AiMeetingSummary {
  const AiMeetingSummary({
    required this.summary,
    required this.keyDiscussionPoints,
    required this.decisions,
    required this.actionItems,
    required this.followUpItems,
  });

  static const _sectionNames = <String>[
    'Meeting Summary',
    'Key Discussion Points',
    'Decisions',
    'Action Items',
    'Follow-up Items',
  ];

  final String summary;
  final List<String> keyDiscussionPoints;
  final List<String> decisions;
  final List<String> actionItems;
  final List<String> followUpItems;

  factory AiMeetingSummary.fromGeneratedText(String text) {
    final sections = <String, List<String>>{};
    String? currentSection;

    for (final line in text.split(RegExp(r'\r?\n'))) {
      final normalizedHeading = _normalizeHeading(line).toLowerCase();
      final heading = _sectionNames.firstWhere(
        (section) => section.toLowerCase() == normalizedHeading,
        orElse: () => '',
      );
      if (heading.isNotEmpty) {
        currentSection = heading;
        sections.putIfAbsent(heading, () => []);
      } else if (currentSection != null && line.trim().isNotEmpty) {
        final content = line
            .trim()
            .replaceFirst(RegExp(r'^(?:[-*•]|\d+[.)])\s*'), '')
            .trim();
        if (content.isNotEmpty) sections[currentSection]!.add(content);
      }
    }

    final missingSection = _sectionNames.any(
      (section) => sections[section] == null || sections[section]!.isEmpty,
    );
    if (missingSection) {
      throw const FormatException(
        'The AI response did not contain all required meeting summary sections.',
      );
    }

    String joined(String section) => sections[section]!.join(' ').trim();

    return AiMeetingSummary(
      summary: joined('Meeting Summary'),
      keyDiscussionPoints: sections['Key Discussion Points']!,
      decisions: sections['Decisions']!,
      actionItems: sections['Action Items']!,
      followUpItems: sections['Follow-up Items']!,
    );
  }

  static String _normalizeHeading(String line) {
    return line
        .trim()
        .replaceFirst(RegExp(r'^#{1,6}\s*'), '')
        .replaceFirst(RegExp(r'^\d+[.)]\s*'), '')
        .replaceAll(RegExp(r'^\*\*|\*\*$'), '')
        .replaceFirst(RegExp(r':\s*$'), '')
        .trim();
  }
}
