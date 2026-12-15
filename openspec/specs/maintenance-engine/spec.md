# Maintenance Engine

## Purpose

Manages the seven-category Dutch modern-home maintenance catalog, dynamically scales task intervals from home profile conditions, evaluates calendar, usage, and signal urgencies, and records maintenance execution history and custom tasks.

## Requirements

### Requirement: Seven-category profile-filtered maintenance catalog
The application SHALL provide a built-in maintenance catalog across seven categories (`Ventilatie`, `Verwarming & Warmtepomp`, `Zonnepanelen & Omvormer`, `Water & Sanitair`, `Groendak / Sedumdak`, `Gebouwschil & Tuin`, `Veiligheid & Meterkast`) and activate only tasks matching the home's enabled systems alongside user-created custom tasks.

#### Scenario: Standard systems active while optional systems are excluded by default
- **GIVEN** a default Heijmans TWO profile with Quooker and water softener disabled
- **WHEN** active maintenance tasks are evaluated
- **THEN** heat pump, WTW, solar, sedum roof, exterior, and safety tasks are included while Quooker and water softener tasks are excluded

#### Scenario: Enabling an optional system activates its linked tasks
- **WHEN** the user enables `Waterontharder` or `Garagedeur` in the home profile
- **THEN** the corresponding maintenance tasks immediately appear in the active task list

### Requirement: Dynamic maintenance interval scaling
The application SHALL automatically adjust effective maintenance intervals and explain the adjustment reason based on construction-dust phase, nearby busy road, nearby trees, water softener presence, and local water hardness.

#### Scenario: Construction-dust phase accelerates WTW tasks
- **GIVEN** the home is within 183 days of its delivery date
- **WHEN** WTW tasks are evaluated
- **THEN** valve and grille dusting scales to every 30 days and WTW filter inspection scales to every 45 days with a construction-dust explanation

#### Scenario: Busy road accelerates WTW filter replacement
- **GIVEN** `Nabij drukke weg of snelweg` is enabled
- **WHEN** the WTW full filter replacement task is evaluated
- **THEN** its effective interval scales from 180 days to 90 days (4 times per year)

#### Scenario: Water hardness and softener scale water system intervals
- **GIVEN** local water hardness is 11.0 °dH or higher without a water softener
- **WHEN** Quooker HiTAC filter and water softener salt tasks are evaluated
- **THEN** the salt refill task scales to 28 days and the Quooker HiTAC replacement scales to 365 days, whereas an active water softener extends Quooker HiTAC replacement to 1,460 days

#### Scenario: Nearby trees accelerate sedum roof and gutter tasks
- **GIVEN** `Veel bomen rondom de woning` is enabled
- **WHEN** sedum roof and gutter maintenance tasks are evaluated
- **THEN** regular sedum maintenance scales to 120 days (3 times per year) and gutter cleaning scales to 180 days (2 times per year)

### Requirement: Calendar, usage, and signal urgency evaluation
The application SHALL classify each active task as `Achterstallig`, `Binnenkort`, `Gepland`, or `Op signaal` using the last completion date (or delivery date when never completed), warranty or standard lead windows, and usage-meter thresholds, and SHALL compute an overall home condition score between 25% and 100%.

#### Scenario: Warranty task uses configured warranty lead days
- **GIVEN** a warranty-required task is due within the profile's `warrantyLeadDays` window
- **WHEN** task urgency is evaluated
- **THEN** the task is classified as `Binnenkort`, and if past due it is classified as `Achterstallig`

#### Scenario: Usage meter overrides calendar urgency and resets on completion
- **GIVEN** the Quooker CUBE task has a 3,500 L usage threshold
- **WHEN** the user updates recorded usage to 85% or more of 3,500 L
- **THEN** urgency escalates to `Binnenkort` (or `Achterstallig` at 100% or more), and completing the task resets the usage counter to 0 L

#### Scenario: Pure signal tasks have no calendar due date
- **GIVEN** a signal-only task such as sedum drought watering or facade algae cleaning
- **WHEN** the task is evaluated
- **THEN** its urgency is `Op signaal` with no scheduled due date and it does not penalize the condition score

### Requirement: Maintenance browsing, filtering, completion, and custom tasks
The application SHALL allow users to search tasks, switch between `Prioriteit`, `Seizoenen`, and `Categorie` views, filter by `Alles`, `Actie nodig`, `Garantie`, `Zelf doen`, and `Vakman`, quick-complete or record detailed execution logs (performer, optional cost in euros, notes, optional dossier record), and add or delete custom maintenance tasks.

#### Scenario: Detailed completion records history and optional dossier document
- **GIVEN** the user opens a task detail sheet and chooses `Markeer als uitgevoerd`
- **WHEN** the user enters performer, optional cost in euros, notes, and enables saving to the dossier before tapping `Opslaan`
- **THEN** a new timestamped log entry is added to the task's execution history, the next due date advances from the completion date, and a linked document is created in `Woningdossier`

#### Scenario: Adding and deleting a custom maintenance task
- **WHEN** the user submits a custom task via the `Eigen taak` sheet
- **THEN** the task appears in the active maintenance list with a `Eigen taak verwijderen` option on its detail sheet that removes both the task and its logs
