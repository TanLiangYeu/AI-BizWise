import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../meeting_summaries/meeting_summary_list_screen.dart';
import 'ai_insight_screen.dart';

class AiScreen extends StatelessWidget {
  const AiScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('AI Tools')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            _AiFeatureCard(
              title: 'AI Insight',
              description:
                  'Analyze your business performance and receive AI-generated insights based on your business records.',
              icon: Icons.insights_outlined,
              color: AppColors.aiAccent,
              background: AppColors.aiIconContainer,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AIInsightScreen(),
                  ),
                );
              },
            ),
            const SizedBox(height: 16),
            _AiFeatureCard(
              title: 'AI Meeting Summary',
              description:
                  'Generate structured meeting summaries from meeting recordings.',
              icon: Icons.summarize_outlined,
              color: AppColors.aiAccent,
              background: AppColors.aiIconContainer,
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const MeetingSummaryListScreen(),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _AiFeatureCard extends StatelessWidget {
  const _AiFeatureCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.background,
    required this.onTap,
  });

  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Ink(
          padding: const EdgeInsets.all(AppSpacing.standard),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: AppColors.aiBorder),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      description,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.arrow_forward_rounded,
                color: AppColors.aiAccent,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
