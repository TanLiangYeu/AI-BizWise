import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/models/appointment_model.dart';
import 'package:fyp2/models/customer_model.dart';
import 'package:fyp2/models/task_model.dart';
import 'package:fyp2/screens/schedule/schedule_screen.dart';
import 'package:fyp2/screens/shared/appointment_form_screen.dart';
import 'package:fyp2/services/appointment_service.dart';

final now = DateTime.now();
final day = DateTime(now.year, now.month, 14);
Appointment visit(
  String id,
  String time, {
  DateTime? date,
  AppointmentStatus status = AppointmentStatus.scheduled,
}) => Appointment(
  appointmentId: id,
  userId: 'owner',
  customerId: 'c',
  date: date ?? day,
  time: time,
  location: id,
  status: status,
);
const customer = Customer(
  customerId: 'c',
  userId: 'owner',
  name: 'Alice',
  phone: '',
  email: '',
  address: '',
);

class _Service extends Fake implements AppointmentService {
  int updates = 0;
  bool offline = false;
  @override
  Future<Appointment?> findConflict(DateTime start, {String? editingId}) async {
    if (offline) throw Exception();
    return visit('Other', '09:00');
  }

  @override
  Future<void> updateAppointment({
    required String appointmentId,
    required String customerId,
    required DateTime date,
    required String time,
    required String location,
    required AppointmentStatus status,
  }) async {
    updates++;
  }
}

void main() {
  test(
    'same minute conflicts on create and edit, excluding self, other users and cancellations',
    () {
      final day = DateTime(now.year + 1, 1, 14);
      final a = visit('a', '9:00', date: day);
      final start = day.add(const Duration(hours: 9));
      expect(a.conflictsWith(start, 'owner', null), isTrue);
      expect(a.conflictsWith(start, 'owner', 'b'), isTrue);
      expect(a.conflictsWith(start, 'owner', 'a'), isFalse);
      expect(a.conflictsWith(start, 'other', null), isFalse);
      expect(
        a.conflictsWith(start.add(const Duration(minutes: 1)), 'owner', null),
        isFalse,
      );
      expect(
        a.conflictsWith(start.add(const Duration(days: 1)), 'owner', null),
        isFalse,
      );
      expect(
        visit(
          'a',
          '09:00',
          date: day,
          status: AppointmentStatus.cancelled,
        ).conflictsWith(start, 'owner', null),
        isFalse,
      );
      expect(visit('a', '').conflictsWith(day, 'owner', null), isFalse);
    },
  );
  testWidgets('Today, filters, shared dates and chronological ordering', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: ScheduleScreen(
          appointments: Stream.value([
            visit('Hidden', '11:00', status: AppointmentStatus.cancelled),
            visit('Late', '16:30', status: AppointmentStatus.completed),
            visit('Unset', ''),
            visit('Early', '9:00'),
          ]),
          tasks: Stream.value([
            BusinessTask(
              taskId: 't',
              userId: 'owner',
              title: 'Report',
              description: '',
              dueDate: DateTime(day.year, day.month, 13),
              priority: TaskPriority.low,
              completionStatus: false,
            ),
          ]),
          customers: Stream.value([customer]),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    double y(String label) => tester.getTopLeft(find.text(label).last).dy;
    expect(find.text('Hidden'), findsNothing);
    expect(y('Report'), lessThan(y('Early')));
    expect(y('Early'), lessThan(y('Late')));
    await tap(find.byIcon(Icons.chevron_right_rounded).first);
    expect(find.text('Early'), findsNothing);
    await tap(find.text('Today'));
    expect(find.byType(BottomSheet), findsNothing);
    await tap(find.text('Appointments'));
    expect(find.text('Report'), findsNothing);
    await tap(find.text('14'));
    expect(y('Early'), lessThan(y('Late')));
    expect(y('Late'), lessThan(y('Unset')));
    expect(find.text('Customer: Alice'), findsNWidgets(3));
    Navigator.pop(tester.element(find.byType(BottomSheet)));
    await tester.pumpAndSettle();
    await tap(find.text('Tasks'));
    expect(find.text('Early'), findsNothing);
    expect(find.text('Report'), findsOneWidget);
    await tap(find.text('All'));
    expect(find.text('Early'), findsOneWidget);
    expect(find.text('Report'), findsOneWidget);
  });
  testWidgets(
    'failed check and Change Time preserve edit, Continue Anyway saves',
    (tester) async {
      final service = _Service()..offline = true;
      await tester.pumpWidget(
        MaterialApp(
          home: AppointmentFormScreen(
            appointment: visit('Here', '09:00', date: DateTime(now.year + 1)),
            service: service,
            customers: Stream.value([customer]),
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(String label) async {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await tester.pump();
      }

      await tap('Save Changes');
      expect(find.textContaining('Could not check'), findsOneWidget);
      service.offline = false;
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      await tap('Save Changes');
      expect(find.text('Appointment Conflict'), findsOneWidget);
      await tap('Change Time');
      expect(service.updates, 0);
      expect(find.text('Here'), findsOneWidget);
      await tap('Save Changes');
      await tap('Continue Anyway');
      expect(service.updates, 1);
    },
  );
}
