import 'package:flutter/material.dart';

import '../../models/action_task_draft.dart';
import '../../models/task_model.dart';
import '../../services/task_service.dart';
import '../../utils/task_error_messages.dart';
import '../../utils/task_validators.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_feedback.dart';

class TaskFormScreen extends StatefulWidget {
  const TaskFormScreen({super.key, this.task, this.draft, this.service});
  final TaskService? service;
  final ActionTaskDraft? draft;

  final BusinessTask? task;

  @override
  State<TaskFormScreen> createState() => _TaskFormScreenState();
}

class _TaskFormScreenState extends State<TaskFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  late final _taskService = widget.service ?? TaskService();
  DateTime? _dueDate;
  TaskPriority? _priority = TaskPriority.medium;
  bool _completionStatus = false;
  bool _isSaving = false;

  bool get _isEditing => widget.task != null;

  @override
  void initState() {
    super.initState();
    final draft = widget.draft;
    if (draft != null) {
      _titleController.text = draft.title;
      _descriptionController.text = draft.description;
      _priority = draft.priority;
      _dueDate = draft.dueDate;
    }
    final task = widget.task;
    if (task != null) {
      _titleController.text = task.title;
      _descriptionController.text = task.description;
      _dueDate = task.dueDate;
      _priority = task.priority;
      _completionStatus = task.completionStatus;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    final dueDate = _dueDate;
    if (dueDate == null) return;

    setState(() => _isSaving = true);
    try {
      final task = widget.task;
      if (task == null) {
        await _taskService.createTask(
          actionId: widget.draft?.id,
          title: _titleController.text,
          description: _descriptionController.text,
          dueDate: dueDate,
          priority: _priority!,
          completionStatus: _completionStatus,
        );
      } else {
        await _taskService.updateTask(
          taskId: task.taskId,
          title: _titleController.text,
          description: _descriptionController.text,
          dueDate: dueDate,
          priority: _priority!,
          completionStatus: _completionStatus,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback(
            error is TaskServiceException && error.code == 'already-exists'
                ? 'A task already exists for this action item.'
                : taskErrorMessage(error),
            FeedbackKind.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _chooseDueDate(FormFieldState<DateTime> field) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? today,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (selected != null) {
      setState(() => _dueDate = selected);
      field.didChange(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? 'Edit Task' : 'Add Task')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      controller: _titleController,
                      maxLength: 120,
                      enabled: !_isSaving,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Task Title',
                        prefixIcon: Icon(Icons.task_alt_outlined),
                      ),
                      validator: TaskValidators.title,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _descriptionController,
                      minLines: 3,
                      maxLines: 6,
                      maxLength: 2000,
                      enabled: !_isSaving,
                      textInputAction: TextInputAction.newline,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        prefixIcon: Icon(Icons.notes_outlined),
                        alignLabelWithHint: true,
                      ),
                      validator: TaskValidators.description,
                    ),
                    const SizedBox(height: 16),
                    FormField<DateTime>(
                      initialValue: _dueDate,
                      validator: TaskValidators.dueDate,
                      builder: (field) => InkWell(
                        onTap: _isSaving ? null : () => _chooseDueDate(field),
                        borderRadius: BorderRadius.circular(12),
                        child: InputDecorator(
                          decoration: InputDecoration(
                            labelText: 'Due Date',
                            prefixIcon: const Icon(
                              Icons.calendar_today_outlined,
                            ),
                            errorText: field.errorText,
                          ),
                          child: Text(
                            _dueDate == null
                                ? 'Select due date'
                                : MaterialLocalizations.of(
                                    context,
                                  ).formatMediumDate(_dueDate!),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<TaskPriority>(
                      initialValue: _priority,
                      decoration: const InputDecoration(
                        labelText: 'Priority',
                        prefixIcon: Icon(Icons.flag_outlined),
                      ),
                      items: [
                        for (final priority in TaskPriority.values)
                          DropdownMenuItem(
                            value: priority,
                            child: Text(priority.label),
                          ),
                      ],
                      validator: (value) =>
                          TaskValidators.priority(value?.label),
                      onChanged: _isSaving
                          ? null
                          : (value) {
                              if (value != null) {
                                setState(() => _priority = value);
                              }
                            },
                    ),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Completed'),
                      subtitle: Text(
                        _completionStatus ? 'Completed' : 'Incomplete',
                      ),
                      value: _completionStatus,
                      onChanged: _isSaving
                          ? null
                          : (value) =>
                                setState(() => _completionStatus = value),
                    ),
                    const SizedBox(height: 24),
                    AppButton(
                      label: _isEditing ? 'Save Changes' : 'Save Task',
                      isLoading: _isSaving,
                      onPressed: _save,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
