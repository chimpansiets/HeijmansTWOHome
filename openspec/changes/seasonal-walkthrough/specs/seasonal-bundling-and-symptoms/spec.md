# Spec Delta

## ADDED Requirements

### Requirement: Launch and resume actions on seasonal bundle views
The application SHALL provide a clear action button on both the `Seizoensbundeling` card on `Overzicht` and each seasonal header (`Voorjaarsronde` and `Najaarsronde`) in the `Seizoenen` view of `Onderhoud` to start a new guided walkthrough or resume an in-progress walkthrough for that season.

#### Scenario: Launching seasonal walkthrough from Overzicht
- **GIVEN** no walkthrough is currently in progress and the active season is `Voorjaarsronde`
- **WHEN** the user taps `Start voorjaarsronde` on the `Seizoensbundeling` card on `Overzicht`
- **THEN** the guided walkthrough screen opens immediately for `Voorjaarsronde`

#### Scenario: Resuming an active walkthrough from Onderhoud Seizoenen view
- **GIVEN** an in-progress `Najaarsronde` walkthrough has 2 of 6 tasks completed
- **WHEN** the user views the `Seizoenen` mode on `Onderhoud`
- **THEN** the `Najaarsronde` section header displays `Hervat ronde (2/6)` and tapping it resumes the saved walkthrough session
