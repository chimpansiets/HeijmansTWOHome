import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_latest;
import 'package:timezone/timezone.dart' as tz;

import 'package:heijmans_two_home/main.dart';
import 'package:heijmans_two_home/models/dossier_item.dart';
import 'package:heijmans_two_home/models/home_profile.dart';
import 'package:heijmans_two_home/models/maintenance_task.dart';
import 'package:heijmans_two_home/screens/maintenance_screen.dart';
import 'package:heijmans_two_home/screens/profile_screen.dart';
import 'package:heijmans_two_home/services/ics_export_service.dart';
import 'package:heijmans_two_home/services/notification_scheduler_service.dart';
import 'package:heijmans_two_home/services/timezone_initializer.dart';
import 'package:heijmans_two_home/state/home_controller.dart';
import 'package:heijmans_two_home/widgets/task_detail_sheet.dart';

class FakeNotificationClient implements LocalNotificationClient {
  FakeNotificationClient({
    this.permissionStatus = NotificationPermissionStatus.granted,
    this.requestResult,
    this.initialPayload,
  });

  NotificationPermissionStatus permissionStatus;
  NotificationPermissionStatus? requestResult;
  String? initialPayload;
  ValueChanged<String>? onTap;
  int initializeCalls = 0;
  int syncCalls = 0;
  int testNotificationCalls = 0;
  int cancelAllCalls = 0;
  List<ScheduledNotificationItem> lastSyncedPlan = const [];

  @override
  Future<void> initialize({
    required ValueChanged<String> onNotificationTap,
  }) async {
    initializeCalls++;
    onTap = onNotificationTap;
  }

  @override
  Future<String?> getInitialNotificationPayload() async => initialPayload;

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async =>
      permissionStatus;

  @override
  Future<NotificationPermissionStatus> requestPermission() async {
    permissionStatus = requestResult ?? permissionStatus;
    return permissionStatus;
  }

  @override
  Future<void> syncPlan(List<ScheduledNotificationItem> plan) async {
    syncCalls++;
    lastSyncedPlan = List.unmodifiable(plan);
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
    lastSyncedPlan = const [];
  }

  @override
  Future<void> showTestNotification() async {
    testNotificationCalls++;
  }

  @override
  Future<bool> openSystemSettings() async => true;

  void simulateTap(String payload) {
    onTap?.call(payload);
  }
}

