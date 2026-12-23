import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../services/appointment_service.dart';
import '../../services/business_record_service.dart';
import '../../services/customer_service.dart';
import '../../services/task_service.dart';
import '../appointments/appointment_list_screen.dart';
import '../business_records/business_record_list_screen.dart';
import '../customers/customer_list_screen.dart';
import '../tasks/task_list_screen.dart';

class ManageScreen extends StatelessWidget {
  const ManageScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final customerService = CustomerService();
    final appointmentService = AppointmentService();
    final taskService = TaskService();
    final businessRecordService = BusinessRecordService();

    return Scaffold(
      appBar: AppBar(title: const Text('Business Management')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            StreamBuilder(
              stream: customerService.watchCustomers(),
              builder: (context, snapshot) {
                final count = snapshot.data?.length ?? 0;
                return _ManagementCard(
                  title: 'Customers',
                  subtitle: 'Total: $count',
                  icon: Icons.people_alt_rounded,
                  color: AppColors.primary,
                  background: AppColors.primaryContainer,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const CustomerListScreen(),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            StreamBuilder(
              stream: appointmentService.watchAppointments(),
              builder: (context, snapshot) {
                final count = snapshot.data?.length ?? 0;
                return _ManagementCard(
                  title: 'Appointments',
                  subtitle: 'Total: $count',
                  icon: Icons.calendar_month_rounded,
                  color: AppColors.secondary,
                  background: AppColors.primaryContainer,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AppointmentListScreen(),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            StreamBuilder(
              stream: taskService.watchTasks(),
              builder: (context, snapshot) {
                final count = snapshot.data?.length ?? 0;
                return _ManagementCard(
                  title: 'Tasks',
                  subtitle: 'Total: $count',
                  icon: Icons.task_alt_rounded,
                  color: AppColors.warning,
                  background: AppColors.warningContainer,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const TaskListScreen(),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 12),
            StreamBuilder(
              stream: businessRecordService.watchRecords(),
              builder: (context, snapshot) {
                final count = snapshot.data?.length ?? 0;
                return _ManagementCard(
                  title: 'Sales & Expenses',
                  subtitle: 'Total Records: $count',
                  icon: Icons.receipt_long_rounded,
                  color: AppColors.success,
                  background: AppColors.successContainer,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const BusinessRecordListScreen(),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _ManagementCard extends StatelessWidget {
  const _ManagementCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.background,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Color background;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadii.card),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
