import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/task_model.dart';
import '../../services/task_service.dart';
import '../../utils/task_error_messages.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/task_badges.dart';
import '../shared/task_form_screen.dart';
import 'task_details_screen.dart';

enum _TaskFilter {
  all,
  pending,
  completed;

  String get label => switch (this) {
    all => 'All',
    pending => 'Pending',
    completed => 'Completed',
  };
}

class TaskListScreen extends StatefulWidget {
  const TaskListScreen({super.key});

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  final _taskService = TaskService();
  final Set<String> _updatingTaskIds = {};
  late Stream<List<BusinessTask>> _tasksStream;
  _TaskFilter _filter = _TaskFilter.all;

  @override
  void initState() {
    super.initState();
    _tasksStream = _taskService.watchTasks();
  }

  void _reload() {
    setState(() => _tasksStream = _taskService.watchTasks());
  }

  Future<void> _addTask() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const TaskFormScreen()),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback('Task Created Successfully', FeedbackKind.success),
      );
    }
  }

  Future<void> _openTask(BusinessTask task) async {
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => TaskDetailsScreen(taskId: task.taskId),
      ),
    );
    if (deleted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback('Task Deleted Successfully', FeedbackKind.success),
      );
    }
  }

  Future<void> _setCompletion(BusinessTask task, bool completed) async {
    if (_updatingTaskIds.contains(task.taskId)) return;
    setState(() => _updatingTaskIds.add(task.taskId));
    try {
      await _taskService.updateCompletionStatus(
        taskId: task.taskId,
        completionStatus: completed,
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
      if (mounted) setState(() => _updatingTaskIds.remove(task.taskId));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tasks')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addTask,
        icon: const Icon(Icons.add),
        label: const Text('Add task'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: Container(
                  padding: AppFilterStyles.padding,
                  decoration: AppFilterStyles.decoration,
                  child: SegmentedButton<_TaskFilter>(
                    segments: [
                      for (final filter in _TaskFilter.values)
                        ButtonSegment(value: filter, label: Text(filter.label)),
                    ],
                    selected: {_filter},
                    showSelectedIcon: false,
                    onSelectionChanged: (selection) {
                      setState(() => _filter = selection.first);
                    },
                  ),
                ),
              ),
            ),
            Expanded(
              child: StreamBuilder<List<BusinessTask>>(
                stream: _tasksStream,
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _TaskLoadError(
                      message: taskErrorMessage(snapshot.error!),
                      onRetry: _reload,
                    );
                  }
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final allTasks = snapshot.data ?? const <BusinessTask>[];
                  final tasks = allTasks.where((task) {
                    return switch (_filter) {
                      _TaskFilter.all => true,
                      _TaskFilter.pending => !task.completionStatus,
                      _TaskFilter.completed => task.completionStatus,
                    };
                  }).toList();
                  if (tasks.isEmpty) {
                    return switch (_filter) {
                      _TaskFilter.all => _EmptyTasks(onAdd: _addTask),
                      _TaskFilter.pending => _EmptyTasks(
                        onAdd: _addTask,
                        title: 'No Pending Tasks Found.',
                        description:
                            'Tasks you have not completed will appear here.',
                      ),
                      _TaskFilter.completed => _EmptyTasks(
                        onAdd: _addTask,
                        title: 'No Completed Tasks Found.',
                        description: 'Tasks you complete will appear here.',
                      ),
                    };
                  }

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                    children: [
                      Text(
                        '${tasks.length} ${tasks.length == 1 ? 'task' : 'tasks'}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      for (final task in tasks)
                        Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: AppCardStyles.standard,
                          elevation: AppCardStyles.elevation,
                          shadowColor: AppCardStyles.shadowColor,
                          clipBehavior: AppCardStyles.clipBehavior,
                          child: ListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            leading: _updatingTaskIds.contains(task.taskId)
                                ? const SizedBox.square(
                                    dimension: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Checkbox(
                                    value: task.completionStatus,
                                    onChanged: (value) {
                                      if (value != null) {
                                        _setCompletion(task, value);
                                      }
                                    },
                                  ),
                            title: Text(
                              task.title,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    decoration: task.completionStatus
                                        ? TextDecoration.lineThrough
                                        : null,
                                  ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    task.dueDate == null
                                        ? 'No Due Date'
                                        : 'Due ${MaterialLocalizations.of(context).formatMediumDate(task.dueDate!)}',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color: AppColors.secondaryText,
                                        ),
                                  ),
                                  TaskPriorityBadge(priority: task.priority),
                                  OverdueBadge(task: task),
                                  TaskChip(
                                    label: task.completionStatus
                                        ? 'Completed'
                                        : 'Pending',
                                    color: task.completionStatus
                                        ? AppColors.successContainer
                                        : AppColors.warningContainer,
                                    foregroundColor: task.completionStatus
                                        ? AppColors.successText
                                        : AppColors.warningText,
                                  ),
                                ],
                              ),
                            ),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => _openTask(task),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyTasks extends StatelessWidget {
  const _EmptyTasks({
    required this.onAdd,
    this.title = 'No Tasks Yet.',
    this.description = 'Create your first business task.',
  });

  final VoidCallback onAdd;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.checklist_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(description, textAlign: TextAlign.center),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Add task'),
            ),
          ],
        ),
      ),
    );
  }
}

class _TaskLoadError extends StatelessWidget {
  const _TaskLoadError({required this.message, required this.onRetry});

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
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}
