import 'dart:async';
import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../models/task_model.dart';

class TaskPriorityBadge extends StatelessWidget {
  const TaskPriorityBadge({super.key, required this.priority});
  final TaskPriority priority;

  @override
  Widget build(BuildContext context) => TaskChip(
    label: priority.label,
    color: _priorityColor(priority),
    foregroundColor: _priorityTextColor(priority),
  );
}

class OverdueBadge extends StatefulWidget {
  const OverdueBadge({super.key, required this.task});
  final BusinessTask task;

  @override
  State<OverdueBadge> createState() => _OverdueBadgeState();
}

class _OverdueBadgeState extends State<OverdueBadge> {
  Timer? _timer;
  late final AppLifecycleListener _listener;

  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _refresh);
    _schedule();
  }

  @override
  void didUpdateWidget(OverdueBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.task.deadline != widget.task.deadline) _schedule();
  }

  void _refresh() => setState(_schedule);

  void _schedule() {
    _timer?.cancel();
    final delay = widget.task.deadline?.difference(DateTime.now());
    if (delay != null && !delay.isNegative) {
      // Browser timers have a limited maximum delay.
      const day = Duration(days: 1);
      _timer = Timer(
        delay > day ? day : delay + const Duration(milliseconds: 1),
        _refresh,
      );
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _listener.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.task.isOverdueAt(DateTime.now())) {
      return const SizedBox.shrink();
    }
    return const TaskChip(
      label: 'Overdue',
      color: AppColors.errorContainer,
      foregroundColor: AppColors.errorText,
      icon: Icons.schedule_rounded,
    );
  }
}

Color _priorityColor(TaskPriority priority) {
  return switch (priority) {
    TaskPriority.low => AppColors.successContainer,
    TaskPriority.medium => AppColors.warningContainer,
    TaskPriority.high => AppColors.errorContainer,
  };
}

Color _priorityTextColor(TaskPriority priority) {
  return switch (priority) {
    TaskPriority.low => AppColors.successText,
    TaskPriority.medium => AppColors.warningText,
    TaskPriority.high => AppColors.errorText,
  };
}

class TaskChip extends StatelessWidget {
  const TaskChip({
    super.key,
    this.icon,
    required this.label,
    required this.color,
    required this.foregroundColor,
  });

  final IconData? icon;
  final String label;
  final Color color;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Chip(
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      avatar: icon == null
          ? null
          : Icon(icon, size: 16, color: foregroundColor),
      label: Text(
        label,
        style: Theme.of(
          context,
        ).textTheme.labelSmall?.copyWith(color: foregroundColor),
      ),
      backgroundColor: color,
      side: BorderSide.none,
    );
  }
}
