# Spec Delta

## ADDED Requirements

### Requirement: Weather location configuration and alert display on Overzicht
The application SHALL allow homeowners to configure an optional Dutch postcode/city location and opt into `Automatische weer-triggers` in *Mijn Woning* (and optionally during onboarding step 3), and SHALL display any active weather alerts prominently on `Overzicht` with quick navigation to the corresponding maintenance task and a dismiss control.

#### Scenario: Active weather alert renders on Overzicht
- **GIVEN** weather alerts are enabled and a `Nachtvorst op komst` alert is active
- **WHEN** the user views `Overzicht`
- **THEN** a terracotta-accented weather alert card displays the forecast details, a primary tap action to open the linked task detail sheet, and a dismiss icon button

#### Scenario: Disabling weather triggers hides alerts and stops network fetches
- **WHEN** the user disables `Automatische weer-triggers` in *Mijn Woning*
- **THEN** active weather alert cards are immediately hidden on `Overzicht` and no further Open-Meteo requests are made
