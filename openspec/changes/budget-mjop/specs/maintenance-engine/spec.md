# Spec Delta

## ADDED Requirements

### Requirement: Task cost estimate metadata and historical spend access
The application SHALL associate realistic default estimated euro costs with built-in maintenance tasks (for DIY consumables and professional servicing), allow user-defined cost overrides without mutating the built-in catalog, and expose recorded historical spend totals derived from completed task logs.

#### Scenario: Built-in tasks expose default cost estimates while custom tasks accept optional estimates
- **GIVEN** the active maintenance catalog is loaded
- **WHEN** a homeowner inspects or creates a maintenance task
- **THEN** built-in tasks with material or service costs provide a default euro estimate (e.g., WTW filter set, heat pump service, exterior painting), custom tasks accept an optional estimated cost, and logged `costEuro` entries are aggregated into the budget dashboard
