import 'package:flutter/material.dart';

import '../../models/task_model.dart';
import '../../services/task_service.dart';
import '../../utils/task_error_messages.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/task_badges.dart';
import '../shared/task_form_screen.dart';

class TaskDetailsScreen extends StatefulWidget {
  const TaskDetailsScreen({super.key, required this.taskId});

  final String taskId;

  @override
  State<TaskDetailsScreen> createState() => _TaskDetailsScreenState();
}

class _TaskDetailsScreenState extends State<TaskDetailsScreen> {
  final _taskService = TaskService();
  late Stream<BusinessTask?> _taskStream;
  bool _isUpdating = false;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _taskStream = _taskService.watchTask(widget.taskId);
  }

  Future<void> _edit(BusinessTask task) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => TaskFormScreen(task: task)),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback('Task Updated Successfully', FeedbackKind.success),
      );
    }
  }

  Future<void> _toggleCompletion(BusinessTask task) async {
    if (_isUpdating || _isDeleting) return;
    setState(() => _isUpdating = true);
    try {
      await _taskService.updateCompletionStatus(
        taskId: task.taskId,
        completionStatus: !task.completionStatus,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback('Task Updated Successfully', FeedbackKind.success),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback(taskErrorMessage(error), FeedbackKind.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isUpdating = false);
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Task?'),
        content: const Text(
          'Are you sure you want to delete this task? This action cannot be undone.',
        ),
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
    if (confirmed != true || !mounted) return;

    setState(() => _isDeleting = true);
    try {
      await _taskService.deleteTask(widget.taskId);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback(taskErrorMessage(error), FeedbackKind.error),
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
        title: const Text('Task Details'),
        actions: [
          StreamBuilder<BusinessTask?>(
            stream: _taskStream,
            builder: (context, snapshot) {
              final task = snapshot.data;
              if (task == null) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Edit task',
                onPressed: _isUpdating || _isDeleting
                    ? null
                    : () => _edit(task),
                icon: const Icon(Icons.edit_outlined),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<BusinessTask?>(
          stream: _taskStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _TaskDetailsMessage(
                message: taskErrorMessage(snapshot.error!),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final task = snapshot.data;
            if (task == null) {
              return const _TaskDetailsMessage(
                message: 'This task could not be found.',
              );
            }
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const SizedBox(height: 8),
                CircleAvatar(
                  radius: 38,
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.primaryContainer,
                  child: const Icon(Icons.checklist_outlined, size: 40),
                ),
                const SizedBox(height: 18),
                Text(
                  task.title,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 24),
                _TaskDetail(label: 'Description', value: task.description),
                _TaskDetail(
                  label: 'Due Date',
                  value: task.dueDate == null
                      ? 'No Due Date'
                      : MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(task.dueDate!),
                  secondaryValue: true,
                ),
                _TaskDetail(
                  label: 'Priority',
                  badge: TaskPriorityBadge(priority: task.priority),
                ),
                _TaskDetail(
                  label: 'Status',
                  badge: Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(task.completionStatus ? 'Completed' : 'Pending'),
                      OverdueBadge(task: task),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _isUpdating || _isDeleting
                      ? null
                      : () => _toggleCompletion(task),
                  icon: _isUpdating
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          task.completionStatus
                              ? Icons.undo_outlined
                              : Icons.check,
                        ),
                  label: Text(
                    _isUpdating
                        ? 'Updating...'
                        : task.completionStatus
                        ? 'Mark incomplete'
                        : 'Mark complete',
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _isUpdating || _isDeleting ? null : _delete,
                  icon: _isDeleting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.delete_outline),
                  label: Text(_isDeleting ? 'Deleting...' : 'Delete task'),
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

class _TaskDetail extends StatelessWidget {
  const _TaskDetail({
    required this.label,
    this.value = '',
    this.badge,
    this.secondaryValue = false,
  });

  final String label;
  final Widget? badge;
  final String value;
  final bool secondaryValue;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 6),
            badge ??
                Text(
                  value.isEmpty ? 'No description provided.' : value,
                  style: secondaryValue || value.isEmpty
                      ? Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        )
                      : Theme.of(context).textTheme.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w500,
                        ),
                ),
          ],
        ),
      ),
    );
  }
}

class _TaskDetailsMessage extends StatelessWidget {
  const _TaskDetailsMessage({required this.message});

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
