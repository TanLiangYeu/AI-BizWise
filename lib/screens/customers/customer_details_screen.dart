import 'package:flutter/material.dart';

import '../../models/appointment_model.dart';
import '../../models/customer_model.dart';
import '../../services/appointment_service.dart';
import '../../services/customer_service.dart';
import '../../utils/appointment_error_messages.dart';
import '../../utils/customer_error_messages.dart';
import '../../widgets/app_feedback.dart';
import '../../widgets/appointment_status.dart';
import '../appointments/appointment_details_screen.dart';
import '../shared/customer_form_screen.dart';

class CustomerDetailsScreen extends StatefulWidget {
  const CustomerDetailsScreen({super.key, required this.customerId});

  final String customerId;

  @override
  State<CustomerDetailsScreen> createState() => _CustomerDetailsScreenState();
}

class _CustomerDetailsScreenState extends State<CustomerDetailsScreen> {
  final _customerService = CustomerService();
  late final _history = AppointmentService().watchAppointments(
    customerId: widget.customerId,
  );
  late Stream<Customer?> _customerStream;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _customerStream = _customerService.watchCustomer(widget.customerId);
  }

  Future<void> _edit(Customer customer) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CustomerFormScreen(customer: customer),
      ),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback('Customer Updated Successfully', FeedbackKind.success),
      );
    }
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete Customer?'),
        content: const Text(
          'Are you sure you want to delete this customer? This action cannot be undone.',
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
      await _customerService.deleteCustomer(widget.customerId);
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          appFeedback(customerErrorMessage(error), FeedbackKind.error),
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
        title: const Text('Customer Details'),
        actions: [
          StreamBuilder<Customer?>(
            stream: _customerStream,
            builder: (context, snapshot) {
              final customer = snapshot.data;
              if (customer == null) return const SizedBox.shrink();
              return IconButton(
                tooltip: 'Edit customer',
                onPressed: _isDeleting ? null : () => _edit(customer),
                icon: const Icon(Icons.edit_outlined),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: StreamBuilder<Customer?>(
          stream: _customerStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _DetailsMessage(
                message: customerErrorMessage(snapshot.error!),
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final customer = snapshot.data;
            if (customer == null) {
              return const _DetailsMessage(
                message: 'This customer could not be found.',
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
                  child: const Icon(Icons.person_outline, size: 40),
                ),
                const SizedBox(height: 18),
                Text(
                  customer.name,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 24),
                _CustomerDetail(label: 'Phone Number', value: customer.phone),
                _CustomerDetail(label: 'Email Address', value: customer.email),
                _CustomerDetail(label: 'Address', value: customer.address),
                _AppointmentHistory(stream: _history),
                const SizedBox(height: 18),
                OutlinedButton.icon(
                  onPressed: _isDeleting ? null : _delete,
                  icon: _isDeleting
                      ? const SizedBox.square(
                          dimension: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.delete_outline),
                  label: Text(_isDeleting ? 'Deleting...' : 'Delete customer'),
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

class _CustomerDetail extends StatelessWidget {
  const _CustomerDetail({required this.label, required this.value});

  final String label;
  final String value;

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
              style: Theme.of(
                context,
              ).textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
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

class _AppointmentHistory extends StatelessWidget {
  const _AppointmentHistory({required this.stream});
  final Stream<List<Appointment>> stream;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Appointment>>(
      stream: stream,
      builder: (context, snapshot) {
        final items = snapshot.data;
        final local = MaterialLocalizations.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            Text(
              items == null
                  ? 'Appointment History'
                  : 'Appointment History (${items.length})',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            if (snapshot.hasError)
              Text(appointmentErrorMessage(snapshot.error!))
            else if (items == null)
              const Center(child: CircularProgressIndicator())
            else if (items.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No Appointment History'),
                ),
              )
            else
              for (final item in items)
                Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    title: Text(
                      item.location.trim().isEmpty
                          ? 'Appointment'
                          : item.location,
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${local.formatShortDate(item.date)} \u00b7 ${local.formatTimeOfDay(TimeOfDay.fromDateTime(item.scheduledAt))}',
                        ),
                        AppointmentBadge(item),
                      ],
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<bool>(
                        builder: (_) => AppointmentDetailsScreen(
                          appointmentId: item.appointmentId,
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
