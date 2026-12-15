# Proposal

## Why

`HomeProfile` already exposes three notification settings in *Mijn Woning* (`monthlySmokeAlarmReminder`, `bundleSeasonalReminders`, and `warrantyLeadDays`), and `Overzicht` tells homeowners *"Je ontvangt 30 dagen vooraf een herinnering"*—yet those settings currently do not schedule any real OS notifications, and homeowners cannot export maintenance or warranty deadlines to Apple Calendar, Google Calendar, or Outlook. Wiring up real local notifications and RFC 5545 `.ics` calendar export turns those promises into reliable, proactive reminders without notification fatigue.

## What Changes

- Wire up real local OS notifications using `flutter_local_notifications` and `timezone` (`Europe/Amsterdam`) driven automatically by `HomeProfile` and `HomeController` state:
  - **Monthly smoke detector reminder (`monthlySmokeAlarmReminder`)**: scheduled on the 1st Monday of each month at 10:00 (matching the Dutch *NL-Alert / sirene* rhythm) for `safe_smoke_detectors`.
  - **Seasonal bundling (`bundleSeasonalReminders`)**: when enabled, bundle seasonal tasks into two calm summary notifications (*Voorjaarsronde* in March and *Najaarsronde* in October) instead of individual notifications per seasonal task; when disabled, schedule individual calendar reminders for due tasks.
  - **Warranty advance reminders (`warrantyLeadDays`)**: schedule high-priority reminders `warrantyLeadDays` (14, 30, or 60 days) before each warranty-required task's `nextDueDate` and before `DossierDocument.warrantyUntil` / installation warranty expirations.
- Handle iOS and Android notification permissions cleanly with an explicit permission status banner and `Testmelding sturen` control in *Mijn Woning*, plus graceful no-op fallback on unsupported platforms (such as Flutter Web).
- Support notification tap deep-linking so tapping a reminder opens the corresponding `TaskDetailSheet` or seasonal view inside the app.
- Add one-tap **Agenda-export (`.ics`)** generating standard RFC 5545 iCalendar files with `VALARM` reminders for a single maintenance task (from `TaskDetailSheet`), a seasonal round, or all upcoming maintenance and warranty deadlines (from `Onderhoud` / `Woning`).

## Capabilities

### New Capabilities
- `local-notifications-and-calendar-export`: Local OS notification scheduling honoring smoke-alarm, seasonal-bundling, and warranty-lead preferences, notification tap navigation, and RFC 5545 `.ics` calendar export for tasks and warranty deadlines.

### Modified Capabilities
- `home-profile-and-onboarding`: Connect existing notification preference controls in *Mijn Woning* to live OS notification rescheduling and expose permission status, test notification, and full-schedule `.ics` export controls.

## Impact

- Services: New `lib/services/notification_scheduler_service.dart` (abstracted notification client + pure `NotificationPlanBuilder` computing deterministic scheduled items) and `lib/services/ics_export_service.dart` (pure RFC 5545 `.ics` generator with `Europe/Amsterdam` / UTC formatting and proper text escaping).
- State: Extend `HomeController` (`lib/state/home_controller.dart`) to sync the notification schedule whenever `init()`, `completeOnboarding()`, `updateProfile()`, `completeTask()`, `addCustomTask()`, `deleteCustomTask()`, or dossier warranty updates run.
- UI: Add notification permission status / test button / `.ics` schedule export in `lib/screens/profile_screen.dart`, single-task `Zet in agenda (.ics)` button in `lib/widgets/task_detail_sheet.dart`, and `Agenda-export (.ics)` action in `lib/screens/maintenance_screen.dart`; wire notification tap callback in `lib/main.dart` / `lib/screens/app_shell.dart`.
- Dependencies (`pubspec.yaml`): `flutter_local_notifications`, `timezone`, `share_plus`.
