import 'package:edora/core/localization/app_localizations.dart';
import 'package:edora/core/theme/edora_theme.dart';
import 'package:edora/shared/widgets/edora_data_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const rows = <(String, String, String)>[
    ('Ayesha Rahman', 'Class 8', '91'),
    ('Tanvir Hasan', 'Class 10', '7'),
  ];

  Future<void> pump(
    WidgetTester tester, {
    required Size size,
    int actions = 0,
    double actionsWidth = 100,
    bool scrollingPage = false,
    void Function((String, String, String))? onTap,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    final grid = EdoraDataGrid<(String, String, String)>(
      rows: rows,
      onTap: onTap,
      actionsWidth: actionsWidth,
      rowActions: actions == 0
          ? null
          : (row) => <Widget>[
                for (var i = 0; i < actions; i++) IconButton(icon: const Icon(Icons.edit, size: 17), onPressed: () {}),
              ],
      columns: <GridColumn<(String, String, String)>>[
        GridColumn(
          label: 'Name',
          flex: 3,
          value: (r) => r.$1,
          sortValue: (r) => r.$1,
          cell: (r) => Row(children: <Widget>[Expanded(child: Text(r.$1, overflow: TextOverflow.ellipsis))]),
        ),
        GridColumn(label: 'Class', width: 300, value: (r) => r.$2),
        GridColumn(label: 'Mark', width: 300, numeric: true, value: (r) => r.$3),
      ],
    );
    await tester.pumpWidget(MaterialApp(
      theme: EdoraTheme.light(bangla: false),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: Scaffold(body: scrollingPage ? SingleChildScrollView(child: grid) : grid),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('a wide table shows its rows with the cells under their headers', (tester) async {
    await pump(tester, size: const Size(1280, 800), actions: 2);
    expect(tester.takeException(), isNull);
    for (final row in rows) {
      expect(tester.getTopLeft(find.text(row.$1)).dx, tester.getTopLeft(find.text('Name')).dx);
      expect(tester.getTopLeft(find.text(row.$2)).dx, tester.getTopLeft(find.text('Class')).dx);
      expect(tester.getTopRight(find.text(row.$3)).dx, tester.getTopRight(find.text('Mark')).dx);
    }
    // The name column takes the spare width, so the table fills the window.
    expect(tester.getTopRight(find.byType(IconButton).last).dx, 1270);
  });

  testWidgets('a table wider than its window scrolls sideways as one', (tester) async {
    await pump(tester, size: const Size(740, 800), actions: 2);
    expect(tester.takeException(), isNull);
    final before = tester.getTopLeft(find.text('Class')).dx;
    await tester.drag(find.text('Class'), const Offset(-100, 0));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Class')).dx, lessThan(before));
    expect(tester.getTopLeft(find.text('Class 8')).dx, tester.getTopLeft(find.text('Class')).dx);
  });

  testWidgets('a wide table works inside a scrolling page', (tester) async {
    await pump(tester, size: const Size(1280, 800), scrollingPage: true);
    expect(tester.takeException(), isNull);
    expect(find.text('Tanvir Hasan'), findsOneWidget);
  });

  testWidgets('three row actions fit when the table keeps room for them', (tester) async {
    await pump(tester, size: const Size(1280, 800), actions: 3, actionsWidth: 148);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wide rows sort and can be tapped', (tester) async {
    String? tapped;
    await pump(tester, size: const Size(1280, 800), onTap: (row) => tapped = row.$1);
    await tester.tap(find.text('Name'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Name'));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Tanvir Hasan')).dy, lessThan(tester.getTopLeft(find.text('Ayesha Rahman')).dy));
    await tester.tap(find.text('Class 10'));
    expect(tapped, 'Tanvir Hasan');
  });
}