# Design

## Context

See `proposal.md` for motivation. `HomeController.tasksForSeason(SeasonalBundle)` already returns active tasks for `SeasonalBundle.spring` and `SeasonalBundle.autumn`, `MaintenanceTask` already carries `warningTip`, `performer`, `warrantyRequired`, and `description`, and `HomeController.completeTask(...)` already handles logging cost, notes, performer, and optional dossier document creation. `OnboardingScreen` provides an established 3-step progress-bar + bottom-action-bar UI pattern using `AppTheme`.

## Goals / Non-Goals

**Goals:**
- Reuse `HomeController.completeTask(...)` as the single source of truth so tasks completed in walkthrough mode produce identical `MaintenanceLogEntry` and `DossierDocument` records as `TaskDetailSheet`.
- Persist lightweight in-progress session state so weekend users can pause a round (e.g., to buy salt or filters) and resume cleanly even after an app restart.
- Keep zero external package dependencies.

**Non-Goals:**
- Changing the underlying seasonal bundle assignment of default tasks or adding custom seasonal round definitions.
- Multi-user/shared checklist assignment across household members.

## Decisions

1. **Walkthrough session model & persistence**
   - Create `lib/models/seasonal_walkthrough_session.dart` with immutable `SeasonalWalkthroughSession`:
     - `season`: `SeasonalBundle` (`spring` or `autumn`)
     - `taskIds`: `List<String>` (snapshot order when started, filtered against currently active tasks on resume in case profile toggles changed)
     - `currentIndex`: `int`
     - `completedTaskIds`: `List<String>`
     - `skippedTaskIds`: `List<String>`
     - `sessionTotalCostEuro`: `double`
     - `startedAt`: `DateTime`
   - Store optional `activeWalkthrough` (`SeasonalWalkthroughSession?`) on `PersistedHomeState` in `HomeRepository`, defaulting to `null` in older JSON payloads.
   - Expire/offer reset if a saved session is older than 45 days so last year's abandoned round does not linger forever.
   - *Alternative considered*: Keeping session state strictly in `StatefulWidget` memory. Rejected because users routinely pause a weekend round across hours or days.

2. **Task ordering within a round**
   - Sort tasks in `HomeController.startSeasonalWalkthrough(SeasonalBundle season)` by:
     1. DIY tasks (`performer.isDiy`) before professional/installer tasks so homeowners can knock out hands-on chores first and review pro scheduling items at the end.
     2. Urgency (`overdue`, `dueSoon`, `upcoming`, `onSignal`).
     3. Category grouping (`category.index`) to minimize walking back and forth (e.g., exterior tasks together, roof tasks together).

3. **Screen layout & ergonomic controls**
   - `SeasonalWalkthroughScreen` (`lib/screens/seasonal_walkthrough_screen.dart`) follows `OnboardingScreen`'s visual structure:
     - Top bar with season title, `Stap X van Y` pill, close button (auto-saves progress), and `LinearProgressIndicator`.
     - Scrollable step card showing category icon + component, task title, description, dynamic interval reason (if any), prominent `warningTip` amber banner (`AppTheme.statusSoon`), and a compact collapsible/inline quick-log card (optional note, optional € cost, optional dossier switch defaulting to `task.warrantyRequired`).
     - Pinned bottom action bar: secondary `Overslaan` button + primary `Afvinken & volgende` `FilledButton`.
   - Final step transitions to an inline `_WalkthroughSummaryView` showing completed count, skipped list (with a `Overgeslagen taken opnieuw lopen` button that starts a focused pass over `skippedTaskIds`), total € spent in this round, and live `controller.healthScore`.

4. **Entry points**
   - `MaintenanceScreen._SeasonSection`: add a compact `FilledButton.tonalIcon` (`Start ronde` / `Hervat (X/Y)`) in the header for `Voorjaarsronde` and `Najaarsronde` (not for the continuous section).
   - `HomeScreen`: add a direct `Start voorjaarsronde` / `Start najaarsronde` (or `Hervat ronde (X/Y)`) action button inside the `Seizoensbundeling` card while keeping card tap navigating to `Onderhoud`.

## Risks / Trade-offs

- **User toggles off a system (e.g., sedum roof) while a walkthrough is paused** → On resume, filter `taskIds` against `controller.findTaskById(id) != null` and clamp `currentIndex` safely so deleted/disabled tasks never crash the walkthrough.
- **Duplicate completion if a user taps quickly** → Disable action buttons while `await controller.completeTask(...)` is in flight.

## Migration Plan

- Backward-compatible optional `activeWalkthrough` key in `PersistedHomeState` (`heijmans_two_home_state_v1`).
- No migration required for existing installations.
