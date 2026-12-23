import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/appointment_model.dart';
import '../../models/customer_model.dart';
import '../../services/appointment_service.dart';
import '../../services/customer_service.dart';
import '../../utils/appointment_error_messages.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/appointment_status.dart';
import '../shared/appointment_form_screen.dart';
import 'appointment_details_screen.dart';

class AppointmentListScreen extends StatefulWidget {
  const AppointmentListScreen({this.service, this.customers, super.key});

  final AppointmentService? service;
  final CustomerService? customers;
  @override
  State<AppointmentListScreen> createState() => _AppointmentListScreenState();
}

class _AppointmentListScreenState extends State<AppointmentListScreen> {
  EffectiveStatus? _filter;
  late final _appointmentService = widget.service ?? AppointmentService();
  late final _customerService = widget.customers ?? CustomerService();
  late Stream<List<Appointment>> _appointmentsStream;
  late Stream<List<Customer>> _customersStream;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  void _reload() {
    _appointmentsStream = _appointmentService.watchAppointments();
    _customersStream = _customerService.watchCustomers();
  }

  Future<void> _addAppointment() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const AppointmentFormScreen()),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback('Appointment Created Successfully', FeedbackKind.success),
      );
    }
  }

  Future<void> _openAppointment(Appointment appointment) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) =>
            AppointmentDetailsScreen(appointmentId: appointment.appointmentId),
      ),
    );
    if (changed == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback('Appointment Cancelled Successfully', FeedbackKind.success),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Appointments')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addAppointment,
        icon: const Icon(Icons.add),
        label: const Text('Add Appointment'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<Appointment>>(
          stream: _appointmentsStream,
          builder: (context, appointmentSnapshot) {
            if (appointmentSnapshot.hasError) {
              return _AppointmentLoadError(
                message: appointmentErrorMessage(appointmentSnapshot.error!),
                onRetry: () => setState(_reload),
              );
            }
            if (appointmentSnapshot.connectionState ==
                ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final all = appointmentSnapshot.data ?? const <Appointment>[];
            return StreamBuilder<List<Customer>>(
              stream: _customersStream,
              builder: (context, customerSnapshot) {
                if (customerSnapshot.hasError) {
                  return _AppointmentLoadError(
                    message: appointmentErrorMessage(customerSnapshot.error!),
                    onRetry: () => setState(_reload),
                  );
                }
                if (customerSnapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                final customers = {
                  for (final customer
                      in customerSnapshot.data ?? const <Customer>[])
                    customer.customerId: customer,
                };
                return AppointmentClock(
                  builder: (now) {
                    final appointments = all
                        .where(
                          (a) =>
                              _filter == null ||
                              EffectiveStatus.calculate(
                                    a.status,
                                    a.date,
                                    now,
                                  ) ==
                                  _filter,
                        )
                        .toList();
                    return Column(
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.all(12),
                          child: Container(
                            padding: AppFilterStyles.padding,
                            decoration: AppFilterStyles.decoration,
                            child: SegmentedButton<EffectiveStatus?>(
                              segments: [
                                for (final status in [
                                  null,
                                  ...EffectiveStatus.values,
                                ])
                                  ButtonSegment(
                                    value: status,
                                    label: Text(status?.label ?? 'All'),
                                  ),
                              ],
                              selected: {_filter},
                              showSelectedIcon: false,
                              onSelectionChanged: (values) =>
                                  setState(() => _filter = values.first),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Builder(
                            builder: (context) {
                              if (appointments.isEmpty && _filter != null) {
                                return Center(
                                  child: Text(
                                    'No ${_filter!.label} Appointments',
                                  ),
                                );
                              }
                              if (appointments.isEmpty) {
                                return _EmptyAppointments(
                                  onAdd: _addAppointment,
                                );
                              }
                              return ListView(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  16,
                                  16,
                                  96,
                                ),
                                children: [
                                  Text(
                                    '${appointments.length} ${appointments.length == 1 ? 'appointment' : 'appointments'}',
                                    style: Theme.of(
                                      context,
                                    ).textTheme.titleMedium,
                                  ),
                                  const SizedBox(height: 12),
                                  for (final appointment in appointments)
                                    _AppointmentCard(
                                      appointment: appointment,
                                      customerName:
                                          customers[appointment.customerId]
                                              ?.name ??
                                          'Customer unavailable',
                                      onTap: () =>
                                          _openAppointment(appointment),
                                    ),
                                ],
                              );
                            },
                          ),
                        ),
                      ],
                    );
                  },
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appointment,
    required this.customerName,
    required this.onTap,
  });

  final Appointment appointment;
  final String customerName;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final date = localizations.formatMediumDate(appointment.date);
    final time = _displayTime(context, appointment.time);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: AppCardStyles.standard,
      elevation: AppCardStyles.elevation,
      shadowColor: AppCardStyles.shadowColor,
      clipBehavior: AppCardStyles.clipBehavior,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: AppColors.primaryContainer,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Icon(Icons.event_outlined, color: AppColors.primary),
        ),
        title: Text(
          customerName,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$date · $time\n${appointment.location}',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
              ),
              const SizedBox(height: 6),
              AppointmentBadge(appointment),
            ],
          ),
        ),
        isThreeLine: true,
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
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

class _EmptyAppointments extends StatelessWidget {
  const _EmptyAppointments({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.event_available_outlined,
              size: 64,
              color: Theme.of(context).colorScheme.primary,
            ),
            const SizedBox(height: 16),
            Text(
              'No Appointments Yet.',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            const Text(
              'Create your first appointment to keep your schedule organized.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Add Appointment'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AppointmentLoadError extends StatelessWidget {
  const _AppointmentLoadError({required this.message, required this.onRetry});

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
