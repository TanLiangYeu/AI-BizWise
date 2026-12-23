import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../models/appointment_model.dart';
import '../../models/customer_model.dart';
import '../../models/task_model.dart';
import '../../services/appointment_service.dart';
import '../../services/customer_service.dart';
import '../../services/task_service.dart';
import '../../widgets/appointment_status.dart';
import '../../widgets/task_badges.dart';
import '../appointments/appointment_details_screen.dart';
import '../tasks/task_details_screen.dart';

enum _Filter {
  all('All'),
  appointments('Appointments'),
  tasks('Tasks');

  const _Filter(this.label);
  final String label;
}

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({
    super.key,
    this.active = true,
    this.appointments,
    this.tasks,
    this.customers,
  });
  final bool active;
  final Stream<List<Appointment>>? appointments;
  final Stream<List<BusinessTask>>? tasks;
  final Stream<List<Customer>>? customers;

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  late final _appointments =
      widget.appointments ?? AppointmentService().watchAppointments();
  late final _tasks = widget.tasks ?? TaskService().watchTasks();
  late final _customers =
      widget.customers ?? CustomerService().watchCustomers();
  _Filter _filter = _Filter.all;

  @override
  void didUpdateWidget(ScheduleScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.active && widget.active) _filter = _Filter.all;
  }

  DateTime _focusedMonth = DateTime.now();
  DateTime? _selectedDate;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Schedule')),
      body: SafeArea(
        child: StreamBuilder<List<Appointment>>(
          stream: _appointments,
          builder: (context, appointmentSnapshot) {
            final appointments = _filter == _Filter.tasks
                ? const <Appointment>[]
                : (appointmentSnapshot.data ?? const <Appointment>[])
                      .where((a) => a.status != AppointmentStatus.cancelled)
                      .toList();
            return StreamBuilder<List<BusinessTask>>(
              stream: _tasks,
              builder: (context, taskSnapshot) {
                final tasks = _filter == _Filter.appointments
                    ? const <BusinessTask>[]
                    : taskSnapshot.data ?? const <BusinessTask>[];
                return StreamBuilder<List<Customer>>(
                  stream: _customers,
                  builder: (context, customerSnapshot) {
                    final customerNames = {
                      for (final customer
                          in customerSnapshot.data ?? const <Customer>[])
                        customer.customerId: customer.name,
                    };
                    final monthAppointments = appointments.where((appointment) {
                      return appointment.date.year == _focusedMonth.year &&
                          appointment.date.month == _focusedMonth.month;
                    }).toList();
                    final monthTasks = tasks.where((task) {
                      return task.dueDate?.year == _focusedMonth.year &&
                          task.dueDate?.month == _focusedMonth.month;
                    }).toList();

                    return ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                      children: [
                        Container(
                          padding: AppFilterStyles.padding,
                          decoration: AppFilterStyles.decoration,
                          child: SegmentedButton<_Filter>(
                            style: SegmentedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 12,
                              ),
                            ),
                            segments: [
                              for (final item in _Filter.values)
                                ButtonSegment(
                                  value: item,
                                  label: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(item.label),
                                  ),
                                ),
                            ],
                            selected: {_filter},
                            showSelectedIcon: false,
                            onSelectionChanged: (selection) =>
                                setState(() => _filter = selection.first),
                          ),
                        ),
                        const SizedBox(height: 8),
                        _CalendarHeader(
                          onToday: () => setState(() {
                            _focusedMonth = DateTime.now();
                            _selectedDate = null;
                          }),
                          focusedMonth: _focusedMonth,
                          onPrevious: () => setState(() {
                            _focusedMonth = DateTime(
                              _focusedMonth.year,
                              _focusedMonth.month - 1,
                            );
                          }),
                          onNext: () => setState(() {
                            _focusedMonth = DateTime(
                              _focusedMonth.year,
                              _focusedMonth.month + 1,
                            );
                          }),
                        ),
                        const SizedBox(height: 16),
                        _MonthCalendar(
                          focusedMonth: _focusedMonth,
                          appointments: monthAppointments,
                          tasks: monthTasks,
                          selectedDate: _selectedDate,
                          onAppointmentTap: _openAppointmentDetails,
                          onTaskTap: _openTaskDetails,
                          onSelectDate: (date) {
                            setState(() => _selectedDate = date);
                            _showDateDetails(
                              context,
                              date,
                              appointments,
                              tasks,
                              customerNames,
                            );
                          },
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

  void _showDateDetails(
    BuildContext context,
    DateTime date,
    List<Appointment> appointments,
    List<BusinessTask> tasks,
    Map<String, String> customerNames,
  ) {
    final dateAppointments = appointments.where((appointment) {
      return appointment.date.year == date.year &&
          appointment.date.month == date.month &&
          appointment.date.day == date.day;
    }).toList();
    dateAppointments.sort(
      (a, b) => _compareEvents(
        a.date,
        a.startTime,
        a.appointmentId,
        b.date,
        b.startTime,
        b.appointmentId,
      ),
    );
    final dateTasks = tasks.where((task) {
      return task.dueDate?.year == date.year &&
          task.dueDate?.month == date.month &&
          task.dueDate?.day == date.day;
    }).toList();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.85,
            ),
            child: SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(
                      child: Container(
                        width: 56,
                        height: 5,
                        decoration: BoxDecoration(
                          color: AppColors.border,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      _formatDate(date),
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (dateAppointments.isEmpty && dateTasks.isEmpty)
                      const Text('No matching events on this date.')
                    else ...[
                      if (dateAppointments.isNotEmpty) ...[
                        Text(
                          'Appointments',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        ...dateAppointments.map(
                          (appointment) => _ScheduleDetailsTile(
                            onTap: () => _openAppointmentDetails(
                              appointment,
                              detailsContext: sheetContext,
                            ),
                            title: appointment.location.isNotEmpty
                                ? appointment.location
                                : 'Appointment',
                            subtitle: _appointmentTime(context, appointment),
                            badge: AppointmentBadge(appointment),
                            detail:
                                'Customer: ${customerNames[appointment.customerId] ?? 'Customer unavailable'}',
                            color: AppColors.primaryContainer,
                            icon: Icons.event_rounded,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      if (dateTasks.isNotEmpty) ...[
                        Text(
                          'Due Tasks',
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 8),
                        ...dateTasks.map(
                          (task) => _ScheduleDetailsTile(
                            onTap: () => _openTaskDetails(
                              task,
                              detailsContext: sheetContext,
                            ),
                            title: task.title,
                            badge: OverdueBadge(task: task),
                            subtitle: 'Priority: ${task.priority.label}',
                            detail: task.completionStatus
                                ? 'Completed'
                                : 'Pending',
                            color: AppColors.warningContainer,
                            icon: Icons.task_alt_rounded,
                          ),
                        ),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ).whenComplete(() {
      if (mounted) setState(() => _selectedDate = null);
    });
  }

  void _openAppointmentDetails(
    Appointment appointment, {
    BuildContext? detailsContext,
  }) {
    if (detailsContext != null) Navigator.of(detailsContext).pop();
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) =>
            AppointmentDetailsScreen(appointmentId: appointment.appointmentId),
      ),
    );
  }

  void _openTaskDetails(BusinessTask task, {BuildContext? detailsContext}) {
    if (detailsContext != null) Navigator.of(detailsContext).pop();
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => TaskDetailsScreen(taskId: task.taskId),
      ),
    );
  }

  String _formatDate(DateTime value) {
    final localizations = MaterialLocalizations.of(context);
    return localizations.formatMediumDate(value);
  }
}

class _CalendarHeader extends StatelessWidget {
  const _CalendarHeader({
    required this.focusedMonth,
    required this.onPrevious,
    required this.onToday,
    required this.onNext,
  });

  final DateTime focusedMonth;
  final VoidCallback onPrevious, onToday;
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        IconButton(
          onPressed: onPrevious,
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${_monthName(focusedMonth.month)} ${focusedMonth.year}',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ),
        IconButton(
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right_rounded),
        ),
        TextButton(onPressed: onToday, child: const Text('Today')),
      ],
    );
  }

  String _monthName(int month) {
    return switch (month) {
      1 => 'January',
      2 => 'February',
      3 => 'March',
      4 => 'April',
      5 => 'May',
      6 => 'June',
      7 => 'July',
      8 => 'August',
      9 => 'September',
      10 => 'October',
      11 => 'November',
      _ => 'December',
    };
  }
}

String _appointmentTime(BuildContext context, Appointment appointment) {
  final start = appointment.startTime;
  if (start == null) {
    return appointment.time.isEmpty ? 'Time Unspecified' : appointment.time;
  }
  return TimeOfDay.fromDateTime(start).format(context);
}

int _compareEvents(
  DateTime a,
  DateTime? timeA,
  String idA,
  DateTime b,
  DateTime? timeB,
  String idB,
) {
  final day = DateUtils.dateOnly(a).compareTo(DateUtils.dateOnly(b));
  if (day != 0) return day;
  if (timeA == null && timeB != null) return 1;
  if (timeB == null && timeA != null) return -1;
  final time = timeA?.compareTo(timeB!) ?? 0;
  return time != 0 ? time : idA.compareTo(idB);
}

class _MonthCalendar extends StatelessWidget {
  const _MonthCalendar({
    required this.focusedMonth,
    required this.appointments,
    required this.tasks,
    required this.selectedDate,
    required this.onAppointmentTap,
    required this.onTaskTap,
    required this.onSelectDate,
  });

  final DateTime focusedMonth;
  final List<Appointment> appointments;
  final List<BusinessTask> tasks;
  final DateTime? selectedDate;
  final ValueChanged<Appointment> onAppointmentTap;
  final ValueChanged<BusinessTask> onTaskTap;
  final ValueChanged<DateTime> onSelectDate;

  @override
  Widget build(BuildContext context) {
    final firstDayOfMonth = DateTime(focusedMonth.year, focusedMonth.month, 1);
    final firstWeekday = firstDayOfMonth.weekday % 7;
    const totalDays = 42;

    final days = <Widget>[];
    for (var index = 0; index < totalDays; index++) {
      final dayNumber = index - firstWeekday + 1;
      final dayDate = DateTime(
        focusedMonth.year,
        focusedMonth.month,
        dayNumber,
      );
      final isCurrentMonth = dayDate.month == focusedMonth.month;
      final dayAppointments = appointments.where((appointment) {
        return appointment.date.year == dayDate.year &&
            appointment.date.month == dayDate.month &&
            appointment.date.day == dayDate.day;
      }).toList();
      final dayTasks = tasks.where((task) {
        return task.dueDate?.year == dayDate.year &&
            task.dueDate?.month == dayDate.month &&
            task.dueDate?.day == dayDate.day;
      }).toList();
      final isSelected =
          selectedDate != null &&
          selectedDate!.year == dayDate.year &&
          selectedDate!.month == dayDate.month &&
          selectedDate!.day == dayDate.day;

      days.add(
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => onSelectDate(dayDate),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            decoration: BoxDecoration(
              border: Border.all(
                color: isSelected
                    ? Theme.of(context).colorScheme.primary
                    : AppColors.border,
              ),
              borderRadius: BorderRadius.circular(10),
              color: isSelected
                  ? Theme.of(context).colorScheme.primaryContainer
                  : (isCurrentMonth
                        ? AppColors.surface
                        : AppColors.pageBackground),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${dayDate.day}',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: isCurrentMonth
                            ? Theme.of(context).colorScheme.onSurface
                            : AppColors.secondaryText,
                        fontWeight:
                            dayDate.year == DateTime.now().year &&
                                dayDate.month == DateTime.now().month &&
                                dayDate.day == DateTime.now().day
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                if (dayAppointments.isNotEmpty)
                  _CalendarEventIndicator(
                    count: dayAppointments.length,
                    label: 'Appointments',
                    color: AppColors.primary,
                    icon: Icons.event_rounded,
                  ),
                if (dayTasks.isNotEmpty && dayAppointments.isNotEmpty)
                  const SizedBox(height: 2),
                if (dayTasks.isNotEmpty)
                  _CalendarEventIndicator(
                    count: dayTasks.length,
                    label: 'Due Tasks',
                    color: AppColors.aiAccent,
                    icon: Icons.task_alt_rounded,
                  ),
              ],
            ),
          ),
        ),
      );
    }

    final events =
        <({DateTime date, DateTime? start, String id, Object item})>[
          for (final a in appointments)
            (
              date: a.date,
              start: a.startTime,
              id: 'a${a.appointmentId}',
              item: a,
            ),
          for (final t in tasks)
            (
              date: t.dueDate!,
              start: t.dueDate == DateUtils.dateOnly(t.dueDate!)
                  ? null
                  : t.dueDate,
              id: 't${t.taskId}',
              item: t,
            ),
        ]..sort(
          (a, b) =>
              _compareEvents(a.date, a.start, a.id, b.date, b.start, b.id),
        );
    return Column(
      children: [
        Row(
          children: ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']
              .map(
                (label) => Expanded(
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(fontWeight: FontWeight.w500),
                      ),
                    ),
                  ),
                ),
              )
              .toList(),
        ),
        LayoutBuilder(
          builder: (context, constraints) {
            final childAspectRatio = constraints.maxWidth < 600
                ? (constraints.maxWidth - 36) / 7 / 56
                : 0.92;
            return GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              childAspectRatio: childAspectRatio,
              children: days,
            );
          },
        ),
        const SizedBox(height: 8),
        const Wrap(
          spacing: 16,
          runSpacing: 4,
          children: [
            _Legend('Appointment', AppColors.primary),
            _Legend('Task', AppColors.aiAccent),
          ],
        ),
        const SizedBox(height: 16),
        if (appointments.isNotEmpty || tasks.isNotEmpty) ...[
          Text(
            'Important Date',
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          for (final event in events)
            switch (event.item) {
              Appointment appointment => _ScheduleListTile(
                onTap: () => onAppointmentTap(appointment),
                title: appointment.location.isNotEmpty
                    ? appointment.location
                    : 'Appointment',
                subtitle:
                    '${_formatDate(context, appointment.date)} • ${_appointmentTime(context, appointment)}',
                badge: AppointmentBadge(appointment),
                color: AppColors.primaryContainer,
                foregroundColor: AppColors.infoText,
                icon: Icons.event_rounded,
              ),
              BusinessTask task => _ScheduleListTile(
                onTap: () => onTaskTap(task),
                title: task.title,
                badge: OverdueBadge(task: task),
                subtitle: 'Due ${_formatDate(context, task.dueDate!)}',
                status: task.priority.label,
                color: switch (task.priority) {
                  TaskPriority.low => AppColors.successContainer,
                  TaskPriority.medium => AppColors.warningContainer,
                  TaskPriority.high => AppColors.errorContainer,
                },
                foregroundColor: switch (task.priority) {
                  TaskPriority.low => AppColors.successText,
                  TaskPriority.medium => AppColors.warningText,
                  TaskPriority.high => AppColors.errorText,
                },
                icon: Icons.task_alt_rounded,
              ),
              _ => throw StateError('Unknown schedule item'),
            },
        ] else
          const _EmptyScheduleState(),
      ],
    );
  }

  String _formatDate(BuildContext context, DateTime value) {
    return MaterialLocalizations.of(context).formatMediumDate(value);
  }
}

