import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/models/task_model.dart';
import 'package:fyp2/utils/task_validators.dart';

void main() {
  group('TaskValidators', () {
    test('requires a title and enforces the title length', () {
      expect(TaskValidators.title('  '), 'Please enter a task title.');
      expect(TaskValidators.title('Prepare invoice'), isNull);
      expect(
        TaskValidators.title('x' * 121),
        'Task title must be 120 characters or fewer.',
      );
    });

    test('requires a due date and a valid priority', () {
      expect(TaskValidators.dueDate(null), 'Select a due date.');
      expect(TaskValidators.dueDate(DateTime(2026, 10, 15)), isNull);
      expect(TaskValidators.priority('Urgent'), 'Select a valid priority.');
      expect(TaskValidators.priority('Medium'), isNull);
    });

    test('allows an optional description within its length limit', () {
      expect(TaskValidators.description(null), isNull);
      expect(TaskValidators.description('  '), isNull);
      expect(TaskValidators.description('Call the supplier'), isNull);
      expect(
        TaskValidators.description('x' * 2001),
        'Description must be 2000 characters or fewer.',
      );
    });

    test('task priorities match the stored labels and default safely', () {
      expect(TaskPriority.values.map((priority) => priority.label), [
        'Low',
        'Medium',
        'High',
      ]);
      expect(TaskPriority.fromValue('High'), TaskPriority.high);
      expect(TaskPriority.fromValue('unknown'), TaskPriority.medium);
    });
  });
}
