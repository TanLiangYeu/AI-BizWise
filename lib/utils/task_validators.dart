class TaskValidators {
  static String? title(String? value) {
    if (value == null || value.trim().isEmpty) return 'Please enter a task title.';
    if (value.trim().length > 120) {
      return 'Task title must be 120 characters or fewer.';
    }
    return null;
  }

  static String? dueDate(DateTime? value) {
    if (value == null) return 'Select a due date.';
    return null;
  }

  static String? priority(String? value) {
    if (!['Low', 'Medium', 'High'].contains(value)) {
      return 'Select a valid priority.';
    }
    return null;
  }

  static String? description(String? value) {
    if ((value ?? '').trim().length > 2000) {
      return 'Description must be 2000 characters or fewer.';
    }
    return null;
  }
}
