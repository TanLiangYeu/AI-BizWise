import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/models/appointment_model.dart';
import 'package:fyp2/models/customer_model.dart';
import 'package:fyp2/screens/appointments/appointment_details_screen.dart';
import 'package:fyp2/screens/appointments/appointment_list_screen.dart';
import 'package:fyp2/screens/dashboard/business_dashboard_screen.dart';
import 'package:fyp2/screens/shared/appointment_form_screen.dart';
import 'package:fyp2/services/appointment_service.dart';
import 'package:fyp2/services/customer_service.dart';
import 'package:fyp2/widgets/appointment_status.dart';
import 'schedule_test.dart' show visit, customer;

final future = DateTime(DateTime.now().year + 1);
final items = [
  visit('Next', '10:00', date: future),
  visit('Past', '10:00', date: DateTime(2000)),
  visit(
    'Done',
    '10:00',
    date: DateTime(2000),
    status: AppointmentStatus.completed,
  ),
  visit(
    'Called off',
    '10:00',
    date: DateTime(2000),
    status: AppointmentStatus.cancelled,
  ),
];

class _Visits extends Fake implements AppointmentService {
  final controller = StreamController<Appointment?>.broadcast();
  int calls = 0;
  @override
  Stream<List<Appointment>> watchAppointments({String? customerId}) =>
      Stream.value(items);
  @override
  Stream<Appointment?> watchAppointment(String appointmentId) =>
      controller.stream;
  @override
  Future<void> completeAppointment(String appointmentId) async {
    calls++;
    controller.add(
      visit('Next', '10:00', date: future, status: AppointmentStatus.completed),
    );
  }
}

class _Customers extends Fake implements CustomerService {
  @override
  Stream<Customer?> watchCustomer(String customerId) => Stream.value(customer);
  @override
  Stream<List<Customer>> watchCustomers() => Stream.value([customer]);
}

void main() {
  testWidgets('dashboard expires at start without another snapshot', (t) async {
    var time = items.first.startTime!.subtract(const Duration(seconds: 1));
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UpcomingAppointmentsSection(
            appointmentsStream: Stream.value(items),
            customersStream: Stream.value([customer]),
            now: () => time,
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Upcoming Appointments (1)'), findsOneWidget);
    time = items.first.startTime!;
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Upcoming Appointments (0)'), findsOneWidget);
    expect(find.text('No upcoming appointments'), findsOneWidget);
  });
  testWidgets('midnight refresh changes scheduled badge to overdue', (t) async {
    var time = DateTime(future.year, 1, 1, 23, 59, 59);
    await t.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AppointmentClock(
            now: () => time,
            builder: (_) => AppointmentBadge(items.first),
          ),
        ),
      ),
    );
    expect(find.text('Scheduled'), findsOneWidget);
    time = DateTime(future.year, 1, 2);
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Overdue'), findsOneWidget);
  });
  test('local midnight, rescheduling and inactive conflicts', () {
    final date = DateTime(2026, 12, 31);
    expect(
      EffectiveStatus.calculate(
        AppointmentStatus.scheduled,
        date,
        DateTime(2026, 12, 31, 23, 59),
      ),
      EffectiveStatus.scheduled,
    );
    expect(
      EffectiveStatus.calculate(
        AppointmentStatus.scheduled,
        date,
        DateTime(2027),
      ),
      EffectiveStatus.overdue,
    );
    expect(items.map((a) => a.effectiveStatus), EffectiveStatus.values);
    for (final a in items.skip(1)) {
      expect(a.conflictsWith(a.startTime!, 'owner', null), isFalse);
    }
    final done = visit(
      'Done',
      '10:00',
      date: future,
      status: AppointmentStatus.completed,
    );
    expect(done.conflictsWith(done.startTime!, 'owner', null), isFalse);
    expect(items.first.isUpcoming(items.first.startTime!), isFalse);
    expect(items.first.isUpcoming(future), isTrue);
  });
  testWidgets('all five filters at narrow width', (t) async {
    await t.binding.setSurfaceSize(const Size(320, 1000));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(
      MaterialApp(
        home: AppointmentListScreen(
          service: _Visits(),
          customers: _Customers(),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.byType(AppointmentBadge), findsNWidgets(4));
    for (final label in [
      'Scheduled',
      'Overdue',
      'Completed',
      'Cancelled',
      'All',
    ]) {
      final target = find.text(label).first;
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
      expect(
        find.byType(AppointmentBadge),
        findsNWidgets(label == 'All' ? 4 : 1),
      );
      if (label != 'All') {
        expect(
          t
              .widget<AppointmentBadge>(find.byType(AppointmentBadge))
              .appointment
              .effectiveStatus
              .label,
          label,
        );
      }
    }
  });
  testWidgets('future completion requires confirmation and refreshes', (
    t,
  ) async {
    final service = _Visits();
    addTearDown(service.controller.close);
    await t.pumpWidget(
      MaterialApp(
        home: AppointmentDetailsScreen(
          service: service,
          customers: _Customers(),
          appointmentId: 'Next',
        ),
      ),
    );
    service.controller.add(items.first);
    await t.pumpAndSettle();
    final action = find.text('Mark as Completed');
    await t.ensureVisible(action);
    await t.tap(action);
    await t.pumpAndSettle();
    expect(find.textContaining('future'), findsOneWidget);
    expect(service.calls, 0);
    await t.tap(action.last);
    await t.pumpAndSettle();
    expect(service.calls, 1);
    expect(action, findsNothing);
    expect(find.text('Cancel Appointment'), findsNothing);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Appointment Completed Successfully'), findsOneWidget);
  });
  testWidgets('declining cancellation restores scheduled selection', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: AppointmentFormScreen(
          appointment: items.first,
          customers: _Customers().watchCustomers(),
          service: _Visits(),
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Scheduled'));
    await t.tap(find.text('Scheduled'));
    await t.pumpAndSettle();
    await t.tap(find.text('Cancelled').last);
    await t.pumpAndSettle();
    await t.tap(find.text('No'));
    await t.pumpAndSettle();
    expect(find.text('Scheduled'), findsOneWidget);
    expect(find.text('Cancelled'), findsNothing);
  });
}
