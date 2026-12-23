import 'package:flutter/material.dart';

import '../../models/appointment_model.dart';
import '../../models/customer_model.dart';
import '../../services/appointment_service.dart';
import '../../services/customer_service.dart';
import '../../utils/appointment_error_messages.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/appointment_status.dart';
import '../shared/appointment_form_screen.dart';

class AppointmentDetailsScreen extends StatefulWidget {
  const AppointmentDetailsScreen({
    this.service,
    this.customers,
    super.key,
    required this.appointmentId,
  });

  final String appointmentId;

  final AppointmentService? service;
  final CustomerService? customers;
  @override
  State<AppointmentDetailsScreen> createState() =>
      _AppointmentDetailsScreenState();
}

class _AppointmentDetailsScreenState extends State<AppointmentDetailsScreen> {
  late final _appointmentService = widget.service ?? AppointmentService();
  late final _customerService = widget.customers ?? CustomerService();
  late Stream<Appointment?> _appointmentStream;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _appointmentStream = _appointmentService.watchAppointment(
      widget.appointmentId,
    );
  }

  Future<void> _edit(Appointment appointment) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AppointmentFormScreen(appointment: appointment),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback('Appointment Updated Successfully', FeedbackKind.success),
      );
    }
  }

  Future<void> _finish(
    Appointment appointment, {
    required bool complete,
  }) async {
    if (_busy) return;
    final confirmed = await (complete
        ? confirmCompletion(context, appointment.startTime)
        : confirmAppointment(
            context,
            'Cancel Appointment?',
            'Are you sure you want to cancel this appointment?',
            'Yes, Cancel',
          ));
    if (!confirmed || !mounted) return;

    setState(() => _busy = true);
    try {
      if (complete) {
        await _appointmentService.completeAppointment(widget.appointmentId);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            appFeedback(
              'Appointment Completed Successfully',
              FeedbackKind.success,
            ),
          );
        }
      } else {
        await _appointmentService.cancelAppointment(widget.appointmentId);
        if (mounted) Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback(appointmentErrorMessage(error), FeedbackKind.error),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Appointment Details'),
        actions: [
          StreamBuilder<Appointment?>(
            stream: _appointmentStream,
            builder: (context, snapshot) {
              final appointment = snapshot.data;
              if (appointment == null) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Edit appointment',
                onPressed: _busy ? null : () => _edit(appointment),
                icon: const Icon(Icons.edit_outlined),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<Appointment?>(
          stream: _appointmentStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _DetailsMessage(
                message: appointmentErrorMessage(snapshot.error!),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final appointment = snapshot.data;
            if (appointment == null) {
              return const _DetailsMessage(
                message: 'This appointment could not be found.',
              );
            }
            return StreamBuilder<Customer?>(
              stream: _customerService.watchCustomer(appointment.customerId),
              builder: (context, customerSnapshot) {
                if (customerSnapshot.hasError) {
                  return _DetailsMessage(
                    message: appointmentErrorMessage(customerSnapshot.error!),
                  );
                }
                final customer = customerSnapshot.data;
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const SizedBox(height: 8),
                    CircleAvatar(
                      radius: 38,
                      backgroundColor: Theme.of(
                        context,
                      ).colorScheme.primaryContainer,
                      child: const Icon(Icons.event_outlined, size: 38),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      customer?.name ?? 'Customer unavailable',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 24),
                    _AppointmentDetail(
                      label: 'Date',
                      value: MaterialLocalizations.of(
                        context,
                      ).formatMediumDate(appointment.date),
                      secondaryValue: true,
                    ),
                    _AppointmentDetail(
                      label: 'Time',
                      value: _displayTime(context, appointment.time),
                      secondaryValue: true,
                    ),
                    _AppointmentDetail(
                      label: 'Location',
                      value: appointment.location,
                    ),
                    Card(
                      child: ListTile(
                        title: const Text('Status'),
                        trailing: AppointmentBadge(appointment),
                      ),
                    ),
                    if (appointment.status == AppointmentStatus.scheduled) ...[
                      const SizedBox(height: 18),
                      FilledButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _finish(appointment, complete: true),
                        icon: const Icon(Icons.check_circle_outline),
                        label: const Text('Mark as Completed'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _finish(appointment, complete: false),
                        icon: const Icon(Icons.event_busy_outlined),
                        label: const Text('Cancel Appointment'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

String _displayTime(BuildContext context, String value) {
  final parts = value.split(':');
  if (parts.length != 2) return value;
  final hour = int.tryParse(parts[0]);
  final minute = int.tryParse(parts[1]);
  if (hour == null || minute == null || hour > 23 || minute > 59) return value;
  return TimeOfDay(hour: hour, minute: minute).format(context);
}

class _AppointmentDetail extends StatelessWidget {
  const _AppointmentDetail({
    required this.label,
    required this.value,
    this.secondaryValue = false,
  });

  final String label;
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
            Text(
              value.isEmpty ? 'Not provided' : value,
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
