import 'package:classflow_teacher/main.dart';
import 'package:classflow_teacher/screens/home_screen.dart';
import 'package:classflow_teacher/screens/random_number_screen.dart';
import 'package:classflow_teacher/screens/spinning_wheel_screen.dart';
import 'package:classflow_teacher/screens/team_generator_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Finder listScrollableIn(Type screenType) => find
      .descendant(
        of: find.byType(screenType),
        matching: find.byType(Scrollable),
      )
      .first;

  Future<void> bringIntoView(
    WidgetTester tester,
    Type screenType,
    Finder target, {
    double delta = 150,
  }) async {
    if (target.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        target,
        delta,
        scrollable: listScrollableIn(screenType),
      );
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
  }

  testWidgets('ClassFlow renders English wavy feature list and all 3 core tools', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const ClassFlowApp());
    await tester.pumpAndSettle();

    // Home Hub checks (100% English)
    expect(find.text('ClassFlow'), findsOneWidget);
    expect(find.text('Classroom Tools'), findsOneWidget);
    expect(find.text('Random Number Picker'), findsOneWidget);
    expect(find.text('Auto Team Generator'), findsOneWidget);
    await bringIntoView(tester, HomeHubScreen, find.text('Spinning Wheel'));
    expect(find.text('Spinning Wheel'), findsOneWidget);

    // 1. Navigate to Random Number Picker via wavy card
    final numCard = find.text('Random Number Picker');
    await bringIntoView(tester, HomeHubScreen, numCard, delta: -150);
    await tester.tap(numCard);
    await tester.pumpAndSettle();
    expect(find.text('Number Range'), findsOneWidget);
    expect(find.text('No-Repeat Mode'), findsOneWidget);
    expect(find.text('Team Draw'), findsOneWidget);

    // Switch to Team Draw mode and auto split
    final teamDrawTab = find.text('Team Draw');
    await bringIntoView(tester, RandomNumberScreen, teamDrawTab);
    await tester.tap(teamDrawTab);
    await tester.pumpAndSettle();

    final autoSplitBtn = find.text('Auto Split All');
    await bringIntoView(tester, RandomNumberScreen, autoSplitBtn);
    await tester.tap(autoSplitBtn);
    await tester.pumpAndSettle();
    expect(find.text('0 left'), findsOneWidget);

    await bringIntoView(tester, RandomNumberScreen, find.text('Team 1'));
    expect(find.text('Team 1'), findsOneWidget);

    // 2. Navigate to Auto Team Generator tab
    await tester.tap(find.text('Teams'));
    await tester.pumpAndSettle();
    expect(find.text('Write Syntax'), findsOneWidget);

    // Open Write Syntax and apply stt Student Name list
    await tester.tap(find.text('Write Syntax'));
    await tester.pumpAndSettle();
    final syntaxField = find.descendant(
      of: find.byType(TeamGeneratorScreen),
      matching: find.byType(TextField),
    );
    await tester.enterText(
      syntaxField,
      '1 Alice\n2. Bob\n3) Charlie\n4 - Diana',
    );
    await tester.pump();
    expect(find.text('4 detected'), findsOneWidget);

    final applyBtn = find.text('Apply List');
    await bringIntoView(tester, TeamGeneratorScreen, applyBtn);
    await tester.tap(applyBtn);
    await tester.pumpAndSettle();
    expect(find.text('Roster (4)'), findsOneWidget);

    final genTeamsBtn = find.text('Generate Random Teams (4 students)');
    await bringIntoView(tester, TeamGeneratorScreen, genTeamsBtn, delta: -150);
    await tester.tap(genTeamsBtn);
    await tester.pumpAndSettle();
    await bringIntoView(tester, TeamGeneratorScreen, find.text('Team 1'));
    expect(find.text('Team 1'), findsWidgets);

    // 3. Navigate to Spinning Wheel tab
    await tester.tap(find.text('Wheel'));
    await tester.pumpAndSettle();
    expect(find.text('Auto-remove landed item'), findsOneWidget);
    expect(find.text('Spin the Wheel'), findsOneWidget);

    // Add a custom item scoped explicitly to SpinningWheelScreen
    final wheelField = find.descendant(
      of: find.byType(SpinningWheelScreen),
      matching: find.widgetWithText(TextField, 'Enter student, topic, or reward...'),
    );
    await bringIntoView(tester, SpinningWheelScreen, wheelField);
    await tester.enterText(wheelField, 'Extra Credit');

    final wheelAddBtn = find.descendant(
      of: find.byType(SpinningWheelScreen),
      matching: find.widgetWithText(FilledButton, 'Add'),
    );
    await bringIntoView(tester, SpinningWheelScreen, wheelAddBtn);
    await tester.tap(wheelAddBtn);
    await tester.pumpAndSettle();
    expect(find.text('Extra Credit'), findsOneWidget);

    // Spin the wheel and verify winner modal + auto-removal
    final spinBtn = find.descendant(
      of: find.byType(SpinningWheelScreen),
      matching: find.text('Spin the Wheel'),
    );
    await bringIntoView(tester, SpinningWheelScreen, spinBtn, delta: -150);
    await tester.tap(spinBtn);
    await tester.pumpAndSettle();
    expect(find.text('LANDED ON'), findsOneWidget);
    expect(find.text('Automatically removed from remaining slices'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await bringIntoView(tester, SpinningWheelScreen, find.text('Removed After Spin (1)'));
    expect(find.text('Removed After Spin (1)'), findsOneWidget);
  });
}
