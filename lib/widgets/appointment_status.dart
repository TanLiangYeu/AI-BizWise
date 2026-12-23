import 'dart:async';
import 'package:flutter/material.dart';
import '../app/theme.dart';
import '../models/appointment_model.dart';
import 'task_badges.dart';

class AppointmentClock extends StatefulWidget {
  const AppointmentClock({
    super.key,
    required this.builder,
    this.starts = const [],
    this.now = DateTime.now,
  });
  final DateTime Function() now;
  final Widget Function(DateTime) builder;
  final Iterable<DateTime> starts;
  @override
  State<AppointmentClock> createState() => _AppointmentClockState();
}

class _AppointmentClockState extends State<AppointmentClock> {
  Timer? _timer;
  late final AppLifecycleListener _listener;
  @override
  void initState() {
    super.initState();
    _listener = AppLifecycleListener(onResume: _refresh);
  }

  void _refresh() => setState(() {});
  @override
  Widget build(BuildContext context) {
    final now = widget.now();
    var next = DateTime(now.year, now.month, now.day + 1);
    for (final start in widget.starts) {
      if (start.isAfter(now) && start.isBefore(next)) next = start;
    }
    _timer?.cancel();
    _timer = Timer(next.difference(now), _refresh);
    return _AppointmentTime(now: now, child: widget.builder(now));
  }

  @override
  void dispose() {
    _listener.dispose();
    _timer?.cancel();
    super.dispose();
  }
}

class _AppointmentTime extends InheritedWidget {
  const _AppointmentTime({required this.now, required super.child});
  final DateTime now;
  @override
  bool updateShouldNotify(_AppointmentTime oldWidget) => now != oldWidget.now;
}

class AppointmentBadge extends StatelessWidget {
  const AppointmentBadge(this.appointment, {super.key});
  final Appointment appointment;
  @override
  Widget build(BuildContext context) {
    final clock = context
        .dependOnInheritedWidgetOfExactType<_AppointmentTime>();
    if (clock != null) {
      return _chip(
        EffectiveStatus.calculate(
          appointment.status,
          appointment.date,
          clock.now,
        ),
      );
    }
    if (appointment.status != AppointmentStatus.scheduled) {
      return _chip(appointment.effectiveStatus);
    }
    return AppointmentClock(
      builder: (now) => _chip(
        EffectiveStatus.calculate(appointment.status, appointment.date, now),
      ),
    );
  }

  Widget _chip(EffectiveStatus status) {
    final (background, foreground) = switch (status) {
      EffectiveStatus.scheduled => (
        AppColors.primaryContainer,
        AppColors.infoText,
      ),
      EffectiveStatus.completed => (
        AppColors.successContainer,
        AppColors.successText,
      ),
      EffectiveStatus.cancelled => (
        AppColors.neutralContainer,
        AppColors.neutralText,
      ),
      EffectiveStatus.overdue => (
        AppColors.errorContainer,
        AppColors.errorText,
      ),
    };
    return TaskChip(
      label: status.label,
      color: background,
      foregroundColor: foreground,
    );
  }
}

Future<bool> confirmAppointment(
  BuildContext context,
  String title,
  String message,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('No'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

Future<bool> confirmCompletion(
  BuildContext context,
  DateTime? start,
) => confirmAppointment(
  context,
  'Mark as Completed?',
  start?.isAfter(DateTime.now()) == true
      ? 'This appointment is scheduled for the future. Mark it as completed anyway?'
      : 'Mark this appointment as completed?',
  'Mark as Completed',
);