class _Legend extends StatelessWidget {
  const _Legend(this.label, this.color);
  final String label;
  final Color color;
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(label, style: Theme.of(context).textTheme.labelMedium),
    ],
  );
}

class _CalendarEventIndicator extends StatelessWidget {
  const _CalendarEventIndicator({
    required this.count,
    required this.label,
    required this.color,
    required this.icon,
  });

  final int count;
  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$count $label',
      child: ExcludeSemantics(
        child: Container(
          height: 10,
          padding: const EdgeInsets.symmetric(horizontal: 3),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              children: [
                Icon(icon, size: 7, color: AppColors.surface),
                const SizedBox(width: 2),
                Text(
                  '$count',
                  maxLines: 1,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontSize: 8,
                    height: 1,
                    color: AppColors.surface,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ScheduleListTile extends StatelessWidget {
  final Widget? badge;
  const _ScheduleListTile({
    this.badge,
    required this.onTap,
    required this.title,
    required this.subtitle,
    this.status,
    required this.color,
    required this.foregroundColor,
    required this.icon,
  });

  final VoidCallback onTap;
  final String title;
  final String subtitle;
  final String? status;
  final Color color;
  final Color foregroundColor;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: AppCardStyles.standard,
      elevation: AppCardStyles.elevation,
      shadowColor: AppCardStyles.shadowColor,
      clipBehavior: AppCardStyles.clipBehavior,
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: foregroundColor),
        ),
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              subtitle,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
            ),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                if (status != null)
                  TaskChip(
                    label: status!,
                    color: color,
                    foregroundColor: foregroundColor,
                  ),
                ?badge,
              ],
            ),
          ],
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

class _ScheduleDetailsTile extends StatelessWidget {
  final Widget? badge;
  const _ScheduleDetailsTile({
    this.badge,
    required this.onTap,
    required this.title,
    required this.subtitle,
    required this.detail,
    required this.color,
    required this.icon,
  });

  final VoidCallback onTap;
  final String title;
  final String subtitle;
  final String detail;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 10,
        ),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon),
        ),
        title: Text(title, style: Theme.of(context).textTheme.titleMedium),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 4),
            Text(
              subtitle,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
            ),
            const SizedBox(height: 2),
            Text(
              detail,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: AppColors.secondaryText),
            ),
            ?badge,
          ],
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

class _EmptyScheduleState extends StatelessWidget {
  const _EmptyScheduleState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Center(
        child: Column(
          children: [
            const Icon(Icons.event_busy_outlined, size: 52),
            const SizedBox(height: 12),
            Text(
              'No matching events for this month.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}
