# Design

## Context

See `proposal.md` for motivation. `HomeProfile` (`lib/models/home_profile.dart`) already persists `bundleSeasonalReminders` (`bool`), `warrantyLeadDays` (`int`: 14, 30, or 60), and `monthlySmokeAlarmReminder` (`bool`), and `ProfileScreen` (`lib/screens/profile_screen.dart`) already renders switches and a dropdown for all three. None of them currently invoke a notification scheduler, and no `.ics` export exists yet.

## Goals / Non-Goals

**Goals:**
- Keep notification planning 100% deterministic and pure (`NotificationPlanBuilder`) so every scheduling rule (first Monday of the month, seasonal bundling vs unbundled, warranty lead days, iOS 64-pending-notification cap) is exhaustively unit-tested without needing a physical device.
- Stay well below iOS's hard limit of 64 pending `UNUserNotificationCenter` local notifications by scheduling a rolling 12-month horizon (re-synced on every app launch and mutation).
- Generate strictly standards-compliant RFC 5545 `.ics` files (CRLF `\r\n`, folded lines <= 75 octets, escaped commas/semicolons/newlines, deterministic `UID`s so re-importing updates events cleanly in Apple Calendar / Google Calendar / Outlook).

**Non-Goals:**
- Server-side push notifications (FCM/APNs) or user accounts.
- Direct OAuth two-way sync with Google Calendar or Microsoft Graph APIs (universal `.ics` works offline with every calendar app with zero OAuth friction).

## Decisions

1. **Deterministic `NotificationPlanBuilder` + thin platform adapter**
   - Create `lib/services/notification_scheduler_service.dart` with:
     - `class ScheduledNotificationItem` (`int id`, `String title`, `String body`, `DateTime scheduledAt`, `String payload`, `NotificationChannelKind channel`).
     - `class NotificationPlanBuilder` (pure Dart, zero platform calls): computes the next 12 months of notifications (capped at 50 items to keep generous headroom under iOS's 64-notification cap, prioritizing soonest dates and warranty items first):
       - **Smoke alarm** (if `profile.monthlySmokeAlarmReminder`): next 6 occurrences of the 1st Monday of the month at 10:00 `Europe/Amsterdam` (`payload: 'task:safe_smoke_detectors'`).
       - **Seasonal bundles** (if `profile.bundleSeasonalReminders`): next `Voorjaarsronde` (15 March 09:30, `payload: 'season:spring'`) and `Najaarsronde` (15 October 09:30, `payload: 'season:autumn'`) if those bundles have >= 1 active task.
       - **Warranty tasks**: for every active task where `task.warrantyRequired && nextDueDate != null`, schedule at `nextDueDate - Duration(days: profile.warrantyLeadDays)` at 09:00 (or tomorrow 09:00 if already inside the lead window and not overdue), `payload: 'task:<taskId>'`.
       - **Document warranty expirations**: for every `DossierDocument` with future `warrantyUntil`, schedule at `warrantyUntil - Duration(days: profile.warrantyLeadDays)` at 09:00 (`payload: 'dossier:<docId>'`).
       - **Non-bundled calendar tasks** (if `!profile.bundleSeasonalReminders`, plus non-seasonal continuous tasks with interval >= 30 days): schedule on `nextDueDate` at 09:00 (`payload: 'task:<taskId>'`).
     - `abstract class LocalNotificationClient` with default `FlutterLocalNotificationClient` implementation (`flutter_local_notifications` + `timezone`) and a `NoopNotificationClient` for Flutter Web (`kIsWeb`) and unit tests.
   - Deterministic stable integer IDs derived from a fixed FNV-1a hash of semantic keys (`smoke_2027_01`, `season_spring_2027`, `warranty_heat_pump_tech_service`) so resyncing cleanly cancels previous app notifications (`cancelAll()`) and writes the fresh sorted plan.

2. **Timezone & Android exact-alarm compliance**
   - Initialize `tz.initializeTimeZones()` and set `tz.setLocalLocation(tz.getLocation('Europe/Amsterdam'))` in `main.dart`.
   - Use `AndroidScheduleMode.inexactAllowWhileIdle` instead of `exactAllowWhileIdle` so the app does NOT require the sensitive `SCHEDULE_EXACT_ALARM` Google Play permission (home maintenance reminders do not need second-level precision).
   - Define 3 Android notification channels:
     - `warranty_reminders` (*Garantieherinneringen*, high importance)
     - `seasonal_reminders` (*Seizoensrondes & Onderhoud*, default importance)
     - `safety_reminders` (*Veiligheid & Rookmelders*, high importance)

3. **Deep-link payload routing**
   - Pass an `onNotificationTap` callback from `AppShell` (or store pending payload in `HomeController.pendingNotificationPayload`) so both cold-start (`getNotificationAppLaunchDetails()`) and foreground/background taps route cleanly:
     - `task:<id>` → switch to `Onderhoud` tab (index 1) and open `showTaskDetailSheet(context, controller: controller, taskId: id)`.
     - `season:<spring|autumn>` → switch to `Onderhoud` tab in `Seizoenen` mode.
     - `dossier:<id>` → switch to `Dossier` tab (index 2).

4. **Pure RFC 5545 `.ics` generator (`IcsExportService`)**
   - Create `lib/services/ics_export_service.dart` (pure Dart, zero external ICS package needed — RFC 5545 all-day `VEVENT` generation is ~120 lines and fully controllable):
     - `buildTaskIcs(EvaluatedMaintenanceTask evaluated, HomeProfile profile)` → single `VEVENT` with `DTSTART;VALUE=DATE:YYYYMMDD`, `DTEND;VALUE=DATE:YYYYMMDD+1`, Dutch `SUMMARY` (`[Heijmans TWO] <component>: <title>`), `DESCRIPTION` (description + interval + `warningTip` if present), `VALARM` (`TRIGGER:-P<leadDays>D`).
     - `buildFullScheduleIcs({required List<EvaluatedMaintenanceTask> tasks, required List<DossierDocument> documents, required HomeProfile profile})` → all tasks with `nextDueDate != null` plus future `DossierDocument.warrantyUntil` deadlines.
     - Deterministic `UID`s (e.g., `task-heat_pump_tech_service-20270501@heijmanstwohome.nl`), RFC 5545 text escaping (`\\`, `\,`, `\;`, `\n`), 75-octet line folding, and `\r\n` CRLF endings.
     - Share via `share_plus` (`Share.shareXFiles([XFile.fromData(utf8.encode(ics), mimeType: 'text/calendar', name: 'heijmans-two-onderhoud.ics')])`).

## Risks / Trade-offs

- **iOS 64 pending local notification limit** → Enforced in `NotificationPlanBuilder` by capping scheduled items at 50, prioritized by warranty urgency and chronological order, and refreshing on every app open.
- **Android 13+ runtime `POST_NOTIFICATIONS` permission** → Explicitly requested via `requestNotificationsPermission()` when the user taps `Meldingen inschakelen` or completes onboarding; denied state never crashes and clearly shows status in *Mijn Woning*.
- **Notification re-sync overhead during rapid slider drags (e.g., water hardness slider)** → Debounce notification resync (e.g., 500 ms timer) inside `HomeController` so slider dragging does not trigger dozens of platform `cancelAll` + `zonedSchedule` calls per second.

## Migration Plan

- Zero breaking changes to `HomeProfile` or `PersistedHomeState` — all three notification preference fields already exist in `heijmans_two_home_state_v1`.
- Existing users who update the app keep their saved preference toggles and can grant OS notification permission on first visit to *Mijn Woning* (or via a non-intrusive prompt).
