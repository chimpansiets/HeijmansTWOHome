import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:heijmans_two_home/data/default_maintenance_tasks.dart';
import 'package:heijmans_two_home/data/default_mjop_items.dart';
import 'package:heijmans_two_home/models/home_profile.dart';
import 'package:heijmans_two_home/models/maintenance_task.dart';
import 'package:heijmans_two_home/models/mjop_models.dart';
import 'package:heijmans_two_home/screens/budget_mjop_screen.dart';
import 'package:heijmans_two_home/screens/home_screen.dart';
import 'package:heijmans_two_home/screens/maintenance_screen.dart';
import 'package:heijmans_two_home/services/mjop_calculator.dart';
import 'package:heijmans_two_home/state/home_controller.dart';
import 'package:heijmans_two_home/theme/app_theme.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('nl_NL');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Task cost metadata & JSON serialization', () {
    test('round-trips defaultEstimatedCostEuro and handles legacy JSON without it', () {
      const taskWithCost = MaintenanceTask(
        id: 'custom_1',
        category: MaintenanceCategory.exterior,
        component: 'Airco',
        title: 'Airco reinigen',
        description: 'Jaarlijkse reiniging',
        baseIntervalDays: 365,
        intervalSummary: 'Jaarlijks',
        performer: PerformerType.specialist,
        triggerType: TriggerType.calendar,
        seasonalBundle: SeasonalBundle.spring,
        isCustom: true,
        defaultEstimatedCostEuro: 145.5,
      );

      final roundTripped = MaintenanceTask.fromJson(taskWithCost.toJson());
      expect(roundTripped.defaultEstimatedCostEuro, 145.5);

      final legacyJson = Map<String, dynamic>.from(taskWithCost.toJson())
        ..remove('defaultEstimatedCostEuro');
      final fromLegacy = MaintenanceTask.fromJson(legacyJson);
      expect(fromLegacy.defaultEstimatedCostEuro, isNull);
    });

    test('defaultMaintenanceTasks seeds expected Dutch baseline cost estimates', () {
      final byId = {for (final t in defaultMaintenanceTasks) t.id: t};
      expect(byId['vent_wtw_filter_replace']?.defaultEstimatedCostEuro, 40);
      expect(byId['vent_wtw_unit_service']?.defaultEstimatedCostEuro, 160);
      expect(byId['vent_ducts_deep_clean']?.defaultEstimatedCostEuro, 350);
      expect(byId['heat_pump_tech_service']?.defaultEstimatedCostEuro, 225);
      expect(byId['heat_hybrid_boiler']?.defaultEstimatedCostEuro, 160);
      expect(byId['solar_panels_clean']?.defaultEstimatedCostEuro, 95);
      expect(byId['water_softener_salt']?.defaultEstimatedCostEuro, 12);
      expect(byId['water_quooker_cube']?.defaultEstimatedCostEuro, 95);
      expect(byId['water_quooker_hitac']?.defaultEstimatedCostEuro, 70);
      expect(byId['water_quooker_reservoir']?.defaultEstimatedCostEuro, 180);
      expect(byId['roof_sedum_regular']?.defaultEstimatedCostEuro, 45);
      expect(byId['ext_paint_full']?.defaultEstimatedCostEuro, 3500);
      expect(byId['ext_terrace_clean']?.defaultEstimatedCostEuro, 30);
      expect(byId['safe_fire_extinguisher']?.defaultEstimatedCostEuro, 45);
      expect(byId['heat_outdoor_clear']?.defaultEstimatedCostEuro, isNull);
    });
  });

  group('MJOP models & default capital items', () {
    test('MjopCapitalItem round-trips JSON with all optional fields', () {
      const item = MjopCapitalItem(
        id: 'custom_fence',
        title: 'Schutting vernieuwen',
        category: MaintenanceCategory.exterior,
        estimatedCostEuro: 2500,
        targetYear: 2033,
        recurrenceYears: 15,
        notes: 'Hardhouten palen met schermen',
        isCustom: true,
      );

      final decoded = MjopCapitalItem.fromJson(item.toJson());
      expect(decoded.id, 'custom_fence');
      expect(decoded.title, 'Schutting vernieuwen');
      expect(decoded.category, MaintenanceCategory.exterior);
      expect(decoded.estimatedCostEuro, 2500);
      expect(decoded.targetYear, 2033);
      expect(decoded.recurrenceYears, 15);
      expect(decoded.notes, 'Hardhouten palen met schermen');
      expect(decoded.isCustom, isTrue);
    });

    test('default capital items respect profile toggles and disabledIds', () {
      final base = HomeProfile.initial();
      final allActive = activeDefaultMjopItemsFor(base);
      expect(allActive.map((i) => i.id), containsAll([
        'cap_pv_inverter',
        'cap_wtw_fan_parts',
        'cap_heatpump_parts',
        'cap_sealant_bathroom',
      ]));

      final noSolarOrWtw = base.copyWith(hasSolarPanels: false, hasWtw: false);
      final filtered = activeDefaultMjopItemsFor(
        noSolarOrWtw,
        disabledIds: {'cap_heatpump_parts'},
      );
      expect(filtered.map((i) => i.id).toList(), ['cap_sealant_bathroom']);
    });
  });

  group('MjopCalculator', () {
    const calculator = MjopCalculator();

    EvaluatedMaintenanceTask makeEval(
      MaintenanceTask task, {
      required int intervalDays,
      required DateTime nextDue,
    }) {
      return EvaluatedMaintenanceTask(
        task: task,
        effectiveIntervalDays: intervalDays,
        effectiveIntervalLabel: task.intervalSummary,
        dynamicReason: null,
        lastCompletedAt: null,
        nextDueDate: nextDue,
        urgency: TaskUrgency.upcoming,
        logs: const [],
      );
    }

    test('aggregates annual spend by year and category', () {
      final refDate = DateTime(2026, 6, 15);
      final profile = HomeProfile.initial().copyWith(
        deliveryDate: DateTime(2025, 1, 10),
      );
      final logsByTaskId = <String, List<MaintenanceLogEntry>>{
        'heat_pump_tech_service': [
          MaintenanceLogEntry(
            id: 'log_1',
            completedAt: DateTime(2026, 3, 12),
            performedBy: 'Erkend monteur',
            costEuro: 185.00,
          ),
          MaintenanceLogEntry(
            id: 'log_old',
            completedAt: DateTime(2025, 4, 2),
            performedBy: 'Erkend monteur',
            costEuro: 210.00,
          ),
        ],
        'vent_wtw_filter_replace': [
          MaintenanceLogEntry(
            id: 'log_2',
            completedAt: DateTime(2026, 5, 1),
            performedBy: 'Bewoner',
            costEuro: 48.50,
          ),
        ],
      };

      final overview2026 = calculator.compute(
        evaluatedTasks: const [],
        allKnownTasks: defaultMaintenanceTasks,
        logsByTaskId: logsByTaskId,
        taskCostOverrides: const {},
        capitalItems: const [],
        profile: profile,
        selectedYear: 2026,
        referenceDate: refDate,
      );

      expect(overview2026.annualSpendTotalEuro, closeTo(233.50, 0.001));
      expect(overview2026.availableYears, [2026, 2025]);
      expect(overview2026.spendByCategory.length, 2);
      expect(
        overview2026.spendByCategory[0].category,
        MaintenanceCategory.heating,
      );
      expect(overview2026.spendByCategory[0].totalEuro, closeTo(185.00, 0.001));
      expect(
        overview2026.spendByCategory[1].category,
        MaintenanceCategory.ventilation,
      );
      expect(overview2026.spendByCategory[1].totalEuro, closeTo(48.50, 0.001));

      final overviewEmpty = calculator.compute(
        evaluatedTasks: const [],
        allKnownTasks: defaultMaintenanceTasks,
        logsByTaskId: logsByTaskId,
        taskCostOverrides: const {},
        capitalItems: const [],
        profile: profile,
        selectedYear: 2024,
        referenceDate: refDate,
      );
      expect(overviewEmpty.annualSpendTotalEuro, 0);
      expect(overviewEmpty.spendByCategory, isEmpty);
    });

    test('projects 10 years with grouped dynamic intervals, overrides, and capital items', () {
      final refDate = DateTime(2026, 1, 1);
      final deliveryDate = DateTime(2026, 1, 1);
      final profile = HomeProfile.initial().copyWith(
        deliveryDate: deliveryDate,
        nearBusyRoad: true,
        hasSolarPanels: true,
        hasWtw: true,
        hasQuooker: false,
        hasWaterSoftener: false,
      );

      final byId = {for (final t in defaultMaintenanceTasks) t.id: t};
      final evaluated = [
        // 4x/year WTW filter replacement (90 days)
        makeEval(
          byId['vent_wtw_filter_replace']!,
          intervalDays: 90,
          nextDue: deliveryDate.add(const Duration(days: 90)),
        ),
        // 2-year heat pump service
        makeEval(
          byId['heat_pump_tech_service']!,
          intervalDays: 730,
          nextDue: deliveryDate.add(const Duration(days: 730)),
        ),
        // 6-year exterior paint
        makeEval(
          byId['ext_paint_full']!,
          intervalDays: 2190,
          nextDue: deliveryDate.add(const Duration(days: 2190)),
        ),
        // Zero-cost inspection task should be skipped
        makeEval(
          byId['heat_outdoor_clear']!,
          intervalDays: 30,
          nextDue: deliveryDate.add(const Duration(days: 30)),
        ),
      ];

      final activeCapitals = activeDefaultMjopItemsFor(profile);

      final overview = calculator.compute(
        evaluatedTasks: evaluated,
        allKnownTasks: defaultMaintenanceTasks,
        logsByTaskId: const {},
        taskCostOverrides: const {'heat_pump_tech_service': 290},
        capitalItems: activeCapitals,
        profile: profile,
        selectedYear: 2026,
        referenceDate: refDate,
      );

      expect(overview.tenYearProjection.length, 10);
      expect(overview.tenYearProjection.first.year, 2026);
      expect(overview.tenYearProjection.last.year, 2035);

      // WTW filters grouped into 1 line item with 4 occurrences (4 * €40 = €160)
      final wtw2027 = overview.tenYearProjection
          .firstWhere((y) => y.year == 2027)
          .items
          .firstWhere((i) => i.id == 'vent_wtw_filter_replace');
      expect(wtw2027.occurrenceCount, 4);
      expect(wtw2027.unitCostEuro, 40);
      expect(wtw2027.totalCostEuro, 160);

      // Overridden heat pump service uses €290 every 2 years (5 occurrences across 10 years)
      final hpLines = overview.tenYearProjection
          .expand((y) => y.items)
          .where((i) => i.id == 'heat_pump_tech_service')
          .toList();
      expect(hpLines.length, 5);
      expect(hpLines.every((l) => l.unitCostEuro == 290 && l.isOverridden), isTrue);

      // Exterior painting appears in 5-7 year window (2031)
      final paintYears = overview.tenYearProjection
          .where((y) => y.items.any((i) => i.id == 'ext_paint_full'))
          .map((y) => y.year)
          .toList();
      expect(paintYears.length, 1);
      expect(paintYears.first, inInclusiveRange(2031, 2033));

      // PV inverter replacement included in the 10-year capital horizon
      final pvYears = overview.tenYearProjection
          .where((y) => y.items.any((i) => i.id == 'cap_pv_inverter'))
          .map((y) => y.year)
          .toList();
      expect(pvYears, [2035]);

      // Disabled Quooker & Waterontharder never appear
      final allItemIds = overview.tenYearProjection
          .expand((y) => y.items)
          .map((i) => i.id)
          .toSet();
      expect(allItemIds, isNot(contains('water_quooker_cube')));
      expect(allItemIds, isNot(contains('water_softener_salt')));
    });

    test('rounds recommended monthly savings up to nearest euro and handles exact €14.400', () {
      final refDate = DateTime(2026, 6, 1);
      final profile = HomeProfile.initial().copyWith(
        deliveryDate: DateTime(2026, 1, 1),
      );

      final exact = calculator.compute(
        evaluatedTasks: const [],
        allKnownTasks: const [],
        logsByTaskId: const {},
        taskCostOverrides: const {},
        capitalItems: const [
          MjopCapitalItem(
            id: 'cap_exact',
            title: 'Exact 14400',
            category: MaintenanceCategory.exterior,
            estimatedCostEuro: 14400,
            targetYear: 2030,
            isCustom: true,
          ),
        ],
        profile: profile,
        selectedYear: 2026,
        referenceDate: refDate,
      );
      expect(exact.totalTenYearEuro, 14400);
      expect(exact.recommendedMonthlySavingsEuro, 120);
      expect(exact.peakYear?.year, 2030);

      final roundedUp = calculator.compute(
        evaluatedTasks: const [],
        allKnownTasks: const [],
        logsByTaskId: const {},
        taskCostOverrides: const {},
        capitalItems: const [
          MjopCapitalItem(
            id: 'cap_plus_one',
            title: '14401',
            category: MaintenanceCategory.exterior,
            estimatedCostEuro: 14401,
            targetYear: 2030,
            isCustom: true,
          ),
        ],
        profile: profile,
        selectedYear: 2026,
        referenceDate: refDate,
      );
      expect(roundedUp.recommendedMonthlySavingsEuro, 121);
    });

    test('clamps overdue task from prior year into current year without duplicating past years', () {
      final refDate = DateTime(2026, 6, 15);
      final profile = HomeProfile.initial().copyWith(
        deliveryDate: DateTime(2020, 1, 1),
      );
      final byId = {for (final t in defaultMaintenanceTasks) t.id: t};

      final overview = calculator.compute(
        evaluatedTasks: [
          makeEval(
            byId['heat_pump_tech_service']!,
            intervalDays: 730,
            nextDue: DateTime(2022, 1, 1), // 4 years overdue
          ),
        ],
        allKnownTasks: defaultMaintenanceTasks,
        logsByTaskId: const {},
        taskCostOverrides: const {},
        capitalItems: const [],
        profile: profile,
        selectedYear: 2026,
        referenceDate: refDate,
      );

      final year2026 = overview.tenYearProjection.firstWhere(
        (y) => y.year == 2026,
      );
      expect(year2026.items.length, 1);
      expect(year2026.items.first.occurrenceCount, 1);
      expect(year2026.items.first.totalCostEuro, 225);
    });

    test('setting a task cost override to 0 excludes it from MJOP projections', () {
      final refDate = DateTime(2026, 1, 1);
      final profile = HomeProfile.initial().copyWith(deliveryDate: refDate);
      final byId = {for (final t in defaultMaintenanceTasks) t.id: t};

      final overview = calculator.compute(
        evaluatedTasks: [
          makeEval(
            byId['solar_panels_clean']!,
            intervalDays: 365,
            nextDue: DateTime(2026, 4, 1),
          ),
        ],
        allKnownTasks: defaultMaintenanceTasks,
        logsByTaskId: const {},
        taskCostOverrides: const {'solar_panels_clean': 0},
        capitalItems: const [],
        profile: profile,
        selectedYear: 2026,
        referenceDate: refDate,
      );

      expect(overview.totalTenYearEuro, 0);
      expect(overview.recommendedMonthlySavingsEuro, 0);
      expect(overview.peakYear, isNull);
    });
  });

  group('HomeController MJOP persistence & live recalculation', () {
    test('persists overrides, custom capital items, disabled defaults, and reserve', () async {
      final controller = HomeController();
      await controller.init();
      final currentYear = DateTime.now().year;

      final before = controller.computeBudgetOverview(currentYear);

      await controller.setTaskCostOverride('heat_pump_tech_service', 290);
      await controller.addCustomMjopItem(
        MjopCapitalItem(
          id: 'custom_fence',
          title: 'Schutting vernieuwen',
          category: MaintenanceCategory.exterior,
          estimatedCostEuro: 2500,
          targetYear: currentYear + 7,
          isCustom: true,
        ),
      );
      await controller.setDefaultMjopItemEnabled('cap_wtw_fan_parts', false);
      await controller.updateCurrentReserve(1750);

      final after = controller.computeBudgetOverview(currentYear);
      expect(after.totalTenYearEuro, isNot(before.totalTenYearEuro));
      expect(after.currentReserveEuro, 1750);
      expect(
        after.tenYearProjection
            .firstWhere((y) => y.year == currentYear + 7)
            .items
            .any((i) => i.id == 'custom_fence' && i.totalCostEuro == 2500),
        isTrue,
      );
      expect(
        after.tenYearProjection
            .expand((y) => y.items)
            .any((i) => i.id == 'cap_wtw_fan_parts'),
        isFalse,
      );

      // Reload fresh controller to verify SharedPreferences persistence
      final reloaded = HomeController();
      await reloaded.init();
      expect(reloaded.taskCostOverrides['heat_pump_tech_service'], 290);
      expect(reloaded.customMjopItems.length, 1);
      expect(reloaded.customMjopItems.first.title, 'Schutting vernieuwen');
      expect(reloaded.disabledDefaultMjopItemIds, contains('cap_wtw_fan_parts'));
      expect(reloaded.currentReserveEuro, 1750);

      // Update & delete custom item
      await reloaded.updateCustomMjopItem(
        reloaded.customMjopItems.first.copyWith(estimatedCostEuro: 3000),
      );
      expect(reloaded.customMjopItems.first.estimatedCostEuro, 3000);

      await reloaded.deleteCustomMjopItem('custom_fence');
      expect(reloaded.customMjopItems, isEmpty);

      // Reset override to null restores default
      await reloaded.setTaskCostOverride('heat_pump_tech_service', null);
      expect(reloaded.taskCostOverrides, isEmpty);
    });
  });

  group('BudgetMjopScreen widget tests', () {
    Widget wrapScreen(Widget child) {
      return MaterialApp(
        theme: AppTheme.lightTheme,
        home: child,
      );
    }

    testWidgets('shows € 0,00 empty state and renders logged annual spend totals', (
      WidgetTester tester,
    ) async {
      final controller = HomeController();
      await controller.init();

      await tester.pumpWidget(
        wrapScreen(BudgetMjopScreen(controller: controller)),
      );
      await tester.pumpAndSettle();

      // Empty state for current year
      expect(find.text('€ 0,00'), findsOneWidget);
      expect(
        find.textContaining('Geen uitgaven vastgelegd'),
        findsOneWidget,
      );

      // Log two maintenance costs in current year
      final now = DateTime.now();
      await controller.completeTask(
        taskId: 'heat_pump_tech_service',
        performedBy: 'Erkend monteur',
        completedAt: DateTime(now.year, 3, 10),
        costEuro: 185.00,
      );
      await controller.completeTask(
        taskId: 'vent_wtw_filter_replace',
        performedBy: 'Bewoner',
        completedAt: DateTime(now.year, 5, 4),
        costEuro: 48.50,
      );
      await tester.pumpAndSettle();

      expect(find.text('€ 233,50'), findsOneWidget);
      expect(find.text('Verwarming & Warmtepomp'), findsOneWidget);
      expect(find.text('€ 185,00'), findsWidgets);
      expect(find.text('Ventilatie'), findsOneWidget);
      expect(find.text('€ 48,50'), findsWidgets);
    });

    testWidgets('allows overriding a task cost estimate and adding/deleting a custom MJOP item', (
      WidgetTester tester,
    ) async {
      final controller = HomeController();
      await controller.init();
      final currentYear = DateTime.now().year;

      await tester.pumpWidget(
        wrapScreen(
          BudgetMjopScreen(controller: controller, initialTabIndex: 1),
        ),
      );
      await tester.pumpAndSettle();

      // Verify monthly reserve hero card renders
      expect(find.text('Onderhoudsspaarpot (aanbevolen)'), findsOneWidget);
      expect(find.textContaining('/ maand'), findsOneWidget);

      final initialTotal = controller
          .computeBudgetOverview(currentYear)
          .totalTenYearEuro;

      // Tap a bar for a year that contains heat_pump_tech_service, or scroll to it
      final hpYear = controller
          .computeBudgetOverview(currentYear)
          .tenYearProjection
          .firstWhere(
            (y) => y.items.any((i) => i.id == 'heat_pump_tech_service'),
          )
          .year;

      await tester.tap(find.byKey(ValueKey('mjop_bar_$hpYear')));
      await tester.pumpAndSettle();

      // Tap heat pump service item to override estimate from €225 to €290
      final verticalScrollable = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      final hpFinder = find.text('Volledige technische onderhoudsbeurt warmtepomp');
      await tester.scrollUntilVisible(
        hpFinder,
        200,
        scrollable: verticalScrollable,
      );
      await tester.tap(hpFinder);
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextFormField).first, '290');
      await tester.tap(find.text('Richtprijs opslaan'));
      await tester.pumpAndSettle();

      expect(controller.taskCostOverrides['heat_pump_tech_service'], 290);
      expect(find.text('€ 290'), findsWidgets);
      expect(
        controller.computeBudgetOverview(currentYear).totalTenYearEuro,
        greaterThan(initialTotal),
      );

      // Clear year filter back to all years
      await tester.scrollUntilVisible(
        find.text('Alle jaren'),
        -200,
        scrollable: verticalScrollable,
      );
      await tester.tap(find.text('Alle jaren'));
      await tester.pumpAndSettle();

      // Add a custom MJOP item via FAB
      await tester.tap(find.text('MJOP-post toevoegen'));
      await tester.pumpAndSettle();

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Schutting vernieuwen');
      await tester.enterText(fields.at(1), '2500');
      await tester.tap(find.text('Toevoegen'));
      await tester.pumpAndSettle();

      expect(controller.customMjopItems.length, 1);
      final customYear = controller.customMjopItems.first.targetYear!;

      // Filter to the custom item's year and verify it renders with € 2.500
      final customBar = find.byKey(ValueKey('mjop_bar_$customYear'));
      await tester.scrollUntilVisible(
        customBar,
        -200,
        scrollable: verticalScrollable,
      );
      await tester.tap(customBar);
      await tester.pumpAndSettle();

      final fenceFinder = find.text('Schutting vernieuwen');
      await tester.scrollUntilVisible(
        fenceFinder,
        200,
        scrollable: verticalScrollable,
      );
      expect(fenceFinder, findsOneWidget);
      expect(find.text('€ 2.500'), findsWidgets);

      // Tap custom item and delete it
      await tester.tap(fenceFinder);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Verwijderen'));
      await tester.pumpAndSettle();

      expect(controller.customMjopItems, isEmpty);
    });

    testWidgets('navigates to BudgetMjopScreen from HomeScreen and MaintenanceScreen', (
      WidgetTester tester,
    ) async {
      final controller = HomeController();
      await controller.init();

      // From HomeScreen (Overzicht)
      await tester.pumpWidget(
        wrapScreen(
          HomeScreen(controller: controller, onNavigateToTab: (_) {}),
        ),
      );
      await tester.pumpAndSettle();

      final homeEntry = find.text('Onderhoudsbudget & MJOP');
      await tester.scrollUntilVisible(homeEntry, 200);
      await tester.tap(homeEntry);
      await tester.pumpAndSettle();

      expect(find.byType(BudgetMjopScreen), findsOneWidget);
      expect(find.text('Budget & MJOP'), findsOneWidget);

      // From MaintenanceScreen (Onderhoud)
      await tester.pumpWidget(
        MaterialApp(
          key: const ValueKey('maintenance_nav_test'),
          theme: AppTheme.lightTheme,
          home: MaintenanceScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.savings_outlined));
      await tester.pumpAndSettle();

      expect(find.byType(BudgetMjopScreen), findsOneWidget);
      expect(find.text('Meerjarenplan (MJOP)'), findsOneWidget);
    });
  });
}
