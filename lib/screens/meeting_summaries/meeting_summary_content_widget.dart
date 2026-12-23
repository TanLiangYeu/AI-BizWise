import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/ai_meeting_summary_model.dart';

class MeetingSummaryContentWidget extends StatelessWidget {
  const MeetingSummaryContentWidget({
    super.key,
    required this.content,
    this.actions,
    this.title = 'AI Meeting Summary',
  });

  final AiMeetingSummary content;
  final Widget? actions;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.aiIconContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.auto_awesome_outlined,
                color: AppColors.aiAccent,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: AppColors.primaryText,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _SummarySection(title: 'Meeting Summary', values: [content.summary]),
        _SummarySection(
          title: 'Key Discussion Points',
          values: content.keyDiscussionPoints,
        ),
        _SummarySection(title: 'Decisions', values: content.decisions),
        actions ??
            _SummarySection(title: 'Action Items', values: content.actionItems),
        _SummarySection(
          title: 'Follow-up Items',
          values: content.followUpItems,
        ),
      ],
    );
  }
}

class _SummarySection extends StatelessWidget {
  const _SummarySection({required this.title, required this.values});

  final String title;
  final List<String> values;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: AppColors.aiAccent,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          for (final value in values)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                title == 'Meeting Summary' ? value : '• $value',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: AppColors.primaryText,
                  height: 1.45,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
