# Spec Delta

## Purpose

Integrates local weather data from Open-Meteo to automatically detect storm/snowfall, upcoming night frost, and prolonged drought conditions and surface timely maintenance alerts linked to the home's active tasks.

## ADDED Requirements

### Requirement: Location resolution and opt-in weather fetching
The application SHALL fetch local weather data from Open-Meteo only when weather alerts are enabled and a home location (resolved from a Dutch postcode or city name to latitude/longitude) is configured, and SHALL cache the latest weather snapshot locally with a minimum 6-hour refresh interval (unless manually refreshed) so the app works reliably offline.

#### Scenario: Resolving a Dutch postcode configures weather coordinates
- **GIVEN** the user enters a valid Dutch postcode or city name (such as `3511` or `Utrecht`) and enables `Automatische weer-triggers`
- **WHEN** the location lookup succeeds
- **THEN** the application stores the resolved display name and coordinates in the home profile and fetches an initial weather snapshot

#### Scenario: Offline launch gracefully reuses cached weather state
- **GIVEN** the device has no network connectivity and a cached weather snapshot exists from an earlier session
- **WHEN** the user opens `Overzicht`
- **THEN** the application does not display blocking errors, retains non-expired cached alerts, and allows normal offline use of all other features

### Requirement: Storm and snowfall trigger for outdoor heat pump unit
The application SHALL raise a `Storm / sneeuwval` weather alert when observed wind gusts reach at least 75 km/h or snowfall reaches at least 2 cm within the past 48 hours, unless the user has already completed `Buitenunit vrijhouden van bladeren, sneeuw en vuil` after the weather event or dismissed the alert.

#### Scenario: Recent storm triggers outdoor unit inspection alert
- **GIVEN** weather data reports a maximum wind gust of 82 km/h yesterday and `heat_outdoor_clear` was last completed 14 days ago
- **WHEN** weather triggers are evaluated
- **THEN** an active `Storm / sneeuwval` alert is generated summarizing the wind gust and linking directly to the outdoor heat pump unit check task

### Requirement: Night frost trigger for outdoor tap shutoff
The application SHALL raise a `Nachtvorst op komst` weather alert when the 72-hour forecast predicts a minimum temperature of 0.0 °C or lower between September and March, unless the homeowner has already logged `Buitenkraan afsluiten en aftappen vóór de vorst` within the current autumn/winter season or dismissed the alert.

#### Scenario: Forecast frost alerts homeowner to shut off outdoor tap
- **GIVEN** the current date is in November, `ext_outdoor_tap` has not been completed since September, and the 72-hour forecast includes -2.5 °C
- **WHEN** weather triggers are evaluated
- **THEN** an active `Nachtvorst op komst` alert is generated with the expected minimum temperature and links directly to the outdoor tap shutoff task

#### Scenario: Already winterized outdoor tap suppresses frost alert
- **GIVEN** the homeowner logged `ext_outdoor_tap` on 1 November and frost is forecast on 18 November
- **WHEN** weather triggers are evaluated
- **THEN** no `Nachtvorst op komst` alert is raised

### Requirement: Prolonged drought trigger for sedum roof watering
The application SHALL raise a `Langdurige droogte` weather alert when at least 21 consecutive past days each had less than 2.0 mm of precipitation, ONLY when `Groendak / Sedumdak` is enabled in the home profile and `Water geven bij langdurige droogte of aanleg` has not been logged within the past 7 days.

#### Scenario: Twenty-one dry days trigger sedum watering alert
- **GIVEN** `Groendak / Sedumdak` is enabled and the past 23 days each recorded under 2.0 mm of rain
- **WHEN** weather triggers are evaluated
- **THEN** an active `Langdurige droogte` alert is generated stating the consecutive dry-day count and linking directly to the sedum watering task

#### Scenario: Sedum drought alert is suppressed when home has no sedum roof
- **GIVEN** `Groendak / Sedumdak` is disabled in the home profile and 25 dry days have occurred
- **WHEN** weather triggers are evaluated
- **THEN** no `Langdurige droogte` alert is generated

### Requirement: Alert dismissal and automatic clearing on task completion
The application SHALL allow the user to dismiss any active weather alert for the current weather event and SHALL automatically clear a weather alert as soon as the user completes its linked maintenance task.

#### Scenario: Completing the linked task clears the active weather alert
- **GIVEN** a `Storm / sneeuwval` alert is visible on `Overzicht`
- **WHEN** the user taps the alert to open the heat pump outdoor unit task and marks it as completed
- **THEN** the `Storm / sneeuwval` alert disappears immediately from `Overzicht`