EvaluatedMaintenanceTask _makeEvaluatedTask({
  required String id,
  String component = 'Installatie',
  String title = 'Onderhoud uitvoeren',
  MaintenanceCategory category = MaintenanceCategory.heating,
  int intervalDays = 180,
  SeasonalBundle bundle = SeasonalBundle.none,
  TriggerType triggerType = TriggerType.calendar,
  bool warrantyRequired = false,
  DateTime? nextDueDate,
  String? warningTip,
}) {
  return EvaluatedMaintenanceTask(
    task: MaintenanceTask(
      id: id,
      category: category,
      component: component,
      title: title,
      description: 'Beschrijving voor $title',
      baseIntervalDays: intervalDays,
      intervalSummary: intervalDays == 0 ? 'Op signaal' : 'Elke $intervalDays dagen',
      performer: PerformerType.resident,
      triggerType: triggerType,
      seasonalBundle: bundle,
      warrantyRequired: warrantyRequired,
      warningTip: warningTip,
    ),
    effectiveIntervalDays: intervalDays,
    effectiveIntervalLabel:
        intervalDays == 0 ? 'Op signaal' : 'Elke $intervalDays dagen',
    dynamicReason: null,
    lastCompletedAt: null,
    nextDueDate: nextDueDate,
    urgency: nextDueDate == null ? TaskUrgency.onSignal : TaskUrgency.upcoming,
    logs: const [],
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('nl_NL');
  });

  group('NotificationPlanBuilder', () {
    const builder = NotificationPlanBuilder();

    test('schedules 6 first-Monday 10:00 smoke alarm reminders when enabled', () {
      final profile = HomeProfile.initial().copyWith(
        monthlySmokeAlarmReminder: true,
        bundleSeasonalReminders: true,
      );
      // 2027-01-04 is a Monday. At 09:00 it is still in the future -> included.
      final now = DateTime(2027, 1, 4, 9, 0);

      final plan = builder.build(
        profile: profile,
        tasks: const [],
        documents: const [],
        now: now,
      );

      final smokeItems = plan
          .where((item) => item.payload == 'task:safe_smoke_detectors')
          .toList();
      expect(smokeItems, hasLength(6));
      for (final item in smokeItems) {
        expect(item.title, 'Rookmelders testen');
        expect(item.channel, NotificationChannelKind.safety);
        expect(item.scheduledAt.weekday, DateTime.monday);
        expect(item.scheduledAt.day, lessThanOrEqualTo(7));
        expect(item.scheduledAt.hour, 10);
        expect(item.scheduledAt.minute, 0);
      }
      expect(smokeItems.first.scheduledAt, DateTime(2027, 1, 4, 10, 0));
      expect(smokeItems[1].scheduledAt, DateTime(2027, 2, 1, 10, 0));

      // After 10:00 on the 1st Monday, the current month is skipped.
      final planAfter = builder.build(
        profile: profile,
        tasks: const [],
        documents: const [],
        now: DateTime(2027, 1, 4, 10, 1),
      );
      final smokeAfter = planAfter
          .where((item) => item.payload == 'task:safe_smoke_detectors')
          .toList();
      expect(smokeAfter.first.scheduledAt, DateTime(2027, 2, 1, 10, 0));
    });

    test('omits smoke alarm reminders when monthlySmokeAlarmReminder is disabled', () {
      final profile = HomeProfile.initial().copyWith(
        monthlySmokeAlarmReminder: false,
        bundleSeasonalReminders: true,
      );

      final plan = builder.build(
        profile: profile,
        tasks: const [],
        documents: const [],
        now: DateTime(2027, 1, 1, 8, 0),
      );

      expect(
        plan.where((item) => item.payload == 'task:safe_smoke_detectors'),
        isEmpty,
      );
    });

    test('bundles seasonal tasks into spring and autumn summary notifications when enabled', () {
      final profile = HomeProfile.initial().copyWith(
        monthlySmokeAlarmReminder: false,
        bundleSeasonalReminders: true,
      );
      final springTasks = List.generate(
        6,
        (i) => _makeEvaluatedTask(
          id: 'spring_$i',
          component: 'Buiten $i',
          title: 'Voorjaarstaak $i',
          bundle: SeasonalBundle.spring,
          nextDueDate: DateTime(2027, 4, 10 + i),
        ),
      );
      final autumnTask = _makeEvaluatedTask(
        id: 'autumn_0',
        component: 'Dakgoot',
        title: 'Dakgoten reinigen',
        bundle: SeasonalBundle.autumn,
        nextDueDate: DateTime(2027, 10, 20),
      );

      final plan = builder.build(
        profile: profile,
        tasks: [...springTasks, autumnTask],
        documents: const [],
        now: DateTime(2027, 1, 15, 9, 0),
      );

      expect(plan, hasLength(2));
      expect(plan[0].title, 'Voorjaarsronde klaar (6 taken)');
      expect(plan[0].payload, 'season:spring');
      expect(plan[0].scheduledAt, DateTime(2027, 3, 15, 9, 30));
      expect(plan[1].title, 'Najaarsronde klaar (1 taak)');
      expect(plan[1].payload, 'season:autumn');
      expect(plan[1].scheduledAt, DateTime(2027, 10, 15, 9, 30));
    });

    test('schedules individual reminders for calendar tasks when bundling is disabled', () {
      final profile = HomeProfile.initial().copyWith(
        monthlySmokeAlarmReminder: false,
        bundleSeasonalReminders: false,
      );
      final tasks = [
        _makeEvaluatedTask(
          id: 'spring_1',
          component: 'Dakgoot',
          title: 'Dakgoten reinigen',
          bundle: SeasonalBundle.spring,
          nextDueDate: DateTime(2027, 4, 12),
        ),
        _makeEvaluatedTask(
          id: 'spring_2',
          component: 'Zonnepanelen',
          title: 'Zonnepanelen reinigen',
          bundle: SeasonalBundle.spring,
          nextDueDate: DateTime(2027, 5, 1),
        ),
        _makeEvaluatedTask(
          id: 'signal_only',
          component: 'WTW',
          title: 'Signaaltaak',
          intervalDays: 0,
          triggerType: TriggerType.signal,
          nextDueDate: null,
        ),
      ];

      final plan = builder.build(
        profile: profile,
        tasks: tasks,
        documents: const [],
        now: DateTime(2027, 1, 15, 9, 0),
      );

      expect(plan.where((i) => i.payload.startsWith('season:')), isEmpty);
      expect(plan.map((i) => i.payload), ['task:spring_1', 'task:spring_2']);
      expect(plan[0].scheduledAt, DateTime(2027, 4, 12, 9, 0));
      expect(plan[1].scheduledAt, DateTime(2027, 5, 1, 9, 0));
    });

    test('shifts warranty task and dossier expiry reminders by warrantyLeadDays', () {
      final now = DateTime(2027, 1, 10, 8, 0);
      final warrantyTask = _makeEvaluatedTask(
        id: 'heat_pump_tech_service',
        component: 'Warmtepomp',
        title: 'Volledige technische onderhoudsbeurt warmtepomp',
        intervalDays: 730,
        warrantyRequired: true,
        nextDueDate: DateTime(2027, 6, 15),
      );
      final doc = DossierDocument(
        id: 'doc_heatpump_warranty',
        title: 'Garantiecertificaat Warmtepomp',
        type: DossierDocumentType.warranty,
        categoryName: 'Verwarming & Warmtepomp',
        date: DateTime(2025, 6, 15),
        warrantyUntil: DateTime(2027, 8, 1),
      );

      final plan30 = builder.build(
        profile: HomeProfile.initial().copyWith(
          monthlySmokeAlarmReminder: false,
          bundleSeasonalReminders: true,
          warrantyLeadDays: 30,
        ),
        tasks: [warrantyTask],
        documents: [doc],
        now: now,
      );
      final plan60 = builder.build(
        profile: HomeProfile.initial().copyWith(
          monthlySmokeAlarmReminder: false,
          bundleSeasonalReminders: true,
          warrantyLeadDays: 60,
        ),
        tasks: [warrantyTask],
        documents: [doc],
        now: now,
      );

      final task30 = plan30.firstWhere(
        (i) => i.payload == 'task:heat_pump_tech_service',
      );
      final task60 = plan60.firstWhere(
        (i) => i.payload == 'task:heat_pump_tech_service',
      );
      expect(task30.scheduledAt, DateTime(2027, 5, 16, 9, 0));
      expect(task60.scheduledAt, DateTime(2027, 4, 16, 9, 0));
      expect(task30.channel, NotificationChannelKind.warranty);

      final doc30 = plan30.firstWhere(
        (i) => i.payload == 'dossier:doc_heatpump_warranty',
      );
      final doc60 = plan60.firstWhere(
        (i) => i.payload == 'dossier:doc_heatpump_warranty',
      );
      expect(doc30.scheduledAt, DateTime(2027, 7, 2, 9, 0));
      expect(doc60.scheduledAt, DateTime(2027, 6, 2, 9, 0));
    });

    test('schedules tomorrow at 09:00 when already inside warranty lead window', () {
      final now = DateTime(2027, 5, 25, 14, 0);
      final taskInWindow = _makeEvaluatedTask(
        id: 'heat_pump_tech_service',
        component: 'Warmtepomp',
        title: 'Onderhoudsbeurt',
        warrantyRequired: true,
        nextDueDate: DateTime(2027, 6, 5), // 11 days away (< 30 lead days)
      );
      final overdueTask = _makeEvaluatedTask(
        id: 'overdue_warranty',
        component: 'WTW',
        title: 'Verlopen taak',
        warrantyRequired: true,
        nextDueDate: DateTime(2027, 5, 20), // overdue
      );

      final plan = builder.build(
        profile: HomeProfile.initial().copyWith(
          monthlySmokeAlarmReminder: false,
          bundleSeasonalReminders: true,
          warrantyLeadDays: 30,
        ),
        tasks: [taskInWindow, overdueTask],
        documents: const [],
        now: now,
      );

      expect(plan, hasLength(1));
      expect(plan.first.payload, 'task:heat_pump_tech_service');
      expect(plan.first.scheduledAt, DateTime(2027, 5, 26, 9, 0));
    });

    test('enforces 50-item iOS cap while prioritizing warranty items and soonest dates', () {
      final now = DateTime(2027, 1, 1, 8, 0);
      final regularTasks = List.generate(
        60,
        (i) => _makeEvaluatedTask(
          id: 'regular_$i',
          component: 'Taak $i',
          title: 'Reguliere taak $i',
          intervalDays: 60,
          nextDueDate: DateTime(2027, 1, 10 + i),
        ),
      );
      final farWarrantyTask = _makeEvaluatedTask(
        id: 'critical_warranty',
        component: 'Warmtepomp',
        title: 'Verplichte garantiebeurt',
        intervalDays: 730,
        warrantyRequired: true,
        nextDueDate: DateTime(2028, 12, 1),
      );

      final plan = builder.build(
        profile: HomeProfile.initial().copyWith(
          monthlySmokeAlarmReminder: true,
          bundleSeasonalReminders: false,
          warrantyLeadDays: 30,
        ),
        tasks: [...regularTasks, farWarrantyTask],
        documents: const [],
        now: now,
      );

      expect(plan.length, NotificationPlanBuilder.maxPendingNotifications);
      expect(
        plan.any((i) => i.payload == 'task:critical_warranty'),
        isTrue,
        reason: 'Warranty notifications must be prioritized above regular tasks',
      );
      for (var i = 1; i < plan.length; i++) {
        expect(
          !plan[i].scheduledAt.isBefore(plan[i - 1].scheduledAt),
          isTrue,
          reason: 'Final plan must be sorted chronologically',
        );
      }
    });

    test('stableNotificationId is deterministic and positive 31-bit int', () {
      final id1 = stableNotificationId('warranty_heat_pump_tech_service');
      final id2 = stableNotificationId('warranty_heat_pump_tech_service');
      final id3 = stableNotificationId('smoke_2027_01');
      expect(id1, equals(id2));
      expect(id1, isNot(equals(id3)));
      expect(id1, greaterThan(0));
      expect(id1, lessThanOrEqualTo(0x7fffffff));
    });
  });

  group('HomeController notification synchronization', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    test('syncs on init, captures cold-start payload, and reschedules on preference & task changes', () async {
      final now = DateTime(2027, 1, 10, 8, 0);
      final fakeClient = FakeNotificationClient(
        permissionStatus: NotificationPermissionStatus.granted,
        initialPayload: 'task:heat_pump_tech_service',
      );
      final controller = HomeController(
        notificationClient: fakeClient,
        notificationSyncDebounce: const Duration(milliseconds: 50),
        clock: () => now,
      );

      await controller.init();
      expect(fakeClient.initializeCalls, 1);
      expect(fakeClient.syncCalls, 1);
      expect(
        controller.pendingNotificationPayload,
        'task:heat_pump_tech_service',
      );
      expect(
        fakeClient.lastSyncedPlan.any(
          (i) => i.payload == 'task:safe_smoke_detectors',
        ),
        isTrue,
      );

      // Disabling smoke alarm cancels smoke alerts immediately.
      await controller.updateProfile(
        controller.profile.copyWith(monthlySmokeAlarmReminder: false),
      );
      expect(
        fakeClient.lastSyncedPlan.any(
          (i) => i.payload == 'task:safe_smoke_detectors',
        ),
        isFalse,
      );

      // Completing heat_pump_tech_service (730d interval) shifts its warranty reminder.
      await controller.completeTask(
        taskId: 'heat_pump_tech_service',
        performedBy: 'Erkend monteur',
        completedAt: now,
      );
      final newDue = now.add(const Duration(days: 730));
      final expected30 = DateTime(
        newDue.year,
        newDue.month,
        newDue.day - 30,
        9,
        0,
      );
      final scheduledWarranty = fakeClient.lastSyncedPlan.firstWhere(
        (i) => i.payload == 'task:heat_pump_tech_service',
      );
      expect(scheduledWarranty.scheduledAt, expected30);

      // Changing warrantyLeadDays from 30 to 60 recalculates warranty reminder.
      await controller.updateProfile(
        controller.profile.copyWith(warrantyLeadDays: 60),
      );
      final expected60 = DateTime(
        newDue.year,
        newDue.month,
        newDue.day - 60,
        9,
        0,
      );
      final shiftedWarranty = fakeClient.lastSyncedPlan.firstWhere(
        (i) => i.payload == 'task:heat_pump_tech_service',
      );
      expect(shiftedWarranty.scheduledAt, expected60);

      controller.dispose();
    });

    test('debounces rapid slider drags on updateProfile into a single sync', () async {
      final now = DateTime(2027, 1, 10, 8, 0);
      final fakeClient = FakeNotificationClient(
        permissionStatus: NotificationPermissionStatus.granted,
      );
      final controller = HomeController(
        notificationClient: fakeClient,
        notificationSyncDebounce: const Duration(milliseconds: 80),
        clock: () => now,
      );

      await controller.init();
      final initialSyncs = fakeClient.syncCalls;

      // Simulate rapid water hardness slider drags.
      for (final dh in [8.5, 9.0, 9.5, 10.0, 11.5]) {
        await controller.updateProfile(
          controller.profile.copyWith(waterHardnessDh: dh),
        );
      }

      // Not synced yet while debounce window is open.
      expect(fakeClient.syncCalls, initialSyncs);

      await Future<void>.delayed(const Duration(milliseconds: 140));
      expect(fakeClient.syncCalls, initialSyncs + 1);

      controller.dispose();
    });

    test('degrades gracefully when permission is denied and enables cleanly when granted', () async {
      final fakeClient = FakeNotificationClient(
        permissionStatus: NotificationPermissionStatus.denied,
        requestResult: NotificationPermissionStatus.granted,
      );
      final controller = HomeController(
        notificationClient: fakeClient,
        notificationSyncDebounce: Duration.zero,
      );

      await controller.init();
      expect(controller.areNotificationsActive, isFalse);
      expect(fakeClient.syncCalls, 0);

      // Persisting state still works without errors when denied.
      await controller.updateProfile(
        controller.profile.copyWith(homeName: 'Kavel 42'),
      );
      expect(controller.profile.homeName, 'Kavel 42');
      expect(fakeClient.syncCalls, 0);

      // Granting permission syncs immediately and enables test notification.
      final status = await controller.requestNotificationPermissionAndSync();
      expect(status, NotificationPermissionStatus.granted);
      expect(controller.areNotificationsActive, isTrue);
      expect(fakeClient.syncCalls, 1);

      await controller.sendTestNotification();
      expect(fakeClient.testNotificationCalls, 1);

      controller.dispose();
    });
  });

  group('IcsExportService (RFC 5545)', () {
    const icsService = IcsExportService();

    String unfold(String raw) => raw.replaceAll('\r\n ', '');

    test('escapes commas, semicolons, backslashes, and newlines per RFC 5545', () {
      const input = 'Controleer druk, ontlucht; let op: C:\\temp\r\nRegel 2\nRegel 3';
      expect(
        IcsExportService.escapeText(input),
        r'Controleer druk\, ontlucht\; let op: C:\\temp\nRegel 2\nRegel 3',
      );
    });

    test('folds lines at <= 75 UTF-8 octets without splitting multi-byte chars', () {
      final longLine =
          'DESCRIPTION:${'ëé€ '.padRight(40, 'a')}${'onderhoudsbeurt warmtepomp €150, ' * 4}';
      final folded = IcsExportService.foldLine(longLine);
      final physicalLines = folded.split('\r\n');
      expect(physicalLines.length, greaterThan(1));
      for (final line in physicalLines) {
        expect(utf8.encode(line).length, lessThanOrEqualTo(75));
      }
      expect(unfold(folded), longLine);
    });

    test('builds valid single-task .ics with CRLF, deterministic UID, warningTip, and warranty VALARM', () {
      final profile = HomeProfile.initial().copyWith(warrantyLeadDays: 60);
      final task = _makeEvaluatedTask(
        id: 'heat_pump_tech_service',
        component: 'Warmtepomp',
        title: 'Volledige technische onderhoudsbeurt warmtepomp',
        intervalDays: 730,
        warrantyRequired: true,
        nextDueDate: DateTime(2027, 12, 31),
        warningTip: 'Gebruik alleen erkend monteur; bewaar factuur, rapport.',
      );
      final now = DateTime.utc(2027, 1, 10, 9, 30, 0);

      final ics1 = icsService.buildTaskIcs(task, profile, now: now);
      final ics2 = icsService.buildTaskIcs(task, profile, now: now);

      expect(ics1, equals(ics2));
      expect(ics1.endsWith('\r\n'), isTrue);
      // Verify strictly CRLF line endings (no bare LF).
      expect(ics1.replaceAll('\r\n', '').contains('\n'), isFalse);

      // Every physical line <= 75 octets.
      for (final line in ics1.split('\r\n')) {
        expect(utf8.encode(line).length, lessThanOrEqualTo(75));
      }

      final unfolded = unfold(ics1);
      expect(unfolded, contains('BEGIN:VCALENDAR\r\n'));
      expect(unfolded, contains('VERSION:2.0\r\n'));
      expect(
        unfolded,
        contains('UID:task-heat_pump_tech_service-20271231@heijmanstwohome.nl\r\n'),
      );
      expect(unfolded, contains('DTSTART;VALUE=DATE:20271231\r\n'));
      expect(unfolded, contains('DTEND;VALUE=DATE:20280101\r\n'));
      expect(
        unfolded,
        contains(
          'SUMMARY:[Heijmans TWO] Warmtepomp: Volledige technische onderhoudsbeurt warmtepomp\r\n',
        ),
      );
      expect(
        unfolded,
        contains(r'Let op: Gebruik alleen erkend monteur\; bewaar factuur\, rapport.'),
      );
      expect(unfolded, contains('BEGIN:VALARM\r\n'));
      expect(unfolded, contains('TRIGGER:-P60D\r\n'));
      expect(unfolded, contains('END:VALARM\r\n'));
      expect(unfolded, contains('END:VCALENDAR\r\n'));
    });

    test('throws ArgumentError when exporting an Op signaal task without due date', () {
      final signalTask = _makeEvaluatedTask(
        id: 'signal_only',
        intervalDays: 0,
        triggerType: TriggerType.signal,
        nextDueDate: null,
      );
      expect(
        () => icsService.buildTaskIcs(signalTask, HomeProfile.initial()),
        throwsArgumentError,
      );
    });

    test('builds seasonal round .ics with checklist and VALARM', () {
      final profile = HomeProfile.initial().copyWith(
        bundleSeasonalReminders: true,
      );
      final springTasks = [
        _makeEvaluatedTask(
          id: 'ext_gutters_roofs',
          component: 'Dakgoten',
          title: 'Dakgoten controleren',
          bundle: SeasonalBundle.spring,
          nextDueDate: DateTime(2027, 4, 1),
        ),
        _makeEvaluatedTask(
          id: 'solar_panels_clean',
          component: 'Zonnepanelen',
          title: 'Zonnepanelen controleren',
          bundle: SeasonalBundle.spring,
          nextDueDate: DateTime(2027, 4, 15),
        ),
      ];

      final ics = icsService.buildSeasonalRoundIcs(
        season: SeasonalBundle.spring,
        tasks: springTasks,
        profile: profile,
        now: DateTime(2027, 1, 20),
      );

      final unfolded = unfold(ics);
      expect(unfolded, contains('UID:season-spring-20270315@heijmanstwohome.nl'));
      expect(unfolded, contains('SUMMARY:[Heijmans TWO] Voorjaarsronde (2 taken)'));
      expect(unfolded, contains('DTSTART;VALUE=DATE:20270315'));
      expect(unfolded, contains('Dakgoten: Dakgoten controleren'));
      expect(unfolded, contains('TRIGGER:-P7D'));
    });

    test('builds full schedule .ics excluding Op signaal tasks and expired warranties', () {
      final now = DateTime(2027, 2, 1, 10, 0);
      final profile = HomeProfile.initial().copyWith(warrantyLeadDays: 30);
      final tasks = [
        _makeEvaluatedTask(
          id: 'heat_pump_tech_service',
          component: 'Warmtepomp',
          title: 'Onderhoudsbeurt',
          warrantyRequired: true,
          nextDueDate: DateTime(2027, 5, 1),
        ),
        _makeEvaluatedTask(
          id: 'signal_only',
          component: 'WTW',
          title: 'Alleen op signaal',
          intervalDays: 0,
          triggerType: TriggerType.signal,
          nextDueDate: null,
        ),
      ];
      final docs = [
        DossierDocument(
          id: 'doc_active_warranty',
          title: 'Garantie Warmtepomp',
          type: DossierDocumentType.warranty,
          categoryName: 'Verwarming',
          date: DateTime(2025, 5, 1),
          warrantyUntil: DateTime(2030, 5, 1),
        ),
        DossierDocument(
          id: 'doc_expired_warranty',
          title: 'Oude garantie',
          type: DossierDocumentType.warranty,
          categoryName: 'Algemeen',
          date: DateTime(2020, 1, 1),
          warrantyUntil: DateTime(2026, 1, 1),
        ),
      ];

      final ics = icsService.buildFullScheduleIcs(
        tasks: tasks,
        documents: docs,
        profile: profile,
        now: now,
      );

      final unfolded = unfold(ics);
      expect(
        RegExp('BEGIN:VEVENT').allMatches(unfolded).length,
        2,
        reason: 'Only 1 scheduled task + 1 future warranty expiry should be included',
      );
      expect(unfolded, contains('task-heat_pump_tech_service-20270501@heijmanstwohome.nl'));
      expect(unfolded, contains('warranty-doc_active_warranty-20300501@heijmanstwohome.nl'));
      expect(unfolded, isNot(contains('signal_only')));
      expect(unfolded, isNot(contains('doc_expired_warranty')));
    });
  });

  group('Notification deep-link routing in AppShell', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets(
      'cold-start task: payload navigates to Onderhoud and opens TaskDetailSheet',
      (WidgetTester tester) async {
        final fakeClient = FakeNotificationClient(
          permissionStatus: NotificationPermissionStatus.granted,
          initialPayload: 'task:heat_pump_tech_service',
        );
        final controller = HomeController(
          notificationClient: fakeClient,
          notificationSyncDebounce: Duration.zero,
        );
        await controller.init();
        await controller.completeOnboarding(controller.profile);

        await tester.pumpWidget(HeijmansTwoHomeApp(controller: controller));
        await tester.pumpAndSettle();

        expect(find.byType(DraggableScrollableSheet), findsOneWidget);
        expect(
          find.text('Volledige technische onderhoudsbeurt warmtepomp'),
          findsWidgets,
        );
        expect(find.text('Belangrijk voor fabrieksgarantie'), findsOneWidget);
        expect(controller.pendingNotificationPayload, isNull);

        // Close sheet and verify runtime season: and dossier: payloads route cleanly.
        Navigator.of(
          tester.element(find.byType(DraggableScrollableSheet)),
        ).pop();
        await tester.pumpAndSettle();

        fakeClient.simulateTap('season:spring');
        await tester.pumpAndSettle();
        expect(find.textContaining('Voorjaarsronde (mrt'), findsOneWidget);

        fakeClient.simulateTap('dossier:doc_heatpump_warranty');
        await tester.pumpAndSettle();
        expect(find.text('Woningdossier'), findsOneWidget);

        controller.dispose();
      },
    );
  });

  group('Notification & .ics export UI controls', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
    });

    testWidgets(
      'ProfileScreen enables notifications, sends test alert, and exports .ics schedule',
      (WidgetTester tester) async {
        final fakeClient = FakeNotificationClient(
          permissionStatus: NotificationPermissionStatus.unknown,
          requestResult: NotificationPermissionStatus.granted,
        );
        final exported = <({String content, String fileName, String subject})>[];
        final icsService = IcsExportService(
          shareHandler: ({
            required String icsContent,
            required String fileName,
            required String subject,
          }) async {
            exported.add((
              content: icsContent,
              fileName: fileName,
              subject: subject,
            ));
          },
        );
        final controller = HomeController(
          notificationClient: fakeClient,
          icsExportService: icsService,
          notificationSyncDebounce: Duration.zero,
        );
        await controller.init();

        await tester.pumpWidget(
          MaterialApp(
            home: AnimatedBuilder(
              animation: controller,
              builder: (_, _) => ProfileScreen(controller: controller),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Scroll to Meldingen & agenda section.
        final enableFinder = find.text('Meldingen inschakelen');
        await tester.scrollUntilVisible(
          enableFinder,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();

        expect(find.text('Nog niet ingeschakeld'), findsOneWidget);
        expect(enableFinder, findsOneWidget);
        expect(find.text('Testmelding sturen'), findsNothing);

        await tester.tap(enableFinder);
        await tester.pumpAndSettle();

        expect(find.text('Actief'), findsOneWidget);
        expect(find.text('Testmelding sturen'), findsOneWidget);
        expect(fakeClient.syncCalls, 1);

        await tester.tap(find.text('Testmelding sturen'));
        await tester.pumpAndSettle();
        expect(fakeClient.testNotificationCalls, 1);

        final exportFinder = find.text('Exporteer planning naar agenda (.ics)');
        await tester.scrollUntilVisible(
          exportFinder,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(exportFinder);
        await tester.pumpAndSettle();

        expect(exported, hasLength(1));
        expect(exported.first.fileName, 'heijmans-two-onderhoud.ics');
        expect(exported.first.content, contains('BEGIN:VCALENDAR'));
        expect(exported.first.content, contains('BEGIN:VEVENT'));

        controller.dispose();
      },
    );

    testWidgets(
      'TaskDetailSheet shows Zet in agenda (.ics) only for tasks with nextDueDate',
      (WidgetTester tester) async {
        final exported = <({String content, String fileName, String subject})>[];
        final icsService = IcsExportService(
          shareHandler: ({
            required String icsContent,
            required String fileName,
            required String subject,
          }) async {
            exported.add((
              content: icsContent,
              fileName: fileName,
              subject: subject,
            ));
          },
        );
        final controller = HomeController(
          notificationClient: const NoopNotificationClient(),
          icsExportService: icsService,
          notificationSyncDebounce: Duration.zero,
        );
        await controller.init();
        await controller.addCustomTask(
          const MaintenanceTask(
            id: 'custom_signal_task',
            category: MaintenanceCategory.exterior,
            component: 'Gevel',
            title: 'Alleen bij signaal controleren',
            description: 'Geen vaste datum.',
            baseIntervalDays: 0,
            intervalSummary: 'Op signaal',
            performer: PerformerType.resident,
            triggerType: TriggerType.signal,
            seasonalBundle: SeasonalBundle.none,
            isCustom: true,
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    ElevatedButton(
                      onPressed: () => showTaskDetailSheet(
                        context,
                        controller: controller,
                        taskId: 'heat_pump_tech_service',
                      ),
                      child: const Text('Open warranty task'),
                    ),
                    ElevatedButton(
                      onPressed: () => showTaskDetailSheet(
                        context,
                        controller: controller,
                        taskId: 'custom_signal_task',
                      ),
                      child: const Text('Open signal task'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );

        // Scheduled task shows Zet in agenda (.ics) and exports valid .ics.
        await tester.tap(find.text('Open warranty task'));
        await tester.pumpAndSettle();

        final icsButton = find.text('Zet in agenda (.ics)');
        await tester.scrollUntilVisible(
          icsButton,
          250,
          scrollable: find.byType(Scrollable).last,
        );
        expect(icsButton, findsOneWidget);

        await tester.tap(icsButton);
        await tester.pumpAndSettle();

        expect(exported, hasLength(1));
        expect(exported.first.content, contains('heat_pump_tech_service'));
        expect(exported.first.content, contains('TRIGGER:-P30D'));

        Navigator.of(tester.element(icsButton)).pop();
        await tester.pumpAndSettle();

        // Signal-only task hides Zet in agenda (.ics).
        await tester.tap(find.text('Open signal task'));
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(
          find.text('Markeer als uitgevoerd'),
          250,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('Zet in agenda (.ics)'), findsNothing);

        controller.dispose();
      },
    );

    testWidgets(
      'MaintenanceScreen exposes Agenda-export (.ics) action and triggers export',
      (WidgetTester tester) async {
        final exported = <({String content, String fileName, String subject})>[];
        final icsService = IcsExportService(
          shareHandler: ({
            required String icsContent,
            required String fileName,
            required String subject,
          }) async {
            exported.add((
              content: icsContent,
              fileName: fileName,
              subject: subject,
            ));
          },
        );
        final controller = HomeController(
          notificationClient: const NoopNotificationClient(),
          icsExportService: icsService,
          notificationSyncDebounce: Duration.zero,
        );
        await controller.init();

        await tester.pumpWidget(
          MaterialApp(
            home: MaintenanceScreen(controller: controller),
          ),
        );
        await tester.pumpAndSettle();

        final menuFinder = find.byTooltip('Agenda-export (.ics)');
        expect(menuFinder, findsOneWidget);

        await tester.tap(menuFinder);
        await tester.pumpAndSettle();

        await tester.tap(find.text('Exporteer onderhoudsagenda (.ics)'));
        await tester.pumpAndSettle();

        expect(exported, hasLength(1));
        expect(exported.first.fileName, 'heijmans-two-onderhoud.ics');
        expect(exported.first.content, contains('BEGIN:VCALENDAR'));

        controller.dispose();
      },
    );
  });

  group('initializeAppTimeZone', () {
    tearDown(() {
      // Leave the global timezone database initialized for any subsequent tests.
      initializeAppTimeZone();
    });

    test(
      'initializes Europe/Amsterdam on cold start, repeated calls, and hot-restart reset',
      () {
        tz.timeZoneDatabase.clear();
        expect(tz.timeZoneDatabase.isInitialized, isFalse);

        final first = initializeAppTimeZone();
        expect(first.name, 'Europe/Amsterdam');
        expect(tz.local.name, 'Europe/Amsterdam');
        expect(tz.getLocation('Europe/Amsterdam').name, 'Europe/Amsterdam');

        // Repeated call in the same isolate is idempotent.
        final repeated = initializeAppTimeZone();
        expect(repeated.name, 'Europe/Amsterdam');
        expect(tz.local.name, 'Europe/Amsterdam');

        // Simulate hot restart clearing static state.
        tz.timeZoneDatabase.clear();
        final afterHotRestart = initializeAppTimeZone();
        expect(afterHotRestart.name, 'Europe/Amsterdam');
        expect(tz.local.name, 'Europe/Amsterdam');
        expect(tz.getLocation('Europe/Amsterdam').name, 'Europe/Amsterdam');
      },
    );

    test(
      'recovers when timezone database was previously loaded with reduced latest.dart',
      () {
        tz_latest.initializeTimeZones();
        expect(
          tz.timeZoneDatabase.locations.containsKey('Europe/Amsterdam'),
          isFalse,
        );

        final location = initializeAppTimeZone();
        expect(location.name, 'Europe/Amsterdam');
        expect(tz.getLocation('Europe/Amsterdam').name, 'Europe/Amsterdam');
      },
    );

    test(
      'falls back to Europe/Brussels or UTC safely without throwing if target zone is unavailable',
      () {
        tz.timeZoneDatabase.clear();
        final brusselsFallback = initializeAppTimeZone(
          initializeDatabase: tz_latest.initializeTimeZones,
        );
        expect(brusselsFallback.name, 'Europe/Brussels');
        expect(tz.local.name, 'Europe/Brussels');

        tz.timeZoneDatabase.clear();
        final utcFallback = initializeAppTimeZone(
          initializeDatabase: () => throw StateError('simulated init failure'),
        );
        expect(utcFallback.name, tz.UTC.name);
        expect(tz.local.name, tz.UTC.name);
      },
    );
  });
}
