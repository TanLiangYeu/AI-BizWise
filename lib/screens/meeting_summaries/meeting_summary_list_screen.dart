import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/meeting_summary_model.dart';
import '../../services/meeting_summary_service.dart';
import '../../utils/meeting_summary_error_messages.dart';
import '../../widgets/app_feedback.dart';
import 'meeting_summary_details_screen.dart';
import 'meeting_summary_form_screen.dart';

class MeetingSummaryListScreen extends StatefulWidget {
  const MeetingSummaryListScreen({super.key});

  @override
  State<MeetingSummaryListScreen> createState() =>
      _MeetingSummaryListScreenState();
}

class _MeetingSummaryListScreenState extends State<MeetingSummaryListScreen> {
  final _service = MeetingSummaryService();
  late Stream<List<MeetingSummary>> _summariesStream;

  @override
  void initState() {
    super.initState();
    _summariesStream = _service.watchMeetingSummaries();
  }

  void _reload() {
    setState(() => _summariesStream = _service.watchMeetingSummaries());
  }

  Future<void> _createSummary() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const MeetingSummaryFormScreen()),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback('Meeting Summary Saved Successfully', FeedbackKind.success),
      );
    }
  }

  Future<void> _openSummary(MeetingSummary summary) async {
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            MeetingSummaryDetailsScreen(summaryId: summary.summaryId),
      ),
    );
    if (deleted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback(
          'Meeting Summary Deleted Successfully',
          FeedbackKind.success,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Meeting Summaries')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _createSummary,
        icon: const Icon(Icons.add),
        label: const Text('New summary'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<MeetingSummary>>(
          stream: _summariesStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _SummaryLoadError(
                message: meetingSummaryErrorMessage(snapshot.error!),
                onRetry: _reload,
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final summaries = snapshot.data ?? const <MeetingSummary>[];
            if (summaries.isEmpty) {
              return _EmptySummaries(onCreate: _createSummary);
            }

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                Text(
                  'Previous Summaries',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                for (final summary in summaries)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    shape: AppCardStyles.ai,
                    elevation: AppCardStyles.elevation,
                    shadowColor: AppCardStyles.shadowColor,
                    clipBehavior: AppCardStyles.clipBehavior,
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      leading: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: AppColors.aiIconContainer,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.summarize_outlined,
                          color: AppColors.aiAccent,
                        ),
                      ),
                      title: Text(
                        summary.title,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              MaterialLocalizations.of(
                                context,
                              ).formatMediumDate(summary.meetingDate),
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppColors.secondaryText),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Source: ${summary.inputMethod.label}',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(color: AppColors.secondaryText),
                            ),
                          ],
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: AppColors.aiAccent,
                      ),
                      onTap: () => _openSummary(summary),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _SummaryLoadError extends StatelessWidget {
  const _SummaryLoadError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 48),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptySummaries extends StatelessWidget {
  const _EmptySummaries({required this.onCreate});

  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.summarize_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'No Meeting Summaries Yet.',
              style: Theme.of(context).textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            const Text(
              'Add meeting notes and let AI prepare a structured summary.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onCreate,
              icon: const Icon(Icons.add),
              label: const Text('Create summary'),
            ),
          ],
        ),
      ),
    );
  }
}
