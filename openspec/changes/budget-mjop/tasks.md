# Tasks

## 1. Cost Metadata & MJOP Domain Models

- [x] 1.1 Add optional `defaultEstimatedCostEuro` to `MaintenanceTask` (`lib/models/maintenance_task.dart`), populate realistic Dutch default estimates in `lib/data/default_maintenance_tasks.dart`, and update `lib/widgets/add_task_sheet.dart` with an optional estimated cost field; verify `flutter test` confirms backward-compatible task JSON serialization.
- [x] 1.2 Create `lib/models/mjop_models.dart` (`MjopCapitalItem`, `MjopLineItem`, `MjopYearProjection`, `CategorySpendSummary`, `BudgetOverview`) and `lib/data/default_mjop_items.dart` with profile-filtered default capital items; verify unit tests cover JSON round-trip serialization.

## 2. Pure MJOP Calculation Engine & Persistence

- [x] 2.1 Implement `lib/services/mjop_calculator.dart` to aggregate annual spend by year and category from `logsByTaskId`, project 10-year MJOP buckets grouping repeated annual occurrences per task, and compute recommended monthly *onderhoudsspaarpot*; verify unit tests cover dynamic interval scaling (e.g., 4x/year WTW filters), system toggle exclusion, cost overrides, and monthly reserve rounding.
- [x] 2.2 Extend `PersistedHomeState`, `HomeRepository` (`lib/services/home_repository.dart`), and `HomeController` (`lib/state/home_controller.dart`) with `taskCostOverrides`, `customMjopItems`, `disabledDefaultMjopItemIds`, `currentReserveEuro`, and `computeBudgetOverview(int year)`; verify unit tests confirm persistence and live recalculation.

## 3. Budget & MJOP UI and Navigation

- [x] 3.1 Build `lib/screens/budget_mjop_screen.dart` with `Uitgaven` tab (year switcher, total card, category spend bars, itemized log list) and `Meerjarenplan (MJOP)` tab (recommended monthly *onderhoudsspaarpot* hero card, interactive 10-year bar chart, grouped yearly items with one-tap cost override sheet, and custom capital item creation/deletion); verify widget tests cover rendering spend totals, overriding an estimate, and adding a custom MJOP item.
- [x] 3.2 Add entry points to `BudgetMjopScreen` on `lib/screens/home_screen.dart` and `lib/screens/maintenance_screen.dart` styled with `AppTheme`; verify widget tests confirm navigation to `BudgetMjopScreen`.

## 4. End-to-End Verification

- [x] 4.1 Run `flutter analyze` and `flutter test` across the full suite and verify zero analyzer warnings and all tests pass.
