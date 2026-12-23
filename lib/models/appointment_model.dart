import 'package:cloud_firestore/cloud_firestore.dart';

enum AppointmentStatus {
  scheduled,
  completed,
  cancelled;

  String get label => switch (this) {
    AppointmentStatus.scheduled => 'Scheduled',
    AppointmentStatus.completed => 'Completed',
    AppointmentStatus.cancelled => 'Cancelled',
  };

  static AppointmentStatus fromValue(Object? value) {
    return AppointmentStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => AppointmentStatus.scheduled,
    );
  }
}

enum EffectiveStatus {
  scheduled('Scheduled'),
  overdue('Overdue'),
  completed('Completed'),
  cancelled('Cancelled');

  const EffectiveStatus(this.label);
  final String label;

  static EffectiveStatus calculate(
    AppointmentStatus status,
    DateTime date,
    DateTime now,
  ) {
    final local = date.toLocal();
    return switch (status) {
      AppointmentStatus.completed => completed,
      AppointmentStatus.cancelled => cancelled,
      AppointmentStatus.scheduled =>
        now.isBefore(DateTime(local.year, local.month, local.day + 1))
            ? scheduled
            : overdue,
    };
  }
}

class Appointment {
  EffectiveStatus get effectiveStatus =>
      EffectiveStatus.calculate(status, date, DateTime.now());
  bool isUpcoming(DateTime now) =>
      status == AppointmentStatus.scheduled &&
      (startTime?.isAfter(now) ?? false);

  const Appointment({
    required this.appointmentId,
    required this.userId,
    required this.customerId,
    required this.date,
    required this.time,
    required this.location,
    required this.status,
    this.createdAt,
    this.updatedAt,
  });

  final String appointmentId;
  final String userId;
  final String customerId;
  final DateTime date;
  final String time;
  final String location;
  final AppointmentStatus status;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  DateTime? get startTime {
    final parts = time.trim().split(':');
    if (parts.length != 2) return null;
    final hour = int.tryParse(parts.first);
    final minute = int.tryParse(parts.last);
    if (hour == null ||
        hour < 0 ||
        hour > 23 ||
        minute == null ||
        minute < 0 ||
        minute > 59) {
      return null;
    }
    return DateTime(date.year, date.month, date.day, hour, minute);
  }

  bool conflictsWith(DateTime start, String ownerId, String? editingId) =>
      userId == ownerId &&
      appointmentId != editingId &&
      effectiveStatus == EffectiveStatus.scheduled &&
      startTime == start;

  DateTime get scheduledAt {
    final parts = time.split(':');
    return DateTime(
      date.year,
      date.month,
      date.day,
      int.tryParse(parts.first) ?? 0,
      parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
    );
  }

  factory Appointment.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> snapshot,
  ) {
    final data = snapshot.data() ?? const <String, dynamic>{};
    return Appointment(
      appointmentId: data['appointmentId'] as String? ?? snapshot.id,
      userId: data['userId'] as String? ?? '',
      customerId: data['customerId'] as String? ?? '',
      date: _asDateTime(data['date']) ?? DateTime.fromMillisecondsSinceEpoch(0),
      time: data['time'] as String? ?? '',
      location: data['location'] as String? ?? '',
      status: AppointmentStatus.fromValue(data['status']),
      createdAt: _asDateTime(data['createdAt']),
      updatedAt: _asDateTime(data['updatedAt']),
    );
  }

  static DateTime? _asDateTime(Object? value) {
    return switch (value) {
      Timestamp timestamp => timestamp.toDate(),
      DateTime dateTime => dateTime,
      _ => null,
    };
  }
}
