import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_flow/class_schedule.dart';
import 'package:study_flow/main.dart' as app;

app.Assignment task({
  String id = 'task',
  String title = 'Unit 3 Assignment',
  String subject = 'Machine Learning',
  String type = 'Assignment',
  DateTime? date,
  bool done = false,
  String priority = 'low',
  String faculty = '',
  String examTime = '',
  String classroom = '',
}) =>
    app.Assignment(
      id: id,
      title: title,
      subject: subject,
      type: type,
      date: date ?? DateTime.now().add(const Duration(days: 1)),
      done: done,
      priority: priority,
      faculty: faculty,
      examTime: examTime,
      classroom: classroom,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('old assignment JSON defaults new fields safely to Low priority', () {
    final restored = app.Assignment.fromJson({
      'id': 'old',
      'title': 'Old task',
      'subject': 'Physics',
      'type': 'Assignment',
      'date': DateTime(2026, 12, 1).millisecondsSinceEpoch,
      'done': false,
    });

    expect(restored.priority, 'low');
    expect(restored.faculty, isEmpty);
    expect(restored.examTime, isEmpty);
    expect(restored.classroom, isEmpty);
  });

  test('new task metadata and priority persist through Store reload', () async {
    SharedPreferences.setMockInitialValues({});
    final store = app.Store();
    await store.load();
    store.addAssignment(task(
      id: 'exam',
      title: 'Midterm',
      type: 'Exam',
      priority: 'high',
      faculty: 'Mr. Kumar',
      examTime: '09:30',
      classroom: '2211',
    ));

    final restarted = app.Store();
    await restarted.load();
    final restored = restarted.assignments.single;
    expect(restored.priority, 'high');
    expect(restored.faculty, 'Mr. Kumar');
    expect(restored.examTime, '09:30');
    expect(restored.classroom, '2211');
  });

  testWidgets('task form requires title and subject and shows exam fields only',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await app.store.load();
    app.store.assignments.clear();
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => app.showAssignmentSheet(context),
            child: const Text('Open task form'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('Open task form'));
    await tester.pumpAndSettle();
    expect(find.text('Task Title *'), findsOneWidget);
    expect(find.text('Subject Name *'), findsOneWidget);
    expect(find.text('Subject Faculty (optional)'), findsOneWidget);
    expect(find.text('Classroom (optional)'), findsNothing);

    await tester.tap(find.text('Exam'));
    await tester.pumpAndSettle();
    expect(find.text('Classroom (optional)'), findsOneWidget);
    expect(find.text('Exam time (optional)'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), 'Unit 3 Assignment');
    await tester.enterText(find.byType(TextField).at(1), 'Machine Learning');
    await tester.enterText(find.byType(TextField).at(2), 'Mr. Kumar');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.tap(find.text('High'));
    await tester.pumpAndSettle();
    final addButton = find.widgetWithText(FilledButton, 'Add');
    await tester.ensureVisible(addButton);
    await tester.tap(addButton);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 1));

    expect(app.store.assignments, hasLength(1));
    expect(app.store.assignments.single.title, 'Unit 3 Assignment');
    expect(app.store.assignments.single.subject, 'Machine Learning');
    expect(app.store.assignments.single.faculty, 'Mr. Kumar');
    expect(app.store.assignments.single.type, 'Exam');
    expect(app.store.assignments.single.priority, 'high');
    expect(app.store.assignments.single.examTime, isEmpty);
    expect(app.store.assignments.single.classroom, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Today’s Classes expands and collapses in place', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await app.store.load();
    app.store.classSchedules.clear();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (var index = 0; index < 4; index++) {
      app.store.addClassSchedule(ClassSchedule(
        id: 'today_$index',
        name: 'Class $index',
        classroom: 'Room $index',
        startMinutes: 9 * 60 + index * 60,
        endMinutes: 9 * 60 + index * 60 + 50,
        weekdays: [today.weekday],
        priority: ClassPriority.low,
        startDate: today,
        endDate: today.add(const Duration(days: 7)),
      ));
    }

    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(
      body: SingleChildScrollView(child: app.TodayClassesCard()),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Class 0'), findsOneWidget);
    expect(find.text('Class 2'), findsOneWidget);
    expect(find.text('Class 3'), findsNothing);

    await tester.tap(find.text('View More'));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('Class 3'), findsOneWidget);
    expect(find.text('Show Less'), findsOneWidget);

    await tester.tap(find.text('Show Less'));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(find.text('Class 3'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Assignments opens on Assignment filter with separated groups',
      (tester) async {
    tester.view.physicalSize = const Size(320, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await app.store.load();
    app.store.assignments
      ..clear()
      ..add(task(id: 'assignment'))
      ..add(task(id: 'exam', title: 'Final Exam', type: 'Exam'))
      ..add(task(id: 'completed', title: 'Finished', done: true));
    app.assignmentsFilter.value = 'Assignment';

    await tester.pumpWidget(MaterialApp(
        theme: app.buildTheme(Brightness.dark),
        home: const Scaffold(body: app.AssignmentsPage())));
    await tester.pumpAndSettle();
    expect(find.text('Upcoming Assignments'), findsOneWidget);
    expect(find.text('Completed Assignments'), findsOneWidget);
    expect(find.text('Unit 3 Assignment'), findsOneWidget);
    expect(find.text('Final Exam'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('All'));
    await tester.pumpAndSettle();
    expect(find.text('Upcoming Exams'), findsOneWidget);
    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('Final Exam'), findsOneWidget);

    await tester.tap(find.byTooltip('Mark complete').first);
    await tester.pumpAndSettle();
    expect(
        app.store.assignments
            .firstWhere((item) => item.id == 'assignment')
            .done,
        isTrue);
    final reset = find.byTooltip('Reset completion').first;
    await tester.ensureVisible(reset);
    await tester.tap(reset);
    await tester.pumpAndSettle();
    expect(
        app.store.assignments
            .firstWhere((item) => item.id == 'assignment')
            .done,
        isFalse);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(MaterialApp(
        theme: app.buildTheme(Brightness.light),
        home: const Scaffold(body: app.AssignmentsPage())));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('assignment swipe still deletes its saved record',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await app.store.load();
    app.store.assignments
      ..clear()
      ..add(task(id: 'swipe_delete'));
    app.assignmentsFilter.value = 'Assignment';

    await tester.pumpWidget(
        const MaterialApp(home: Scaffold(body: app.AssignmentsPage())));
    await tester.pumpAndSettle();
    await tester.drag(find.text('Unit 3 Assignment'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(app.store.assignments, isEmpty);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
