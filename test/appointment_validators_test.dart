import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/models/appointment_model.dart';
import 'package:fyp2/utils/appointment_validators.dart';

void main() {
  group('AppointmentValidators', () {
    test('requires a customer, date, and time', () {
      expect(AppointmentValidators.customer(null), 'Select a customer.');
      expect(AppointmentValidators.customer('customer-1'), isNull);
      expect(AppointmentValidators.date(null), 'Select an appointment date.');
      expect(AppointmentValidators.date(DateTime(2026, 10, 15)), isNull);
      expect(AppointmentValidators.time(null), 'Select an appointment time.');
      expect(
        AppointmentValidators.time(const TimeOfDay(hour: 10, minute: 30)),
        isNull,
      );
    });

    test('validates appointment location', () {
      expect(AppointmentValidators.location('  '), 'Location is required.');
      expect(AppointmentValidators.location('Main office'), isNull);
      expect(
        AppointmentValidators.location('x' * 201),
        'Location must be 200 characters or fewer.',
      );
    });

    test('appointment status values match the project statuses', () {
      expect(AppointmentStatus.values.map((status) => status.label), [
        'Scheduled',
        'Completed',
        'Cancelled',
      ]);
      expect(
        AppointmentStatus.fromValue('completed'),
        AppointmentStatus.completed,
      );
      expect(
        AppointmentStatus.fromValue('unknown'),
        AppointmentStatus.scheduled,
      );
    });
  });
}
