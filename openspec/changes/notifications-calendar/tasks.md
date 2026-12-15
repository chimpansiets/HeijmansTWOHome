# Tasks

## 1. Dependencies & Platform Configuration

- [x] 1.1 Add `flutter_local_notifications`, `timezone`, and `share_plus` to `pubspec.yaml`, add `POST_NOTIFICATIONS` permission and receiver config in `android/app/src/main/AndroidManifest.xml`, and initialize `Europe/Amsterdam` timezone in `lib/main.dart`; verify `flutter pub get` and `flutter analyze` succeed cleanly.

## 2. Pure Notification Plan Builder & Scheduler Service

- [x] 2.1 Implement `NotificationPlanBuilder` and `ScheduledNotificationItem` in `lib/services/notification_scheduler_service.dart` covering 1st-Monday monthly smoke alarms, bundled vs unbundled seasonal reminders, `warrantyLeadDays` advance reminders for tasks and dossier warranties, and the 50-item iOS cap; verify unit tests cover all preference combinations, lead-day shifts, and cap enforcement.
- [x] 2.2 Implement `LocalNotificationClient`, `FlutterLocalNotificationClient` (with 3 Android channels and `inexactAllowWhileIdle`), and `NoopNotificationClient` (for web/tests) in `lib/services/notification_scheduler_service.dart`, and wire debounced resync + `pendingNotificationPayload` into `HomeController` (`lib/state/home_controller.dart`); verify unit tests with a fake client confirm rescheduling on profile change and task completion.

## 3. RFC 5545 `.ics` Calendar Export Service

- [x] 3.1 Implement `lib/services/ics_export_service.dart` generating RFC 5545 `.ics` payloads (CRLF endings, line folding, proper text escaping, `VALARM` triggers, deterministic `UID`s) for a single task, a seasonal round, and full maintenance + warranty schedules (excluding `Op signaal` tasks without due dates); verify unit tests validate `.ics` structure, escaping, and `VALARM` lead days.

## 4. UI Integration & Deep-Link Routing

- [x] 4.1 Wire notification tap deep-link routing (`task:<id>`, `season:<name>`, `dossier:<id>`) in `lib/screens/app_shell.dart` and `lib/main.dart` (including cold-start launch details); verify widget tests confirm a `task:` payload navigates to `Onderhoud` and opens `TaskDetailSheet`.
- [x] 4.2 Update `lib/screens/profile_screen.dart` with notification permission status, `Meldingen inschakelen`, `Testmelding sturen`, and `Exporteer planning naar agenda (.ics)`, add `Zet in agenda (.ics)` to `lib/widgets/task_detail_sheet.dart` (for tasks with `nextDueDate`), and add `Agenda-export (.ics)` action to `lib/screens/maintenance_screen.dart`; verify widget tests cover button visibility and `.ics` export triggering.

## 5. End-to-End Verification

- [x] 5.1 Run `flutter analyze` and `flutter test` across the full suite and verify zero analyzer warnings and all new and existing tests pass.
