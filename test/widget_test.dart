import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:heijmans_two_home/main.dart';
import 'package:heijmans_two_home/models/maintenance_task.dart';
import 'package:heijmans_two_home/state/home_controller.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('nl_NL');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('HomeController Heijmans TWO defaults & dynamic logic', () {
    test('excludes Quooker by default in both tasks and Dossier installations', () {
      final controller = HomeController();
      expect(controller.needsOnboarding, isTrue);
      expect(controller.profile.hasQuooker, isFalse);
      expect(controller.findTaskById('water_quooker_perlator'), isNull);
      expect(controller.findTaskById('water_quooker_cube'), isNull);
      expect(
        controller.installations.any((i) => i.id == 'inst_quooker'),
        isFalse,
      );
      // Standard Heijmans TWO systems are always included
      expect(controller.findTaskById('heat_pump_tech_service'), isNotNull);
      expect(controller.findTaskById('vent_wtw_filter_replace'), isNotNull);
      expect(controller.findTaskById('solar_panels_clean'), isNotNull);
    });

    test('accelerates WTW filter checks during construction dust phase', () async {
      final controller = HomeController();
      final recentDelivery = DateTime.now().subtract(const Duration(days: 60));
      await controller.updateProfile(
        controller.profile.copyWith(deliveryDate: recentDelivery),
      );

      final wtwCheck = controller.findTaskById('vent_wtw_filter_check')!;
      expect(wtwCheck.effectiveIntervalDays, 45);
      expect(wtwCheck.dynamicReason, isNotNull);

      final olderDelivery = DateTime.now().subtract(const Duration(days: 400));
      await controller.updateProfile(
        controller.profile.copyWith(deliveryDate: olderDelivery),
      );
      final wtwCheckAfter = controller.findTaskById('vent_wtw_filter_check')!;
      expect(wtwCheckAfter.effectiveIntervalDays, 120);
    });

    test('scales WTW replacement to 4x/year near busy road', () async {
      final controller = HomeController();
      await controller.updateProfile(
        controller.profile.copyWith(nearBusyRoad: true),
      );

      final replace = controller.findTaskById('vent_wtw_filter_replace')!;
      expect(replace.effectiveIntervalDays, 90);
    });

    test('persists onboarding completion and optional choices', () async {
      final controller = HomeController();
      await controller.init();
      await controller.completeOnboarding(
        controller.profile.copyWith(
          hasQuooker: false,
          hasWaterSoftener: true,
          hasGarageDoor: true,
        ),
      );

      final reloaded = HomeController();
      await reloaded.init();
      expect(reloaded.needsOnboarding, isFalse);
      expect(reloaded.profile.hasQuooker, isFalse);
      expect(reloaded.profile.hasWaterSoftener, isTrue);
      expect(reloaded.findTaskById('water_softener_salt'), isNotNull);
      expect(reloaded.findTaskById('ext_garage_door'), isNotNull);
      expect(reloaded.findTaskById('water_quooker_perlator'), isNull);
    });

    test('Quooker CUBE usage trigger works when Quooker & CUBE are enabled', () async {
      final controller = HomeController();
      await controller.updateProfile(
        controller.profile.copyWith(hasQuooker: true, hasQuookerCube: true),
      );
      await controller.updateUsage('water_quooker_cube', 3500);

      final cubeBefore = controller.findTaskById('water_quooker_cube')!;
      expect(cubeBefore.urgency, TaskUrgency.overdue);

      await controller.completeTask(
        taskId: 'water_quooker_cube',
        performedBy: 'Bewoner',
        saveToDossier: true,
        documentTitle: 'Quooker CUBE filterset',
      );

      final cubeAfter = controller.findTaskById('water_quooker_cube')!;
      expect(cubeAfter.currentUsage, 0);
      expect(cubeAfter.logs.length, 1);
      expect(controller.documentsForTask('water_quooker_cube').length, 1);
    });
  });

  testWidgets('Onboarding flow configures choices and enters the main app', (
    WidgetTester tester,
  ) async {
    final controller = HomeController();
    await controller.init();

    await tester.pumpWidget(HeijmansTwoHomeApp(controller: controller));
    await tester.pumpAndSettle();

    // Step 1: Welcome
    expect(find.text('Welkom in je nieuwe Heijmans TWO woning'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(find.text('Standaard in je Heijmans TWO woning'), findsOneWidget);

    await tester.tap(find.text('Volgende'));
    await tester.pumpAndSettle();

    // Step 2: Optional choices (leave Quooker off, enable Waterontharder)
    expect(find.text('Welke extra keuzes heb jij?'), findsOneWidget);
    await tester.tap(find.text('Waterontharder'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Volgende'));
    await tester.pumpAndSettle();

    // Step 3: Environment & finish
    expect(find.text('Jouw omgeving & planning'), findsOneWidget);
    await tester.tap(find.text('Start mijn woningapp'));
    await tester.pumpAndSettle();

    // Now in main app shell with choices remembered
    expect(controller.needsOnboarding, isFalse);
    expect(controller.profile.hasQuooker, isFalse);
    expect(controller.profile.hasWaterSoftener, isTrue);
    expect(find.text('Heijmans TWO Home'), findsOneWidget);

    // Switch to Onderhoud tab & test Signaal sheet
    await tester.tap(find.text('Onderhoud'));
    await tester.pumpAndSettle();
    expect(find.text('Prioriteit'), findsOneWidget);

    await tester.tap(find.text('Signaal'));
    await tester.pumpAndSettle();
    expect(find.text('Signaal of symptoom melden'), findsOneWidget);
    expect(find.text('Zwakkere waterstraal Quooker'), findsNothing);
    expect(find.text('Waterdruk < 1,5 bar'), findsOneWidget);

    await tester.tap(find.text('Waterdruk < 1,5 bar'));
    await tester.pumpAndSettle();
    expect(find.text('Waterdruk & vuilfilter controleren'), findsOneWidget);

    Navigator.of(
      tester.element(find.text('Waterdruk & vuilfilter controleren')),
    ).pop();
    await tester.pumpAndSettle();

    // Verify Dossier & Woning tabs
    await tester.tap(find.text('Dossier'));
    await tester.pumpAndSettle();
    expect(find.text('Woningdossier'), findsOneWidget);

    await tester.tap(find.text('Woning'));
    await tester.pumpAndSettle();
    expect(find.text('Mijn Woning'), findsOneWidget);
    expect(find.text('Jouw keuzes & meerwerk'), findsOneWidget);
  });
}
