# Home Profile and Onboarding

## Purpose

Configures a homeowner's Heijmans TWO new-build profile through a guided first-run onboarding flow, provides ongoing profile and notification settings management, and renders the primary navigation shell and home overview dashboard.

## Requirements

### Requirement: Guided three-step onboarding flow
The application SHALL present a three-step onboarding flow to users who have not yet completed onboarding, collecting home identity and delivery date (step 1), optional home upgrades and *meerwerk* (step 2), and local environment and reminder preferences (step 3) while displaying a live count of active maintenance tasks.

#### Scenario: First launch starts in onboarding
- **GIVEN** no persisted completed profile exists on the device
- **WHEN** the user opens the application
- **THEN** the application displays step 1 of 3 (`Welkom in je nieuwe Heijmans TWO woning`) with standard Heijmans TWO systems pre-included and optional systems defaulting to Heijmans TWO norms (Quooker disabled, sedum roof enabled)

#### Scenario: Completing onboarding persists profile and opens the main app
- **GIVEN** the user has stepped through onboarding and selected optional systems and environment settings
- **WHEN** the user taps `Start mijn woningapp`
- **THEN** the application persists the completed profile, initializes delivery-date-anchored dossier records if no maintenance logs exist, and transitions to the main navigation shell

#### Scenario: Reopening onboarding from profile settings
- **GIVEN** the user has already completed onboarding
- **WHEN** the user taps `Welkomstflow opnieuw doorlopen` on the *Mijn Woning* screen
- **THEN** the application returns to the three-step onboarding flow pre-filled with the current profile values

### Requirement: Home profile and optional system configuration
The application SHALL allow users to edit their home name, address or plot, delivery date, optional system toggles (Quooker, Quooker CUBE, water softener, sedum roof, garage door, VvE), environmental factors (nearby busy road, many trees nearby, local water hardness from 2.0 to 16.0 °dH), and notification preferences on the *Mijn Woning* screen.

#### Scenario: Toggling an optional system updates active scope immediately
- **WHEN** the user disables `Quooker` on *Mijn Woning*
- **THEN** `Quooker CUBE` is also disabled, Quooker maintenance tasks and installation records are hidden, and the updated profile is persisted locally

#### Scenario: Water hardness slider visibility follows water-dependent systems
- **WHEN** neither `Waterontharder` nor `Quooker` is enabled
- **THEN** the local water hardness slider is hidden on *Mijn Woning* and in onboarding step 3

#### Scenario: Delivery date determines construction-dust phase
- **WHEN** the delivery date is between 0 and 183 days in the past
- **THEN** the profile marks the home as being in the construction-dust phase (`Bouwstof-fase actief`)

### Requirement: Four-tab navigation shell and home overview dashboard
The application SHALL provide a four-tab bottom navigation shell (`Overzicht`, `Onderhoud`, `Dossier`, `Woning`) with an urgency badge on `Onderhoud`, and an `Overzicht` dashboard showing the home hero card, condition score, active/urgent/warranty counts, construction-dust phase banner when applicable, quick actions, urgent reminders, seasonal bundling summary, and warranty tracking summary.

#### Scenario: Urgent task badge reflects overdue and due-soon tasks
- **GIVEN** at least one active maintenance task is overdue or due soon
- **WHEN** the main navigation shell renders
- **THEN** the `Onderhoud` navigation destination displays a badge with the count of urgent tasks and `Overzicht` lists up to four urgent tasks under `Meldingen & aandachtspunten`

#### Scenario: Construction-dust banner appears for recently delivered WTW homes
- **GIVEN** the home is within 183 days of delivery and WTW ventilation is enabled
- **WHEN** the user views `Overzicht`
- **THEN** the application displays the `Bouwstof-fase actief (eerste 6 maanden)` banner linking directly to the WTW filter inspection task

### Requirement: Local state persistence across launches
The application SHALL persist the home profile, maintenance logs, usage counters, custom tasks, dossier documents, and installation records locally on the device and restore them on subsequent launches.

#### Scenario: Restoring saved state after restart
- **GIVEN** the user has completed onboarding and modified profile settings or logged maintenance
- **WHEN** the application restarts
- **THEN** the application restores all persisted state and opens directly on the main navigation shell
