import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/action_task_draft.dart';
import '../../models/meeting_summary_model.dart';
import '../../services/meeting_summary_service.dart';
import '../../services/task_service.dart';
import '../../utils/meeting_summary_error_messages.dart';
import '../../widgets/app_feedback.dart';
import '../shared/task_form_screen.dart';
import 'meeting_summary_content_widget.dart';
import 'meeting_summary_form_screen.dart';

class MeetingSummaryDetailsScreen extends StatefulWidget {
  const MeetingSummaryDetailsScreen({super.key, required this.summaryId});

  final String summaryId;

  @override
  State<MeetingSummaryDetailsScreen> createState() =>
      _MeetingSummaryDetailsScreenState();
}

class _MeetingSummaryDetailsScreenState
    extends State<MeetingSummaryDetailsScreen> {
  final _service = MeetingSummaryService();
  late Stream<MeetingSummary?> _summaryStream;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _summaryStream = _service.watchMeetingSummary(widget.summaryId);
  }

  Future<void> _edit(MeetingSummary meeting) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => MeetingSummaryFormScreen(meeting: meeting),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback(
          'Meeting Summary Updated Successfully',
          FeedbackKind.success,
        ),
      );
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Meeting Summary?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _isDeleting) return;

    setState(() => _isDeleting = true);
    try {
      await _service.deleteMeetingSummary(widget.summaryId);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback(meetingSummaryErrorMessage(error), FeedbackKind.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isDeleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Meeting Summary'),
        actions: [
          StreamBuilder<MeetingSummary?>(
            stream: _summaryStream,
            builder: (context, snapshot) {
              final meeting = snapshot.data;
              if (meeting == null) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Edit meeting summary',
                onPressed: _isDeleting ? null : () => _edit(meeting),
                icon: const Icon(Icons.edit_outlined),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<MeetingSummary?>(
          stream: _summaryStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _DetailsMessage(
                message: meetingSummaryErrorMessage(snapshot.error!),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final meeting = snapshot.data;
            if (meeting == null) {
              return const _DetailsMessage(
                message: 'This meeting summary could not be found.',
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  meeting.title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  MaterialLocalizations.of(
                    context,
                  ).formatMediumDate(meeting.meetingDate),
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
                const SizedBox(height: 4),
                Text('Input Source: ${meeting.inputMethod.label}'),
                const SizedBox(height: 24),
                Text(
                  'Original Meeting Notes',
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.neutralContainer,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: SelectableText(
                    meeting.meetingNotes,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.primaryText,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Card(
                  color: AppColors.aiContainer,
                  shape: AppCardStyles.ai,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: MeetingSummaryContentWidget(
                      content: meeting.aiSummary,
                      actions: MeetingActions(meeting: meeting),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _isDeleting ? null : _delete,
                  icon: _isDeleting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.delete_outline),
                  label: Text(
                    _isDeleting ? 'Deleting...' : 'Delete meeting summary',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Theme.of(context).colorScheme.error,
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

class _DetailsMessage extends StatelessWidget {
  const _DetailsMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Text(message, textAlign: TextAlign.center),
      ),
    );
  }
}

class MeetingActions extends StatefulWidget {
  const MeetingActions({super.key, required this.meeting, this.service});
  final TaskService? service;
  final MeetingSummary meeting;
  @override
  State<MeetingActions> createState() => _MeetingActionsState();
}

class _MeetingActionsState extends State<MeetingActions> {
  late final service = widget.service ?? TaskService();
  late final links = service.watchTasks().map(
    (tasks) => tasks.map((t) => t.taskId).toSet(),
  );
  bool opening = false;
  Future<void> _create(ActionTaskDraft draft) async {
    if (opening) return;
    opening = true;
    try {
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => TaskFormScreen(draft: draft, service: service),
        ),
      );
      if (saved == true && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback('Task Created Successfully', FeedbackKind.success),
        );
      }
    } finally {
      opening = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final meeting = widget.meeting;
    final drafts = meeting.aiSummary.actionItems
        .where(ActionTaskDraft.actionable)
        .map(
          (item) => ActionTaskDraft(
            meeting.userId,
            meeting.summaryId,
            meeting.title,
            item,
          ),
        )
        .toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Action Items',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(color: AppColors.aiAccent),
          ),
          if (drafts.isEmpty)
            const Text('No action items.')
          else
            StreamBuilder<Set<String>>(
              stream: links,
              builder: (context, snapshot) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (snapshot.hasError)
                    const Text('Unable to check linked tasks.'),
                  for (final draft in drafts)
                    Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.aiBorder),
                      ),
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 12,
                        runSpacing: 6,
                        children: [
                          Text(
                            draft.item,
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                          if (snapshot.data?.contains(draft.id) == true)
                            const Text(
                              'Task Created',
                              style: TextStyle(
                                color: AppColors.successText,
                                fontWeight: FontWeight.bold,
                              ),
                            )
                          else
                            TextButton(
                              onPressed: snapshot.hasData
                                  ? () => _create(draft)
                                  : null,
                              child: const Text('Create Task'),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
