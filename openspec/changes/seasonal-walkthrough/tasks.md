# Tasks

## 1. Walkthrough Session Model & Persistence

- [ ] 1.1 Create `lib/models/seasonal_walkthrough_session.dart` with `SeasonalWalkthroughSession` (`toJson`, `fromJson`, `copyWith`, stale-session helper); add unit tests verifying JSON serialization and progress calculations via `flutter test`.
- [ ] 1.2 Extend `PersistedHomeState` and `HomeRepository` (`lib/services/home_repository.dart`) to persist optional `activeWalkthrough` backward-compatibly; verify unit tests pass with both missing and present `activeWalkthrough` JSON keys.

## 2. Controller Walkthrough Orchestration

- [ ] 2.1 Add walkthrough methods to `HomeController` (`lib/state/home_controller.dart`): `startSeasonalWalkthrough(SeasonalBundle)`, `completeCurrentWalkthroughTask(...)` (delegating to `completeTask`), `skipCurrentWalkthroughTask()`, `revisitSkippedWalkthroughTasks()`, `clearWalkthrough()`, and safe task-list pruning on profile change; verify unit tests cover DIY-first ordering, completion logging, skip tracking, resume pruning, and session clearing.

## 3. Guided Walkthrough UI & Entry Points

- [ ] 3.1 Build `lib/screens/seasonal_walkthrough_screen.dart` with progress header, step card featuring prominent `warningTip` callout, quick note/cost/dossier controls, `Overslaan` and `Afvinken & volgende` bottom bar, and completion summary view; verify widget tests cover completing a task with cost/notes, skipping a task, and viewing the final summary.
- [ ] 3.2 Add `Start ronde` / `Hervat ronde (X/Y)` triggers to `_SeasonSection` in `lib/screens/maintenance_screen.dart` and the `Seizoensbundeling` card in `lib/screens/home_screen.dart`; verify widget tests confirm launching and resuming a walkthrough from both entry points.

## 4. End-to-End Verification

- [ ] 4.1 Run `flutter analyze` and `flutter test` across the full test suite and verify zero analyzer issues and all tests pass.
