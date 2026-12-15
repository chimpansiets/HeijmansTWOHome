# Proposal

## Why

Heijmans TWO Home already bundles exterior and installation maintenance into *Voorjaarsronde* and *Najaarsronde* to prevent notification fatigue, but completing a seasonal round currently requires opening each task's detail sheet one by one from a static list. Homeowners who set aside an hour on a weekend morning want a focused, guided step-by-step check-in flow that walks them through every seasonal task with safety warnings (`warningTip`), quick note/cost entry, and one-tap completion so nothing gets missed.

## What Changes

- Add an interactive *Seizoensronde* (Weekend Check-in Modus) walkthrough screen for both `Voorjaarsronde` and `Najaarsronde`.
- Guide the homeowner one task at a time with a step counter and linear progress bar (`Stap X van Y`), clear task instructions, dynamic interval context, prominent `Let op` (`warningTip`) safety callouts, optional quick notes and cost (€) fields, and optional one-tap dossier saving for warranty tasks.
- Support one-tap `Afvinken & volgende` completion, `Overslaan` deferral (to revisit skipped tasks or leave them for later), back navigation, and resumable in-progress round state if the user exits mid-round.
- Show an end-of-round summary screen reporting completed tasks, skipped tasks, total recorded spend, and updated home condition score.
- Add `Start voorjaarsronde` / `Start najaarsronde` (or `Hervat ronde`) launch actions in the `Seizoenen` view on `Onderhoud` and on the `Seizoensbundeling` card on `Overzicht`.

## Capabilities

### New Capabilities
- `seasonal-walkthrough-mode`: Guided step-by-step weekend check-in flow for spring and autumn seasonal maintenance rounds with progress tracking, safety guidance, quick logging, skip/resume handling, and completion summary.

### Modified Capabilities
- `seasonal-bundling-and-symptoms`: Add direct launch and resume triggers for the interactive seasonal walkthrough from the `Seizoenen` view and the `Overzicht` seasonal bundling card.

## Impact

- Models: New `lib/models/seasonal_walkthrough_session.dart` (`SeasonalWalkthroughSession`) capturing active season, ordered task IDs, completed IDs, skipped IDs, and `startedAt`.
- State & persistence: Extend `HomeController` (`lib/state/home_controller.dart`) and `PersistedHomeState` / `HomeRepository` (`lib/services/home_repository.dart`) with optional `activeWalkthrough` JSON persistence for seamless resume across sessions, while reusing `HomeController.tasksForSeason` and `HomeController.completeTask`.
- UI: New `lib/screens/seasonal_walkthrough_screen.dart` styled with `AppTheme`, plus launch/resume buttons in `lib/screens/maintenance_screen.dart` (`_SeasonSection`) and `lib/screens/home_screen.dart` (`Seizoensbundeling` card).
- Dependencies: None required (uses existing Flutter `material_ui`, `intl`, and `shared_preferences`).
