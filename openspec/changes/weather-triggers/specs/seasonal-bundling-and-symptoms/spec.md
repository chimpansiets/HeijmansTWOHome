# Spec Delta

## ADDED Requirements

### Requirement: Weather-driven activation of symptom triggers
The application SHALL map each automatic weather alert to its corresponding symptom trigger and maintenance task (`sym_storm_snow` → `heat_outdoor_clear`, `sym_sedum_drought` → `roof_sedum_watering`, and frost → `ext_outdoor_tap`), ensuring that manual symptom reporting remains available alongside automatic alerts and that alerts strictly obey active home system toggles.

#### Scenario: Tapping a weather alert opens the same task workflow as manual symptom reporting
- **GIVEN** a `Langdurige droogte` weather alert is displayed on `Overzicht`
- **WHEN** the user taps the alert card
- **THEN** the application opens the detail sheet for `Water geven bij langdurige droogte of aanleg`, identical to selecting `Droogte (> 3 weken geen regen)` from `Signaal of symptoom melden`
