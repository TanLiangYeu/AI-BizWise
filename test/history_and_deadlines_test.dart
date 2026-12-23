import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fyp2/models/task_model.dart';
import 'package:fyp2/services/appointment_service.dart';
import 'package:fyp2/widgets/task_badges.dart';

typedef _Data = Map<String, dynamic>;

// Test-only stand-in for the plugin snapshot/query, with no platform channel.
// ignore: subtype_of_sealed_class
class _Doc extends Fake implements QueryDocumentSnapshot<_Data> {
  _Doc(this.id, this.fields);
  @override
  final String id;
  final _Data fields;
  @override
  _Data data() => fields;
}

class _Snapshot extends Fake implements QuerySnapshot<_Data> {
  _Snapshot(this.docs);
  @override
  final List<_Doc> docs;
}

class _User extends Fake implements User {
  @override
  String get uid => 'owner';
}

class _Auth extends Fake implements FirebaseAuth {
  @override
  User get currentUser => _User();
}

class _Database extends Fake implements FirebaseFirestore {
  @override
  CollectionReference<_Data> collection(String path) {
    expect(path, 'appointments');
    return _Appointments();
  }
}

// Test-only stand-in for the plugin snapshot/query, with no platform channel.
// ignore: subtype_of_sealed_class
class _Appointments extends Fake implements CollectionReference<_Data> {
  final filters = <String, Object?>{};
  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #where) {
      filters[invocation.positionalArguments.single as String] =
          invocation.namedArguments[#isEqualTo];
      return this;
    }
    if (invocation.memberName == #snapshots) return _events();
    return super.noSuchMethod(invocation);
  }

  Stream<QuerySnapshot<_Data>> _events() async* {
    _Doc item(
      String id,
      String time, {
      String user = 'owner',
      String customer = 'c',
      int year = 2026,
    }) => _Doc(id, {
      'userId': user,
      'customerId': customer,
      'date': DateTime(year),
      'time': time,
    });
    final rows = [
      item('past', '16:00', year: 2020),
      item('early', '09:00'),
      item('other', '10:00', customer: 'd'),
      item('private', '12:00', user: 'other'),
      item('late', '13:00'),
      item('future', '07:00', year: 2030),
    ];
    _Snapshot filtered() => _Snapshot(
      rows
          .where(
            (row) => filters.entries.every((f) => row.fields[f.key] == f.value),
          )
          .toList(),
    );
    yield filtered();
    rows.removeWhere((r) => r.id == 'future');
    rows.add(item('new', '11:00'));
    rows.firstWhere((r) => r.id == 'early').fields['time'] = '15:00';
    yield filtered();
  }
}

BusinessTask _task(DateTime? date, {bool done = false}) =>
    BusinessTask.fromFirestore(
      _Doc('task', {'dueDate': date, 'completionStatus': done}),
    );

void main() {
  test('history scopes both IDs and sorts live changes newest first', () async {
    final service = AppointmentService(auth: _Auth(), firestore: _Database());
    final history = service
        .watchAppointments(customerId: 'c')
        .map((items) => items.map((a) => a.appointmentId).toList());
    expect(await history.toList(), [
      ['future', 'late', 'early', 'past'],
      ['early', 'late', 'new', 'past'],
    ]);
  });

  test(
    'missing priority defaults to Medium and overdue respects calendar days',
    () {
      final now = DateTime(2026, 12, 22, 14);
      expect(_task(null).priority, TaskPriority.medium);
      expect(_task(null).isOverdueAt(now), isFalse);
      expect(_task(DateTime(2026, 12, 21)).isOverdueAt(now), isTrue);
      expect(
        _task(DateTime(2026, 12, 21), done: true).isOverdueAt(now),
        isFalse,
      );
      expect(_task(DateTime(2026, 12, 23)).isOverdueAt(now), isFalse);
      expect(_task(DateTime(2026, 12, 22, 13)).isOverdueAt(now), isTrue);
      expect(_task(DateTime(2026, 12, 22, 15)).isOverdueAt(now), isFalse);
      final today = _task(DateTime(2026, 12, 22));
      expect(today.isOverdueAt(DateTime(2026, 12, 22, 23, 59, 59)), isFalse);
      expect(today.isOverdueAt(DateTime(2026, 12, 23)), isTrue);
    },
  );

  testWidgets('badges update after completion and rescheduling', (
    tester,
  ) async {
    Future<void> render(BusinessTask task) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 140,
            child: Wrap(
              children: [
                TaskPriorityBadge(priority: task.priority),
                OverdueBadge(task: task),
              ],
            ),
          ),
        ),
      ),
    );
    await render(_task(DateTime(2000)));
    expect(find.text('Medium'), findsOneWidget);
    expect(find.text('Overdue'), findsOneWidget);
    expect(find.byIcon(Icons.schedule_rounded), findsOneWidget);
    await render(_task(DateTime(2000), done: true));
    expect(find.text('Overdue'), findsNothing);
    await render(_task(DateTime(2100)));
    expect(find.text('Overdue'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
