import 'package:cloud_firestore/cloud_firestore.dart';

enum TaskPriority {
  low,
  medium,
  high;

  String get label => switch (this) {
    TaskPriority.low => 'Low',
    TaskPriority.medium => 'Medium',
    TaskPriority.high => 'High',
  };

  static TaskPriority fromValue(Object? value) {
    return TaskPriority.values.firstWhere(
      (priority) => priority.label == value,
      orElse: () => TaskPriority.medium,
    );
  }
}

class BusinessTask {
  const BusinessTask({
    required this.taskId,
    required this.userId,
    required this.title,
    required this.description,
    required this.dueDate,
    required this.priority,
    required this.completionStatus,
    this.createdAt,
    this.updatedAt,
  });

  final String taskId;
  final String userId;
  final String title;
  final String description;
  final DateTime? dueDate;
  final TaskPriority priority;
  final bool completionStatus;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  static int compareDueDate(BusinessTask a, BusinessTask b) {
    final first = a.dueDate;
    final second = b.dueDate;
    if (first == null) return second == null ? 0 : 1;
    return second == null ? -1 : first.compareTo(second);
  }

  // The task form stores calendar dates at local midnight.
  DateTime? get deadline {
    final date = dueDate;
    if (completionStatus || date == null) return null;
    return date == DateTime(date.year, date.month, date.day)
        ? DateTime(date.year, date.month, date.day + 1)
        : date;
  }

  bool isOverdueAt(DateTime now) {
    final limit = deadline;
    return limit != null && !now.isBefore(limit);
  }

  factory BusinessTask.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? const <String, dynamic>{};
    return BusinessTask(
      taskId: data['taskId'] as String? ?? snapshot.id,
      userId: data['userId'] as String? ?? '',
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      dueDate: _asDateTime(data['dueDate']),
      priority: TaskPriority.fromValue(data['priority']),
      completionStatus: data['completionStatus'] as bool? ?? false,
      createdAt: _asDateTime(data['createdAt']),
      updatedAt: _asDateTime(data['updatedAt']),
    );
  }

  static DateTime? _asDateTime(Object? value) {
    return switch (value) {
      Timestamp timestamp => timestamp.toDate(),
      DateTime dateTime => dateTime,
      _ => null,
    };
  }
}
