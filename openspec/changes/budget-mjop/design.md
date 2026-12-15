# Design

## Context

See `proposal.md` for motivation. `MaintenanceLogEntry` (`lib/models/maintenance_task.dart`) already stores `final double? costEuro`, and `TaskDetailSheet` already collects `Kosten in € (optioneel)`. `HomeController` already computes `evaluatedTasks` with exact `effectiveIntervalDays` and `nextDueDate` anchored to `lastCompletedAt ?? profile.deliveryDate`.

## Goals / Non-Goals

**Goals:**
- Turn existing `MaintenanceLogEntry.costEuro` data into immediate financial insight without requiring users to re-enter past costs.
- Provide a realistic, transparent 10-year Dutch new-build MJOP forecast automatically tailored to the home's profile toggles and dynamic intervals.
- Keep charts lightweight and consistent with `AppTheme` using custom Flutter `LayoutBuilder` / bar-row widgets instead of pulling in heavy third-party charting libraries.

**Non-Goals:**
- Bank account integration, Open Banking, or automatic receipt OCR.
- Inflation/CPI compounding models or tax/subsidy calculators (keep nominal EUR figures simple and easy to verify).
- Replacing a formal certified VvE MJOP report (provide a clear disclaimer when `hasVve` is enabled).

## Decisions

1. **Default Dutch cost estimates on `MaintenanceTask`**
   - Add `final double? defaultEstimatedCostEuro;` to `MaintenanceTask` (default `null` → € 0 for pure inspection/DIY no-material tasks).
   - Seed realistic Dutch baseline estimates in `defaultMaintenanceTasks`:
     - `vent_wtw_filter_replace`: € 40 (filterset)
     - `vent_wtw_unit_service`: € 160 (every 2 years)
     - `vent_ducts_deep_clean`: € 350 (every 4 years)
     - `heat_pump_tech_service`: € 225 (every 2 years)
     - `heat_hybrid_boiler`: € 160 (every 2 years)
     - `solar_panels_clean`: € 95 (annual optional pro cleaning)
     - `water_softener_salt`: € 12 (per refill bag)
     - `water_quooker_cube`: € 95 (filter + CO₂)
     - `water_quooker_hitac`: € 70
     - `water_quooker_reservoir`: € 180
     - `roof_sedum_regular`: € 45 (sedum fertilizer/materials per round)
     - `ext_paint_full`: € 3500 (every 6 years)
     - `ext_terrace_clean`: € 30 (voegenzand & cleaner)
     - `safe_fire_extinguisher`: € 45 (replacement/check reserve)
   - Also define built-in default capital reserve items (profile-filtered, editable/disableable) in `lib/data/default_mjop_items.dart`:
     - `cap_pv_inverter`: *Omvormer zonnepanelen vervangen* (featureFlag: `'solar'`, every 10 years from `deliveryDate`, default € 1.400)
     - `cap_wtw_fan_parts`: *WTW-ventilatoren / grote revisie* (featureFlag: `'wtw'`, year 10, default € 650)
     - `cap_heatpump_parts`: *Expansievat / kleppen warmtepomp* (always active, year 8, default € 450)
     - `cap_sealant_bathroom`: *Kitwerk badkamer & natte ruimtes vernieuwen* (always active, every 6 years, default € 350)

2. **Deterministic 10-year projection algorithm (`MjopCalculator`)**
   - Implement a pure service `lib/services/mjop_calculator.dart`:
     - Input: `evaluatedTasks`, `logsByTaskId`, `taskCostOverrides`, `mjopCapitalItems`, `profile`, `DateTime referenceDate`.
     - For each task with `effectiveIntervalDays > 0` and `effectiveCost > 0`: step forward from `nextDueDate` (clamping overdue tasks into the current year) in increments of `effectiveIntervalDays` across `[currentYear .. currentYear + 9]`, adding each occurrence to that calendar year's bucket.
     - For each enabled `MjopCapitalItem`: place occurrences in target year(s) falling inside `[currentYear .. currentYear + 9]`.
     - `recommendedMonthlySavingsEuro = (totalTenYearEuro / 120).ceilToDouble()`.
   - Separating `MjopCalculator` from `HomeController` makes financial calculations straightforward to unit-test with fixed dates.

3. **Persistence extensions**
   - Add backward-compatible optional keys to `PersistedHomeState` (`lib/services/home_repository.dart`):
     - `Map<String, double> taskCostOverrides` (default `{}`)
     - `List<MjopCapitalItem> customMjopItems` (default `[]`)
     - `Set<String> disabledDefaultMjopItemIds` (default `{}`)
     - `double? currentReserveEuro` (default `null`)

4. **UI structure (`BudgetMjopScreen`)**
   - Accessible via a new quick-action tile or card on `Overzicht` (`Onderhoudsbudget & MJOP`) and an AppBar icon button (`Icons.savings_outlined`) on `Onderhoud`.
   - Two tabs inside `BudgetMjopScreen`:
     - **Uitgaven (Jaaroverzicht)**: Year selector chips, total spent card, category breakdown horizontal progress bars using each `MaintenanceCategory.color`, and expandable list of logged cost entries.
     - **Meerjarenplan (MJOP)**: Hero *Onderhoudsspaarpot* card (`Aanbevolen: € X / maand`, 10-year total, peak year badge, optional current reserve input), scrollable 10-year vertical bar chart (tapping a year filters the itemized breakdown below), tap any item to override its cost estimate, and FAB `MJOP-post toevoegen` for custom capital items.

## Risks / Trade-offs

- **Default cost estimates may differ from a homeowner's region or DIY preference** → Clearly label defaults as *Richtprijs (aanpasbaar)* and allow one-tap override (including setting € 0 for tasks the homeowner does at zero material cost).
- **Tasks with short intervals (e.g., salt every 28 days) generating many line items in a year** → Group repeated occurrences of the same task within a calendar year into one itemized line (e.g., `WTW-filterset vervangen (4× € 40) = € 160`) to keep the yearly breakdown clean and scannable.

## Migration Plan

- Backward-compatible additions to `PersistedHomeState` and optional `defaultEstimatedCostEuro` on `MaintenanceTask`.
- Existing logged `costEuro` entries immediately populate the annual spend dashboard on first open.
