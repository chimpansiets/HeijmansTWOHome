# Seasonal Bundling and Symptoms

## Purpose

Reduces notification fatigue by grouping exterior and installation maintenance into spring and autumn seasonal rounds and enables homeowners to report real-world home symptoms to jump straight to the matching maintenance task.

## Requirements

### Requirement: Seasonal maintenance bundling
The application SHALL group active maintenance tasks into `Voorjaarsronde (mrt – mei)`, `Najaarsronde (sep – nov)`, and `Doorlopend, meerjarig & op signaal` in the `Seizoenen` view, and highlight the currently relevant seasonal bundle on `Overzicht` (spring from February through July, autumn from August through January).

#### Scenario: Viewing seasonal bundles on Onderhoud
- **WHEN** the user selects the `Seizoenen` view mode on the `Onderhoud` screen
- **THEN** tasks assigned to spring or both seasons appear under `Voorjaarsronde (mrt – mei)`, tasks assigned to autumn or both appear under `Najaarsronde (sep – nov)`, and unbundled tasks appear under `Doorlopend, meerjarig & op signaal`

#### Scenario: Active seasonal summary card on Overzicht
- **WHEN** the user views `Overzicht`
- **THEN** the `Seizoensbundeling` card shows the active season's title and count of bundled tasks and navigates to `Onderhoud` when tapped

### Requirement: Symptom and signal reporting
The application SHALL provide a `Signaal of symptoom melden` sheet accessible from `Overzicht` and `Onderhoud` that lists only symptoms whose linked maintenance task is currently enabled for the home and opens that task's detail sheet when selected.

#### Scenario: Symptoms filter out disabled installations
- **GIVEN** `Quooker` is disabled in the home profile
- **WHEN** the user opens `Signaal of symptoom melden`
- **THEN** Quooker-specific symptoms (`Zwakkere waterstraal Quooker`, `Geen bruiswater / CO₂ leeg`) are hidden while active-system symptoms such as `Waterdruk < 1,5 bar` remain visible

#### Scenario: Selecting a symptom opens its linked maintenance task
- **WHEN** the user taps `Waterdruk < 1,5 bar` in the symptom sheet
- **THEN** the symptom sheet closes and the detail sheet for `Waterdruk & vuilfilter controleren` opens immediately
