import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/customer_model.dart';
import '../../services/customer_service.dart';
import '../../utils/customer_error_messages.dart';
import '../../widgets/app_feedback.dart';
import '../shared/customer_form_screen.dart';
import 'customer_details_screen.dart';

class CustomerListScreen extends StatefulWidget {
  const CustomerListScreen({super.key});

  @override
  State<CustomerListScreen> createState() => _CustomerListScreenState();
}

class _CustomerListScreenState extends State<CustomerListScreen> {
  final _customerService = CustomerService();
  late Stream<List<Customer>> _customersStream;

  @override
  void initState() {
    super.initState();
    _customersStream = _customerService.watchCustomers();
  }

  void _reload() {
    setState(() {
      _customersStream = _customerService.watchCustomers();
    });
  }

  Future<void> _addCustomer() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(builder: (_) => const CustomerFormScreen()),
    );
    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback('Customer Added Successfully', FeedbackKind.success),
      );
    }
  }

  Future<void> _openCustomer(Customer customer) async {
    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => CustomerDetailsScreen(customerId: customer.customerId),
      ),
    );
    if (deleted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        appFeedback('Customer Deleted Successfully', FeedbackKind.success),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Customer Management')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCustomer,
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Add customer'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<Customer>>(
          stream: _customersStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _LoadError(
                message: customerErrorMessage(snapshot.error!),
                onRetry: _reload,
              );
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final customers = snapshot.data ?? const <Customer>[];
            if (customers.isEmpty) {
              return _EmptyState(onAddCustomer: _addCustomer);
            }
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
              children: [
                Text(
                  '${customers.length} ${customers.length == 1 ? 'customer' : 'customers'}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                for (final customer in customers)
                  Card(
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
                        child: const Icon(
                          Icons.person_outline,
                          color: AppColors.primary,
                        ),
                      ),
                      title: Text(
                        customer.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      subtitle: Text(
                        [
                          if (customer.phone.isNotEmpty) customer.phone,
                          if (customer.email.isNotEmpty) customer.email,
                        ].join('\n'),
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.secondaryText,
                        ),
                      ),
                      isThreeLine:
                          customer.phone.isNotEmpty &&
                          customer.email.isNotEmpty,
                      trailing: const Icon(Icons.chevron_right_rounded),
                      onTap: () => _openCustomer(customer),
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

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAddCustomer});

  final VoidCallback onAddCustomer;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.people_outline,
                size: 64,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'No Customers Yet.',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              const Text(
                'Add your first customer to start managing your customer information.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: onAddCustomer,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Add customer'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LoadError extends StatelessWidget {
  const _LoadError({required this.message, required this.onRetry});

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
