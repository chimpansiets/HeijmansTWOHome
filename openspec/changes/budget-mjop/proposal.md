# Proposal

## Why

Heijmans TWO Home already captures `MaintenanceLogEntry.costEuro` whenever a homeowner logs maintenance, but those recorded costs are only visible inside individual task history lists and are never aggregated or projected forward. New-build homeowners face lumpy multi-year expenses—regular WTW filter sets, 2-year heat pump maintenance, exterior painting after 5–7 years, PV inverter replacement around year 10–12, and Quooker reservoir revisions—and need a clear *Onderhoudsbudget & Meerjarenplan (MJOP)* to see what they spent this year and how much to set aside monthly in an *onderhoudsspaarpot*.

## What Changes

- Add an *Onderhoudsbudget & MJOP* dashboard aggregating recorded `MaintenanceLogEntry.costEuro` by calendar year and across the 7 maintenance categories.
- Add a 10-year multi-year maintenance forecast (*Meerjarenonderhoudsplan / MJOP*) automatically projected from active maintenance tasks (honoring dynamic intervals and enabled system toggles) plus key long-term capital items (such as PV inverter replacement and heat pump / WTW major servicing), with realistic Dutch default cost estimates that homeowners can customize per item.
- Calculate and display a recommended monthly *onderhoudsspaarpot* (monthly savings reserve target based on the 10-year projected total divided by 120 months) alongside optional user-recorded savings balance or target comparison and year-by-year peak expenditure highlights.
- Support adding custom MJOP capital items (e.g., garden fencing, kitchen appliance replacement) and overriding estimated costs on any maintenance task.
- Provide clear entry points to the *Budget & MJOP* screen from `Overzicht` and `Onderhoud`.

## Capabilities

### New Capabilities
- `maintenance-budget-and-mjop`: Annual maintenance spend tracking by year and category, 10-year multi-year maintenance cost projection (MJOP), customizable cost estimates and capital items, and recommended monthly *onderhoudsspaarpot* calculation.

### Modified Capabilities
- `maintenance-engine`: Associate default and user-editable estimated euro costs with maintenance tasks and expose aggregated historical spend derived from maintenance execution logs.

## Impact

- Models & data: Extend `MaintenanceTask` (`lib/models/maintenance_task.dart`) and `defaultMaintenanceTasks` (`lib/data/default_maintenance_tasks.dart`) with optional `defaultEstimatedCostEuro`; add `lib/models/mjop_models.dart` (`MjopCapitalItem`, `MjopYearProjection`, `CategorySpendSummary`, `BudgetOverview`).
- State & persistence: Extend `HomeController` (`lib/state/home_controller.dart`) and `PersistedHomeState` / `HomeRepository` (`lib/services/home_repository.dart`) with backward-compatible `taskCostOverrides`, `customMjopItems`, and optional `monthlySavingsTargetEuro` / `currentReserveEuro`.
- UI: New `lib/screens/budget_mjop_screen.dart` with spend-by-category bars, 10-year visual bar chart / timeline (custom Flutter widgets styled with `AppTheme`, zero heavy chart dependency required), and editable estimate sheets; entry points in `lib/screens/home_screen.dart` and `lib/screens/maintenance_screen.dart`.
- Dependencies: None required (pure Flutter custom bars + existing `intl` EUR formatting `nl_NL`).
