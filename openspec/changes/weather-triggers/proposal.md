# Proposal

## Why

Heijmans TWO Home already defines weather-dependent maintenance tasks and signal triggers (`Storm of sneeuwval geweest` → check outdoor heat pump unit, `Buitenkraan afsluiten vóór de vorst`, and `Droogte (> 3 weken geen regen)` → water the sedum roof), but homeowners currently have to notice and manually report these conditions via *Signaal melden*. Automatically evaluating local Dutch weather via Open-Meteo lets the app surface timely, actionable alerts on `Overzicht` right before frost freezes an outdoor tap, right after a storm or snowfall blocks the heat pump outdoor unit, or after 21+ dry days threaten a sedum roof.

## What Changes

- Integrate the free, keyless Open-Meteo Geocoding and Forecast APIs using the homeowner's Dutch postcode or city/location stored in `HomeProfile` (opt-in, privacy-preserving).
- Evaluate three automatic weather triggers from recent past weather and short-range forecast:
  1. **Storm / snowfall alert**: wind gusts >= 75 km/h (Beaufort 9+) or snowfall >= 2 cm in the past 48 hours → links to `heat_outdoor_clear` (`sym_storm_snow`).
  2. **Night frost alert**: forecast minimum temperature <= 0.0 °C within the next 72 hours (when `ext_outdoor_tap` has not been completed in the current autumn/winter season) → links to `ext_outdoor_tap`.
  3. **Drought alert**: 21 or more consecutive days with total daily precipitation < 2.0 mm (when `hasSedumRoof` is enabled and `roof_sedum_watering` was not completed recently) → links to `roof_sedum_watering` (`sym_sedum_drought`).
- Surface active weather alerts as dismissible smart cards on `Overzicht` that open the linked `MaintenanceTask` detail sheet on tap and auto-clear once that task is completed.
- Add optional location/postcode configuration and a `Weer-triggers (Open-Meteo)` toggle in *Mijn Woning* (and optional in onboarding step 3), with offline caching and silent fallback when offline.

## Capabilities

### New Capabilities
- `weather-triggered-alerts`: Open-Meteo local weather evaluation for storm/snow, upcoming night frost, and prolonged drought, generating actionable cached alerts linked to maintenance tasks.

### Modified Capabilities
- `home-profile-and-onboarding`: Add optional home postcode/location coordinates and weather-alerts opt-in preference to the home profile, and render active weather alert cards on `Overzicht`.
- `seasonal-bundling-and-symptoms`: Connect automatic weather alerts to existing symptom triggers and maintenance tasks while honoring installed-system toggles.

## Impact

- Models: Extend `HomeProfile` (`lib/models/home_profile.dart`) with optional `postcode`, `locationName`, `latitude`, `longitude`, `weatherAlertsEnabled`; add `lib/models/weather_alert.dart` (`WeatherAlert`, `WeatherAlertKind`, `WeatherSnapshot`).
- Services: New `lib/services/open_meteo_service.dart` (geocoding + forecast/past-days fetch + pure trigger evaluator) and backward-compatible cache/dismissal persistence in `HomeRepository` (`lib/services/home_repository.dart`).
- State: Extend `HomeController` (`lib/state/home_controller.dart`) with `refreshWeatherAlerts()`, `activeWeatherAlerts`, `dismissWeatherAlert(id)`, and automatic clearing upon `completeTask`.
- UI: Weather alert cards in `lib/screens/home_screen.dart`, location & opt-in settings in `lib/screens/profile_screen.dart` and `lib/screens/onboarding_screen.dart` styled with `AppTheme`.
- Dependencies (`pubspec.yaml`): `http` (for Open-Meteo REST calls).
