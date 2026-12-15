import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:heijmans_two_home/models/home_profile.dart';
import 'package:heijmans_two_home/models/maintenance_task.dart';
import 'package:heijmans_two_home/models/seasonal_walkthrough_session.dart';
import 'package:heijmans_two_home/screens/home_screen.dart';
import 'package:heijmans_two_home/screens/maintenance_screen.dart';
import 'package:heijmans_two_home/screens/seasonal_walkthrough_screen.dart';
import 'package:heijmans_two_home/services/home_repository.dart';
import 'package:heijmans_two_home/state/home_controller.dart';
import 'package:heijmans_two_home/theme/app_theme.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('nl_NL');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('SeasonalWalkthroughSession model', () {
    test('serializes and deserializes via JSON preserving all fields', () {
      final startedAt = DateTime(2026, 4, 12, 9, 30);
      final original = SeasonalWalkthroughSession(
        season: SeasonalBundle.spring,
        taskIds: const ['t1', 't2', 't3', 't4'],
        currentIndex: 2,
        completedTaskIds: const ['t1'],
        skippedTaskIds: const ['t2'],
        sessionTotalCostEuro: 34.5,
        startedAt: startedAt,
      );

      final roundTripped = SeasonalWalkthroughSession.fromJson(
        original.toJson(),
      );

      expect(roundTripped.season, SeasonalBundle.spring);
      expect(roundTripped.taskIds, ['t1', 't2', 't3', 't4']);
      expect(roundTripped.currentIndex, 2);
      expect(roundTripped.completedTaskIds, ['t1']);
      expect(roundTripped.skippedTaskIds, ['t2']);
      expect(roundTripped.sessionTotalCostEuro, 34.5);
      expect(roundTripped.startedAt, startedAt);
      expect(roundTripped.currentTaskId, 't3');
      expect(roundTripped.displayStepNumber, 3);
      expect(roundTripped.isFinished, isFalse);
    });

    test('computes progress, completion, copyWith, and stale threshold', () {
      final startedAt = DateTime(2026, 4, 1, 10, 0);
      final session = SeasonalWalkthroughSession(
        season: SeasonalBundle.autumn,
        taskIds: const ['a', 'b', 'c', 'd'],
        currentIndex: 2,
        completedTaskIds: const ['a'],
        skippedTaskIds: const ['b'],
        sessionTotalCostEuro: 12.0,
        startedAt: startedAt,
      );

      expect(session.totalTasks, 4);
      expect(session.completedCount, 1);
      expect(session.skippedCount, 1);
      expect(session.processedCount, 2);
      expect(session.progress, closeTo(0.5, 0.0001));
      expect(session.isStale(startedAt.add(const Duration(days: 45))), isFalse);
      expect(session.isStale(startedAt.add(const Duration(days: 46))), isTrue);

      final finished = session.copyWith(
        currentIndex: 4,
        completedTaskIds: const ['a', 'c', 'd'],
        sessionTotalCostEuro: 40.0,
      );
      expect(finished.isFinished, isTrue);
      expect(finished.currentTaskId, isNull);
      expect(finished.progress, closeTo(1.0, 0.0001));
      expect(finished.sessionTotalCostEuro, 40.0);
    });
  });

  group('HomeRepository activeWalkthrough persistence', () {
    test('loads legacy state cleanly when activeWalkthrough key is absent', () async {
      final legacyPayload = {
        'profile': HomeProfile.initial().toJson(),
        'logsByTaskId': <String, dynamic>{},
        'usageByTaskId': <String, dynamic>{},
        'customTasks': <dynamic>[],
        'dossierDocuments': <dynamic>[],
        'installations': <dynamic>[],
      };
      SharedPreferences.setMockInitialValues({
        'heijmans_two_home_state_v1': jsonEncode(legacyPayload),
      });

      final repo = HomeRepository();
      final loaded = await repo.load();

      expect(loaded, isNotNull);
      expect(loaded!.activeWalkthrough, isNull);
    });

    test('persists and reloads activeWalkthrough when present', () async {
      final repo = HomeRepository();
      final startedAt = DateTime(2026, 4, 15, 11, 0);
      final walkthrough = SeasonalWalkthroughSession(
        season: SeasonalBundle.autumn,
        taskIds: const ['ext_gutters_roofs', 'ext_outdoor_tap'],
        currentIndex: 1,
        completedTaskIds: const ['ext_gutters_roofs'],
        skippedTaskIds: const [],
        sessionTotalCostEuro: 15.75,
        startedAt: startedAt,
      );

      await repo.save(
        PersistedHomeState(
          profile: HomeProfile.initial(),
          logsByTaskId: const {},
          usageByTaskId: const {},
          customTasks: const [],
          dossierDocuments: const [],
          installations: const [],
          activeWalkthrough: walkthrough,
        ),
      );

      final reloaded = await repo.load();
      expect(reloaded, isNotNull);
      expect(reloaded!.activeWalkthrough, isNotNull);
      expect(reloaded.activeWalkthrough!.season, SeasonalBundle.autumn);
      expect(reloaded.activeWalkthrough!.currentIndex, 1);
      expect(reloaded.activeWalkthrough!.completedTaskIds, ['ext_gutters_roofs']);
      expect(reloaded.activeWalkthrough!.sessionTotalCostEuro, 15.75);
      expect(reloaded.activeWalkthrough!.startedAt, startedAt);
    });
  });

  group('HomeController seasonal walkthrough orchestration', () {
    test('orders DIY tasks before professional tasks and respects profile flags', () async {
      final controller = HomeController();
      await controller.init();
      // Add an overdue specialist spring task to verify DIY-first ordering
      await controller.addCustomTask(
        const MaintenanceTask(
          id: 'custom_pro_spring',
          category: MaintenanceCategory.heating,
          component: 'Pro voorjaarscheck',
          title: 'Zspecialist voorjaarscontrole',
          description: 'Uitgevoerd door erkend monteur.',
          baseIntervalDays: 1,
          intervalSummary: 'Jaarlijks',
          performer: PerformerType.certifiedTech,
          triggerType: TriggerType.calendar,
          seasonalBundle: SeasonalBundle.spring,
          isCustom: true,
        ),
      );

      final session = await controller.startSeasonalWalkthrough(
        SeasonalBundle.spring,
      );
      expect(session, isNotNull);
      expect(session!.taskIds, contains('roof_sedum_regular'));
      expect(session.taskIds, contains('solar_panels_clean'));
      expect(session.taskIds, isNot(contains('water_quooker_perlator')));

      // Every DIY task must appear before the non-DIY task
      final proIndex = session.taskIds.indexOf('custom_pro_spring');
      expect(proIndex, session.taskIds.length - 1);
      for (var i = 0; i < proIndex; i++) {
        final task = controller.findTaskById(session.taskIds[i])!.task;
        expect(task.performer.isDiy, isTrue);
      }
    });

    test('completeCurrentWalkthroughTask delegates to completeTask and accumulates cost', () async {
      final controller = HomeController();
      await controller.init();
      await controller.startSeasonalWalkthrough(SeasonalBundle.spring);

      final firstTaskId = controller.activeWalkthrough!.currentTaskId!;
      final beforeDueDate = controller.findTaskById(firstTaskId)!.nextDueDate;
      final beforeDocCount = controller.documentsForTask(firstTaskId).length;

      await controller.completeCurrentWalkthroughTask(
        notes: 'Nieuwe WTW-filters geplaatst',
        costEuro: 24.50,
        saveToDossier: true,
      );

      final evaluatedAfter = controller.findTaskById(firstTaskId)!;
      expect(evaluatedAfter.logs.length, 1);
      expect(evaluatedAfter.logs.first.costEuro, 24.50);
      expect(evaluatedAfter.logs.first.notes, 'Nieuwe WTW-filters geplaatst');
      expect(
        controller.documentsForTask(firstTaskId).length,
        beforeDocCount + 1,
      );
      if (beforeDueDate != null && evaluatedAfter.nextDueDate != null) {
        expect(
          evaluatedAfter.nextDueDate!.isAfter(beforeDueDate) ||
              evaluatedAfter.nextDueDate!.isAtSameMomentAs(beforeDueDate),
          isTrue,
        );
      }

      final session = controller.activeWalkthrough!;
      expect(session.currentIndex, 1);
      expect(session.completedTaskIds, [firstTaskId]);
      expect(session.sessionTotalCostEuro, 24.50);
    });

    test('skip, back navigation, revisit skipped, and clearWalkthrough work cleanly', () async {
      final controller = HomeController();
      await controller.init();
      await controller.startSeasonalWalkthrough(SeasonalBundle.autumn);

      final firstId = controller.activeWalkthrough!.currentTaskId!;
      await controller.skipCurrentWalkthroughTask();

      expect(controller.findTaskById(firstId)!.logs, isEmpty);
      expect(controller.activeWalkthrough!.skippedTaskIds, [firstId]);
      expect(controller.activeWalkthrough!.currentIndex, 1);

      // Go back and verify we are on step 0 again
      await controller.previousWalkthroughTask();
      expect(controller.activeWalkthrough!.currentIndex, 0);
      expect(controller.activeWalkthrough!.currentTaskId, firstId);

      // Skip all remaining tasks to reach summary
      final total = controller.activeWalkthrough!.totalTasks;
      for (var i = 0; i < total; i++) {
        await controller.skipCurrentWalkthroughTask();
      }
      expect(controller.activeWalkthrough!.isFinished, isTrue);
      expect(controller.activeWalkthrough!.skippedCount, total);

      // Revisit skipped tasks starts from the first skipped task
      await controller.revisitSkippedWalkthroughTasks();
      expect(controller.activeWalkthrough!.isFinished, isFalse);
      expect(controller.activeWalkthrough!.currentTaskId, firstId);
      expect(controller.activeWalkthrough!.skippedTaskIds, isEmpty);

      // Clear walkthrough removes persisted session
      await controller.clearWalkthrough();
      expect(controller.activeWalkthrough, isNull);

      final reloaded = HomeController();
      await reloaded.init();
      expect(reloaded.activeWalkthrough, isNull);
    });

    test('prunes disabled tasks on profile change and expires stale sessions on init', () async {
      final controller = HomeController();
      await controller.init();
      await controller.startSeasonalWalkthrough(SeasonalBundle.spring);

      final initialTasks = List<String>.from(
        controller.activeWalkthrough!.taskIds,
      );
      expect(initialTasks, contains('roof_sedum_regular'));
      expect(initialTasks, contains('roof_sedum_herbs_mow'));

      // Advance partway through the round, then turn off sedum roof
      await controller.completeCurrentWalkthroughTask();
      await controller.updateProfile(
        controller.profile.copyWith(hasSedumRoof: false),
      );

      final pruned = controller.activeWalkthrough!;
      expect(pruned.taskIds, isNot(contains('roof_sedum_regular')));
      expect(pruned.taskIds, isNot(contains('roof_sedum_herbs_mow')));
      expect(pruned.currentIndex, lessThanOrEqualTo(pruned.taskIds.length));
      expect(controller.currentWalkthroughTask, isNotNull);

      // Persists across restart
      final resumed = HomeController();
      await resumed.init();
      expect(resumed.activeWalkthrough, isNotNull);
      expect(resumed.activeWalkthrough!.taskIds, pruned.taskIds);
      expect(resumed.activeWalkthrough!.currentIndex, pruned.currentIndex);

      // Stale session (>45 days old) is automatically expired on init
      final repo = HomeRepository();
      final savedState = (await repo.load())!;
      await repo.save(
        PersistedHomeState(
          profile: savedState.profile,
          logsByTaskId: savedState.logsByTaskId,
          usageByTaskId: savedState.usageByTaskId,
          customTasks: savedState.customTasks,
          dossierDocuments: savedState.dossierDocuments,
          installations: savedState.installations,
          activeWalkthrough: savedState.activeWalkthrough!.copyWith(
            startedAt: DateTime.now().subtract(const Duration(days: 50)),
          ),
        ),
      );

      final afterExpiry = HomeController();
      await afterExpiry.init();
      expect(afterExpiry.activeWalkthrough, isNull);
    });
  });

  group('SeasonalWalkthroughScreen widget flow', () {
    testWidgets(
      'completes task with cost/notes, highlights warningTip, skips, and renders summary',
      (WidgetTester tester) async {
        final controller = HomeController();
        await controller.init();
        await controller.startSeasonalWalkthrough(SeasonalBundle.spring);
        final total = controller.activeWalkthrough!.totalTasks;
        final firstTaskId = controller.activeWalkthrough!.currentTaskId!;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: SeasonalWalkthroughScreen(
              controller: controller,
              season: SeasonalBundle.spring,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Stap 1 van $total'), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsOneWidget);

        // Enter note and comma-decimal cost on step 1, then complete
        await tester.enterText(
          find.widgetWithText(TextField, 'Notitie'),
          'Nieuwe WTW-filters geplaatst',
        );
        await tester.enterText(
          find.widgetWithText(TextField, 'Kosten in €'),
          '24,50',
        );
        await tester.tap(find.text('Afvinken & volgende'));
        await tester.pumpAndSettle();

        expect(find.text('Stap 2 van $total'), findsOneWidget);
        final loggedTask = controller.findTaskById(firstTaskId)!;
        expect(loggedTask.logs.length, 1);
        expect(loggedTask.logs.first.costEuro, 24.50);
        expect(loggedTask.logs.first.notes, 'Nieuwe WTW-filters geplaatst');

        // Walk through remaining steps: verify warningTip appears on tasks that define one,
        // and skip every remaining step to reach the summary.
        var sawWarningBanner = false;
        final secondTaskId = controller.activeWalkthrough!.currentTaskId!;
        for (var i = 1; i < total; i++) {
          final currentTask = controller.currentWalkthroughTask!.task;
          if (currentTask.warningTip != null) {
            sawWarningBanner = true;
            expect(find.text('Let op'), findsOneWidget);
            expect(find.text(currentTask.warningTip!), findsOneWidget);
          }
          await tester.tap(find.text('Overslaan'));
          await tester.pumpAndSettle();
        }
        expect(sawWarningBanner, isTrue);
        expect(controller.findTaskById(secondTaskId)!.logs, isEmpty);

        // Summary view is displayed
        expect(find.text('Voorjaarsronde afgerond!'), findsOneWidget);
        expect(find.text('€ 24,50'), findsOneWidget);
        expect(find.text('${controller.healthScore}%'), findsOneWidget);
        expect(
          find.text('Overgeslagen taken (${total - 1})'),
          findsOneWidget,
        );

        // Scroll to revisit button and tap it
        await tester.ensureVisible(find.text('Overgeslagen taken bekijken'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Overgeslagen taken bekijken'));
        await tester.pumpAndSettle();

        expect(controller.activeWalkthrough!.isFinished, isFalse);
        expect(controller.activeWalkthrough!.currentTaskId, secondTaskId);

        // Complete remaining skipped tasks to return to summary, then tap Klaar
        while (!controller.activeWalkthrough!.isFinished) {
          await tester.tap(find.text('Afvinken & volgende'));
          await tester.pumpAndSettle();
        }
        expect(find.text('Voorjaarsronde afgerond!'), findsOneWidget);
        expect(find.text('Klaar'), findsOneWidget);

        await tester.tap(find.text('Klaar'));
        await tester.pumpAndSettle();
        expect(controller.activeWalkthrough, isNull);
      },
    );
  });

  group('Seasonal walkthrough entry points', () {
    testWidgets(
      'launches and resumes walkthrough from HomeScreen Seizoensbundeling card',
      (WidgetTester tester) async {
        final controller = HomeController();
        await controller.init();
        await controller.completeOnboarding(controller.profile);

        final now = DateTime.now();
        final activeSeason = (now.month >= 2 && now.month <= 7)
            ? SeasonalBundle.spring
            : SeasonalBundle.autumn;
        final expectedStartLabel = activeSeason == SeasonalBundle.spring
            ? 'Start voorjaarsronde'
            : 'Start najaarsronde';

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: AnimatedBuilder(
              animation: controller,
              builder: (context, _) =>
                  HomeScreen(controller: controller, onNavigateToTab: (_) {}),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.scrollUntilVisible(
          find.text(expectedStartLabel),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(find.text(expectedStartLabel));
        await tester.pumpAndSettle();
        expect(find.text(expectedStartLabel), findsOneWidget);

        // Launch walkthrough
        await tester.tap(find.text(expectedStartLabel));
        await tester.pumpAndSettle();

        final total = controller.activeWalkthrough!.totalTasks;
        expect(find.text('Stap 1 van $total'), findsOneWidget);

        // Complete step 1 and close walkthrough
        await tester.tap(find.text('Afvinken & volgende'));
        await tester.pumpAndSettle();
        expect(find.text('Stap 2 van $total'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();

        // Back on HomeScreen: button now shows resume label
        final resumeLabel = 'Hervat ronde (1/$total)';
        await tester.ensureVisible(find.text(resumeLabel));
        await tester.pumpAndSettle();
        expect(find.text(resumeLabel), findsOneWidget);

        // Tap resume and verify we reopen at step 2
        await tester.tap(find.text(resumeLabel));
        await tester.pumpAndSettle();
        expect(find.text('Stap 2 van $total'), findsOneWidget);
      },
    );

    testWidgets(
      'launches and resumes walkthrough from MaintenanceScreen Seizoenen view',
      (WidgetTester tester) async {
        final controller = HomeController();
        await controller.init();
        await controller.completeOnboarding(controller.profile);

        // Pre-seed an in-progress autumn walkthrough with 2 tasks completed
        await controller.startSeasonalWalkthrough(SeasonalBundle.autumn);
        final autumnTotal = controller.activeWalkthrough!.totalTasks;
        await controller.completeCurrentWalkthroughTask();
        await controller.completeCurrentWalkthroughTask();

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.lightTheme,
            home: AnimatedBuilder(
              animation: controller,
              builder: (context, _) =>
                  MaintenanceScreen(controller: controller),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Seizoenen view
        await tester.tap(find.text('Seizoenen'));
        await tester.pumpAndSettle();

        // Spring shows Start ronde
        expect(find.text('Start ronde'), findsOneWidget);

        // Scroll to Autumn section and verify Hervat ronde (2/N)
        final resumeLabel = 'Hervat ronde (2/$autumnTotal)';
        await tester.scrollUntilVisible(
          find.text(resumeLabel),
          300,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.ensureVisible(find.text(resumeLabel));
        await tester.pumpAndSettle();
        expect(find.text(resumeLabel), findsOneWidget);

        // Tap Hervat ronde and verify it resumes at step 3
        await tester.tap(find.text(resumeLabel));
        await tester.pumpAndSettle();
        expect(find.text('Stap 3 van $autumnTotal'), findsOneWidget);
        expect(find.text('Najaarsronde'), findsOneWidget);
      },
    );
  });
}
