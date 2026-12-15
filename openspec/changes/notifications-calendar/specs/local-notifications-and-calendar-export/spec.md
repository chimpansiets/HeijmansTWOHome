# Spec Delta

## Purpose

Schedules real local OS notifications driven by the home's reminder preferences (monthly smoke detector test, bundled seasonal rounds, and warranty lead-day alerts) and exports maintenance and warranty deadlines as standard `.ics` calendar files.

## ADDED Requirements

### Requirement: Monthly smoke detector notification scheduling
The application SHALL schedule a recurring local notification on the first Monday of upcoming months at 10:00 local time (`Europe/Amsterdam`) for testing smoke detectors whenever `monthlySmokeAlarmReminder` is enabled and OS notification permission is granted, and SHALL cancel it immediately when disabled.

#### Scenario: Enabling monthly smoke alarm reminder schedules first-Monday notifications
- **GIVEN** OS notification permission is granted and `monthlySmokeAlarmReminder` is enabled
- **WHEN** the notification schedule is synchronized
- **THEN** local notifications are scheduled for the first Monday of upcoming months at 10:00 with Dutch title `Rookmelders testen` and payload targeting `safe_smoke_detectors`

#### Scenario: Disabling monthly smoke alarm reminder cancels scheduled alerts
- **WHEN** the user toggles off `Maandelijkse rookmelder-check` in *Mijn Woning*
- **THEN** all scheduled smoke-detector reminder notifications are canceled immediately

### Requirement: Seasonal bundling vs individual task notification scheduling
The application SHALL respect `bundleSeasonalReminders` when building the notification plan: when enabled, tasks assigned to `Voorjaarsronde` or `Najaarsronde` SHALL be consolidated into a single spring reminder and a single autumn reminder rather than per-task notifications; when disabled, individual calendar-triggered tasks SHALL receive their own due-date reminders.

#### Scenario: Bundled mode consolidates seasonal tasks into two calm reminders
- **GIVEN** `bundleSeasonalReminders` is enabled and six active tasks belong to `Voorjaarsronde`
- **WHEN** the notification plan is computed
- **THEN** a single `Voorjaarsronde klaar (6 taken)` notification is scheduled for spring rather than six separate task notifications

#### Scenario: Unbundled mode schedules individual task reminders
- **GIVEN** `bundleSeasonalReminders` is disabled
- **WHEN** the notification plan is computed
- **THEN** each active calendar-triggered task with a future `nextDueDate` receives its own scheduled reminder notification

### Requirement: Warranty lead-day advance notifications
The application SHALL schedule advance local notifications `warrantyLeadDays` (14, 30, or 60 days) before the `nextDueDate` of every active warranty-required maintenance task and before every upcoming `DossierDocument.warrantyUntil` expiry date, rescheduling automatically whenever `warrantyLeadDays` changes or a task is completed.

#### Scenario: Completing a warranty task reschedules its next advance notification
- **GIVEN** `warrantyLeadDays` is set to 30 days and `heat_pump_tech_service` is completed today (interval 730 days)
- **WHEN** the notification schedule synchronizes after task completion
- **THEN** the old warranty reminder is replaced with a reminder scheduled 30 days prior to the new `nextDueDate`

#### Scenario: Changing warrantyLeadDays shifts scheduled warranty alerts
- **WHEN** the user changes `Garantie-herinnering vooraf` from `30 dagen` to `60 dagen` in *Mijn Woning*
- **THEN** all upcoming warranty-task and warranty-expiry notifications are recalculated to fire 60 days in advance

### Requirement: Permission handling, web fallback, and notification tap deep-linking
The application SHALL request OS notification permission only on explicit user action or onboarding completion (never crashing if denied or unsupported on web), SHALL indicate when permission is denied with guidance to enable notifications, and SHALL open the linked task detail sheet or seasonal view when the user taps a delivered notification.

#### Scenario: Tapping a task notification opens its detail sheet
- **GIVEN** the user taps a delivered notification with payload `task:heat_pump_tech_service`
- **WHEN** the application opens or resumes
- **THEN** the application navigates to the `Onderhoud` tab and opens the detail sheet for `heat_pump_tech_service`

#### Scenario: Denied OS permission degrades gracefully without errors
- **GIVEN** the user denies OS notification permission (or runs the app in a web browser)
- **WHEN** notification synchronization runs
- **THEN** no exception is thrown, local state still persists, and *Mijn Woning* shows a non-blocking status explaining that device notifications are currently inactive

### Requirement: One-tap RFC 5545 calendar export (.ics)
The application SHALL generate valid RFC 5545 `.ics` iCalendar files containing `VCALENDAR`, `VEVENT` entries (with `UID`, `DTSTAMP`, `DTSTART`/`DTEND` all-day dates, escaped Dutch `SUMMARY` and `DESCRIPTION` including `warningTip`, and `VALARM` reminders) for a single maintenance task, a seasonal round, or all upcoming maintenance and warranty deadlines, and share the `.ics` file via the native OS share sheet.

#### Scenario: Exporting a single task to calendar from TaskDetailSheet
- **GIVEN** the user opens the detail sheet for `Volledige technische onderhoudsbeurt warmtepomp` which has a scheduled `nextDueDate`
- **WHEN** the user taps `Zet in agenda (.ics)`
- **THEN** the application generates a valid `.ics` file containing that task's `VEVENT` with a `VALARM` set to `warrantyLeadDays` before the due date and opens the OS share sheet

#### Scenario: Exporting all upcoming maintenance and warranty deadlines
- **GIVEN** the home has multiple active calendar-triggered tasks and warranty end dates
- **WHEN** the user triggers `Exporteer onderhoudsagenda (.ics)`
- **THEN** the generated `.ics` file contains one `VEVENT` per scheduled task and upcoming warranty deadline (excluding pure `Op signaal` tasks without due dates) with properly escaped line breaks and CRLF line endings
