# Spec Delta

## Purpose

Aggregates recorded maintenance costs into an annual spend dashboard, projects a 10-year multi-year maintenance plan (MJOP) from active home systems and capital items, and calculates a recommended monthly *onderhoudsspaarpot*.

## ADDED Requirements

### Requirement: Annual maintenance spend dashboard by year and category
The application SHALL aggregate all recorded maintenance log costs (`costEuro`) per calendar year and per maintenance category, allowing users to switch between years and inspect which completed tasks contributed to each category's total.

#### Scenario: Viewing recorded spend for the current calendar year
- **GIVEN** the user has logged € 185,00 for `Verwarming & Warmtepomp` and € 48,50 for `Ventilatie` in the current calendar year
- **WHEN** the user opens the `Budget & MJOP` screen
- **THEN** the annual spend summary displays `€ 233,50` total for the current year with category breakdown bars showing `Verwarming & Warmtepomp` (€ 185,00) and `Ventilatie` (€ 48,50)

#### Scenario: Empty state when no maintenance costs have been logged
- **GIVEN** no maintenance log entries have a recorded `costEuro` for the selected year
- **WHEN** the user views the annual spend tab
- **THEN** the application displays `€ 0,00` with a helpful Dutch hint explaining that costs entered when completing tasks appear here automatically

### Requirement: Ten-year multi-year maintenance forecast (MJOP)
The application SHALL project expected maintenance expenditures over the next 10 calendar years from all active scheduled maintenance tasks (respecting enabled system toggles and dynamic intervals) and applicable long-term capital items (such as exterior painting, 2-year heat pump service, WTW filter sets, and PV inverter replacement when solar panels are enabled).

#### Scenario: Forecast reflects enabled systems and dynamic intervals
- **GIVEN** `Zonnepanelen & Omvormer` is enabled and `Nabij drukke weg of snelweg` is enabled (WTW filters 4x/year)
- **WHEN** the 10-year MJOP forecast is computed
- **THEN** WTW filter replacement costs are projected four times per year, heat pump service appears every 2 years, exterior painting appears in the 5–7 year window, and PV inverter replacement is included in the capital horizon

#### Scenario: Disabled optional systems are excluded from the forecast
- **GIVEN** `Quooker` and `Waterontharder` are disabled in the home profile
- **WHEN** the 10-year MJOP forecast is computed
- **THEN** Quooker filter/reservoir costs and water softener salt costs are excluded from all projected years and totals

### Requirement: Editable cost estimates and custom MJOP capital items
The application SHALL allow homeowners to override the estimated euro cost of any maintenance task, and to add, edit, or delete custom long-term MJOP capital items (title, category, target year or recurrence interval in years, estimated cost in euros, and notes), recalculating the 10-year forecast immediately.

#### Scenario: Overriding a task's cost estimate updates projections
- **GIVEN** the 2-year heat pump technical service defaults to an estimated cost of € 225
- **WHEN** the user overrides its estimate to € 290 via the MJOP screen
- **THEN** every projected occurrence of heat pump service over the next 10 years immediately uses € 290 and the 10-year total and recommended monthly reserve update accordingly

#### Scenario: Adding a custom capital item to the MJOP
- **WHEN** the user adds a custom MJOP item `Schutting vernieuwen` for € 2.500 in year 8
- **THEN** year 8 in the MJOP timeline includes `Schutting vernieuwen` (€ 2.500) and the entry persists across restarts

### Requirement: Recommended monthly onderhoudsspaarpot calculation
The application SHALL compute and display a recommended monthly *onderhoudsspaarpot* equal to the total 10-year projected maintenance and capital expenditure divided by 120 months (rounded up to the nearest euro), highlighting upcoming peak-cost years and allowing the user to optionally track their current reserve balance.

#### Scenario: Monthly savings recommendation reflects 10-year total
- **GIVEN** the 10-year projected maintenance and capital total equals € 14.400
- **WHEN** the user views the `Onderhoudsspaarpot` summary card
- **THEN** the recommended monthly savings amount displays `€ 120 / maand` and highlights the highest-cost upcoming year in the 10-year horizon
