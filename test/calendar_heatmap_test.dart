import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:study_flow/main.dart' as app;

app.Assignment calendarTask({
  required String id,
  required String title,
  required String type,
  required DateTime date,
  bool done = false,
  String priority = 'low',
  String subject = 'Computer Science',
  String faculty = '',
  String examTime = '',
  String classroom = '',
}) =>
    app.Assignment(
      id: id,
      title: title,
      subject: subject,
      type: type,
      date: date,
      done: done,
      priority: priority,
      faculty: faculty,
      examTime: examTime,
      classroom: classroom,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Calendar heatmap classification', () {
    final day = DateTime(2026, 11, 30);

    test('one active assignment is blue and one exam is red', () {
      expect(
        app.calendarDayKind(day, [
          calendarTask(
              id: 'assignment', title: 'Essay', type: 'Assignment', date: day),
        ]),
        app.CalendarDayKind.assignment,
      );
      expect(
        app.calendarDayKind(day, [
          calendarTask(id: 'exam', title: 'Final', type: 'Exam', date: day),
        ]),
        app.CalendarDayKind.exam,
      );
    });

    test('two or more active tasks always classify as overload', () {
      final assignment =
          calendarTask(id: 'a', title: 'Essay', type: 'Assignment', date: day);
      final secondAssignment = calendarTask(
          id: 'b', title: 'Lab report', type: 'Assignment', date: day);
      final exam =
          calendarTask(id: 'e', title: 'Final', type: 'Exam', date: day);
      final secondExam =
          calendarTask(id: 'f', title: 'Quiz', type: 'Exam', date: day);

      expect(app.calendarDayKind(day, [assignment, secondAssignment]),
          app.CalendarDayKind.overload);
      expect(app.calendarDayKind(day, [exam, secondExam]),
          app.CalendarDayKind.overload);
      expect(app.calendarDayKind(day, [assignment, exam]),
          app.CalendarDayKind.overload);
      expect(
          app.calendarDayKind(
              day, [assignment, secondAssignment, exam, secondExam]),
          app.CalendarDayKind.overload);
    });

    test('completed events do not affect the active heatmap count', () {
      final completedAssignment = calendarTask(
          id: 'done',
          title: 'Finished essay',
          type: 'Assignment',
          date: day,
          done: true);
      final activeExam =
          calendarTask(id: 'exam', title: 'Final', type: 'Exam', date: day);

      expect(app.calendarDayKind(day, [completedAssignment]),
          app.CalendarDayKind.none);
      expect(app.calendarDayKind(day, [completedAssignment, activeExam]),
          app.CalendarDayKind.exam);
      expect(app.calendarDayKind(DateTime(2026, 12, 1), [activeExam]),
          app.CalendarDayKind.none);
    });
  });

  testWidgets('Calendar displays all selected-date records read-only',
      (tester) async {
    tester.view.physicalSize = const Size(320, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({});
    await app.store.load();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));
    final dayAfterTomorrow = today.add(const Duration(days: 2));
    final emptyDate = today.add(const Duration(days: 3));
    final assignment = calendarTask(
      id: 'calendar_assignment',
      title: 'Networks homework',
      type: 'Assignment',
      date: today,
      priority: 'high',
      faculty: 'Dr. Rao',
    );
    final exam = calendarTask(
      id: 'calendar_exam',
      title: 'Networks exam',
      type: 'Exam',
      date: today,
      priority: 'medium',
      examTime: '09:30',
      classroom: '2211',
    );
    final completed = calendarTask(
      id: 'calendar_completed',
      title: 'Completed report',
      type: 'Assignment',
      date: today,
      done: true,
    );
    final futureAssignment = calendarTask(
      id: 'future_assignment',
      title: 'Future assignment',
      type: 'Assignment',
      date: tomorrow,
    );
    final futureExam = calendarTask(
      id: 'future_exam',
      title: 'Future exam',
      type: 'Exam',
      date: dayAfterTomorrow,
    );
    app.store.assignments
      ..clear()
      ..addAll([assignment, exam, completed, futureAssignment, futureExam]);

    await tester.pumpWidget(MaterialApp(
      theme: app.buildTheme(Brightness.dark),
      home: const Scaffold(body: app.CalendarPage()),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Networks homework'), findsOneWidget);
    expect(find.text('Networks exam'), findsOneWidget);
    expect(find.text('Completed report'), findsOneWidget);
    expect(find.text('Dr. Rao'), findsOneWidget);
    expect(find.text('9:30 AM'), findsOneWidget);
    expect(find.text('Room 2211'), findsOneWidget);
    expect(find.text('Delete'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byIcon(Icons.radio_button_unchecked_rounded), findsNothing);

    final selectedCell = tester.widget<Container>(
      find.byKey(ValueKey('calendar_day_${app.dayKey(today)}')),
    );
    final selectedDecoration = selectedCell.decoration! as BoxDecoration;
    expect(selectedDecoration.color, const Color(0xFFFFEDD5));
    expect(selectedDecoration.border!.top.color, app.kAccent);
    expect(find.byKey(ValueKey('calendar_today_dot_${app.dayKey(today)}')),
        findsOneWidget);

    Color cellColor(DateTime date) {
      final cell = tester.widget<Container>(
          find.byKey(ValueKey('calendar_day_${app.dayKey(date)}')));
      return (cell.decoration! as BoxDecoration).color!;
    }

    exam.done = true;
    app.store.updateAssignment(exam);
    await tester.pumpAndSettle();
    expect(cellColor(today), const Color(0xFFDBEAFE));
    expect(find.text('Networks exam'), findsOneWidget);
    expect(find.text('Completed'), findsWidgets);

    assignment.date = tomorrow;
    app.store.updateAssignment(assignment);
    await tester.pumpAndSettle();
    expect(cellColor(today), isNot(const Color(0xFFDBEAFE)));
    expect(cellColor(today), isNot(const Color(0xFFFEE2E2)));
    expect(cellColor(today), isNot(const Color(0xFFFFEDD5)));
    expect(find.text('Networks homework'), findsNothing);

    if (tomorrow.month != today.month) {
      await tester.tap(find.byIcon(Icons.chevron_right_rounded).first);
      await tester.pumpAndSettle();
    }
    expect(cellColor(tomorrow), const Color(0xFFFFEDD5));
    expect(cellColor(dayAfterTomorrow), const Color(0xFFFEE2E2));
    expect(cellColor(emptyDate), isNot(const Color(0xFFDBEAFE)));
    expect(cellColor(emptyDate), isNot(const Color(0xFFFEE2E2)));
    expect(cellColor(emptyDate), isNot(const Color(0xFFFFEDD5)));

    app.store.deleteAssignment(assignment.id);
    await tester.pumpAndSettle();
    expect(cellColor(tomorrow), const Color(0xFFDBEAFE));

    await tester.tap(find.text('Completed report'));
    await tester.pumpAndSettle();
    expect(find.text('Delete'), findsNothing);

    await tester.tap(find.text('${emptyDate.day}'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing scheduled for this day.'), findsOneWidget);
    expect(find.text('Networks homework'), findsNothing);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
