import 'package:flutter/material.dart';

import '../../models/appointment_model.dart';
import '../../models/customer_model.dart';
import '../../services/appointment_service.dart';
import '../../services/customer_service.dart';
import '../../utils/appointment_error_messages.dart';
import '../../utils/appointment_validators.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/appointment_status.dart';
import '../customers/customer_list_screen.dart';

class AppointmentFormScreen extends StatefulWidget {
  const AppointmentFormScreen({
    super.key,
    this.appointment,
    this.service,
    this.customers,
  });

  final Appointment? appointment;
  final AppointmentService? service;
  final Stream<List<Customer>>? customers;

  @override
  State<AppointmentFormScreen> createState() => _AppointmentFormScreenState();
}

class _AppointmentFormScreenState extends State<AppointmentFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _locationController = TextEditingController();
  late final _customerService = CustomerService();
  late final _appointmentService = widget.service ?? AppointmentService();
  late Stream<List<Customer>> _customersStream;
  String? _customerId;
  DateTime? _date;
  TimeOfDay? _time;
  AppointmentStatus _status = AppointmentStatus.scheduled;
  bool _isSaving = false;

  bool get _isEditing => widget.appointment != null;

  @override
  void initState() {
    super.initState();
    _customersStream = widget.customers ?? _customerService.watchCustomers();
    final appointment = widget.appointment;
    if (appointment != null) {
      _customerId = appointment.customerId;
      _date = appointment.date;
      final start = appointment.startTime;
      if (start != null) _time = TimeOfDay.fromDateTime(start);
      _locationController.text = appointment.location;
      _status = appointment.status;
    }
  }

  @override
  void dispose() {
    _locationController.dispose();
    super.dispose();
  }

  (DateTime, String, String)? _accepted;

  Future<bool> _checkConflict() async {
    final date = _date;
    final time = _time;
    if (date == null ||
        time == null ||
        EffectiveStatus.calculate(_status, _date!, DateTime.now()) !=
            EffectiveStatus.scheduled) {
      return true;
    }
    final start = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    );
    Appointment? conflict;
    try {
      conflict = await _appointmentService.findConflict(
        start,
        editingId: widget.appointment?.appointmentId,
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback(
            'Could not check appointment conflicts. Check your connection and try again.',
            FeedbackKind.error,
          ),
        );
      }
      return false;
    }
    if (!mounted || ModalRoute.of(context)?.isCurrent != true) return false;
    if (conflict == null) {
      _accepted = null;
      return true;
    }
    final key = (start, conflict.appointmentId, conflict.location);
    if (_accepted == key) return true;
    final title = conflict.location.isEmpty ? 'Appointment' : conflict.location;
    final day = MaterialLocalizations.of(context).formatFullDate(start);
    final proceed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('Appointment Conflict'),
        content: Text(
          'The selected time conflicts with an existing appointment.\n\n$title\n$day\n${time.format(dialog)}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Change Time'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Continue Anyway'),
          ),
        ],
      ),
    );
    _accepted = proceed == true ? key : null;
    return proceed == true;
  }

  Future<void> _previewConflict() async {
    _accepted = null;
    if (_date == null ||
        _time == null ||
        EffectiveStatus.calculate(_status, _date!, DateTime.now()) !=
            EffectiveStatus.scheduled) {
      return;
    }
    setState(() => _isSaving = true);
    try {
      await _checkConflict();
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _save() async {
    if (_isSaving || !_formKey.currentState!.validate()) return;
    final customerId = _customerId;
    final date = _date;
    final time = _time;
    if (customerId == null || date == null || time == null) return;

    setState(() => _isSaving = true);
    try {
      final start = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      if (_status == AppointmentStatus.completed &&
          start.isAfter(DateTime.now()) &&
          (!await confirmCompletion(context, start) || !mounted)) {
        return;
      }
      if (!await _checkConflict() || !mounted) return;
      final timeValue =
          '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';
      final appointment = widget.appointment;
      if (appointment == null) {
        await _appointmentService.createAppointment(
          customerId: customerId,
          date: date,
          time: timeValue,
          location: _locationController.text,
          status: _status,
        );
      } else {
        await _appointmentService.updateAppointment(
          appointmentId: appointment.appointmentId,
          customerId: customerId,
          date: date,
          time: timeValue,
          location: _locationController.text,
          status: _status,
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback(appointmentErrorMessage(error), FeedbackKind.error),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _chooseDate(FormFieldState<DateTime> field) async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _date ?? today,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );
    if (mounted && selected != null) {
      setState(() => _date = selected);
      field.didChange(selected);
      await _previewConflict();
    }
  }

  Future<void> _chooseTime(FormFieldState<TimeOfDay> field) async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay.now(),
    );
    if (mounted && selected != null) {
      setState(() => _time = selected);
      field.didChange(selected);
      await _previewConflict();
    }
  }

  Future<void> _openCustomers() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => const CustomerListScreen()),
    );
    if (mounted) {
      setState(() {
        _customersStream =
            widget.customers ?? _customerService.watchCustomers();
      });
    }
  }

  int _statusRevision = 0;
  Future<void> _changeStatus(AppointmentStatus value) async {
    if (value == _status) return;
    final confirmed = await (switch (value) {
      AppointmentStatus.cancelled => confirmAppointment(
        context,
        'Cancel Appointment?',
        'Mark this appointment as cancelled?',
        'Yes, Cancel',
      ),
      AppointmentStatus.scheduled => confirmAppointment(
        context,
        'Reopen Appointment?',
        'Return this ${_status.name} appointment to Scheduled?',
        'Reopen',
      ),
      AppointmentStatus.completed =>
        _status != AppointmentStatus.cancelled
            ? Future.value(true)
            : confirmAppointment(
                context,
                'Change Cancelled Appointment?',
                'Change this cancelled appointment to Completed?',
                'Mark as Completed',
              ),
    });
    if (!mounted) return;
    setState(() {
      _statusRevision++;
      if (confirmed) _status = value;
    });
    if (confirmed) await _previewConflict();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit Appointment' : 'Add Appointment'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<Customer>>(
          stream: _customersStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    appointmentErrorMessage(snapshot.error!),
                    textAlign: TextAlign.center,
                  ),
                ),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final customers = snapshot.data ?? const <Customer>[];
            if (customers.isEmpty) {
              return _NoCustomers(onOpenCustomers: _openCustomers);
            }
            final selectedCustomerId =
                customers.any((customer) => customer.customerId == _customerId)
                ? _customerId
                : null;
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          key: ValueKey(selectedCustomerId),
                          initialValue: selectedCustomerId,
                          decoration: const InputDecoration(
                            labelText: 'Customer',
                            prefixIcon: Icon(Icons.person_outline),
                          ),
                          items: [
                            for (final customer in customers)
                              DropdownMenuItem(
                                value: customer.customerId,
                                child: Text(
                                  customer.name,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                          ],
                          validator: AppointmentValidators.customer,
                          onChanged: _isSaving
                              ? null
                              : (value) => setState(() => _customerId = value),
                        ),
                        const SizedBox(height: 16),
                        FormField<DateTime>(
                          initialValue: _date,
                          validator: AppointmentValidators.date,
                          builder: (field) => _PickerInput(
                            label: 'Date',
                            value: _date == null
                                ? null
                                : MaterialLocalizations.of(
                                    context,
                                  ).formatMediumDate(_date!),
                            errorText: field.errorText,
                            icon: Icons.calendar_today_outlined,
                            onTap: _isSaving ? null : () => _chooseDate(field),
                          ),
                        ),
                        const SizedBox(height: 16),
                        FormField<TimeOfDay>(
                          initialValue: _time,
                          validator: AppointmentValidators.time,
                          builder: (field) => _PickerInput(
                            label: 'Time',
                            value: _time?.format(context),
                            errorText: field.errorText,
                            icon: Icons.access_time_outlined,
                            onTap: _isSaving ? null : () => _chooseTime(field),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _locationController,
                          enabled: !_isSaving,
                          maxLength: 200,
                          textInputAction: TextInputAction.done,
                          decoration: const InputDecoration(
                            labelText: 'Location',
                            prefixIcon: Icon(Icons.location_on_outlined),
                          ),
                          validator: AppointmentValidators.location,
                        ),
                        const SizedBox(height: 16),
                        DropdownButtonFormField<AppointmentStatus>(
                          key: ValueKey(_statusRevision),
                          initialValue: _status,
                          decoration: const InputDecoration(
                            labelText: 'Status',
                            prefixIcon: Icon(Icons.flag_outlined),
                          ),
                          items: [
                            for (final status in AppointmentStatus.values)
                              DropdownMenuItem(
                                value: status,
                                child: Text(status.label),
                              ),
                          ],
                          onChanged: _isSaving
                              ? null
                              : (value) {
                                  if (value != null) {
                                    _changeStatus(value);
                                  }
                                },
                        ),
                        const SizedBox(height: 24),
                        AppButton(
                          label: _isEditing
                              ? 'Save Changes'
                              : 'Save Appointment',
                          isLoading: _isSaving,
                          onPressed: _save,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _PickerInput extends StatelessWidget {
  const _PickerInput({
    required this.label,
    required this.value,
    required this.errorText,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final String? value;
  final String? errorText;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: label,
              prefixIcon: Icon(icon),
              errorText: errorText,
            ),
            child: Text(value ?? 'Select $label'.toLowerCase()),
          ),
        ),
      ],
    );
  }
}

class _NoCustomers extends StatelessWidget {
  const _NoCustomers({required this.onOpenCustomers});

  final VoidCallback onOpenCustomers;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.people_outline, size: 56),
            const SizedBox(height: 16),
            Text(
              'No Customers Available.',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Please add a customer before creating an appointment.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onOpenCustomers,
              icon: const Icon(Icons.people_alt_outlined),
              label: const Text('Open Customer Management'),
            ),
          ],
        ),
      ),
    );
  }
}
