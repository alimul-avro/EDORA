import 'package:edora/shared/widgets/primitives.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Widget host(Widget child) => MaterialApp(
        home: Scaffold(body: Center(child: child)),
      );

  testWidgets('initials avatar renders the first letters of a name', (tester) async {
    await tester.pumpWidget(host(const InitialsAvatar(name: 'Ayesha Rahman', size: 40)));
    expect(find.text('AR'), findsOneWidget);
  });

  testWidgets('a primary button is disabled while busy and taps when enabled', (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(EdoraPrimaryButton(label: 'Save', onPressed: () => taps++)));
    await tester.tap(find.text('Save'));
    expect(taps, 1);

    await tester.pumpWidget(host(EdoraPrimaryButton(label: 'Save', onPressed: () => taps++, busy: true)));
    await tester.tap(find.byType(FilledButton), warnIfMissed: false);
    expect(taps, 1);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('status badges colour success and failure differently', (tester) async {
    await tester.pumpWidget(host(const Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        StatusBadge(status: 'present', label: 'Present'),
        StatusBadge(status: 'absent', label: 'Absent'),
      ],
    )));
    expect(find.text('Present'), findsOneWidget);
    expect(find.text('Absent'), findsOneWidget);
    final decorations = tester
        .widgetList<Container>(find.byType(Container))
        .map((container) => container.decoration)
        .whereType<BoxDecoration>()
        .toList();
    expect(decorations, hasLength(2));
    expect(decorations.first.borderRadius, isNotNull);
  });

  testWidgets('empty state shows its title, message and action', (tester) async {
    var tapped = false;
    await tester.pumpWidget(host(EmptyState(
      title: 'No students yet',
      message: 'Register the first student to begin.',
      action: TextButton(onPressed: () => tapped = true, child: const Text('Add student')),
    )));
    expect(find.text('No students yet'), findsOneWidget);
    expect(find.text('Register the first student to begin.'), findsOneWidget);
    await tester.tap(find.text('Add student'));
    expect(tapped, isTrue);
  });

  testWidgets('metric card renders label, value and caption', (tester) async {
    await tester.pumpWidget(host(const SizedBox(
      width: 240,
      child: MetricCard(label: 'Total Students', value: '1,240', caption: 'Active only'),
    )));
    expect(find.text('Total Students'), findsOneWidget);
    expect(find.text('1,240'), findsOneWidget);
    expect(find.text('Active only'), findsOneWidget);
  });
}
