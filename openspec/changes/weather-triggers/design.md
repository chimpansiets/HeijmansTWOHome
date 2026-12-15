# Design

## Context

See `proposal.md` for motivation. Currently, Heijmans TWO Home is 100% offline with zero HTTP calls (`pubspec.yaml` has no network client). `SymptomTrigger` (`lib/models/symptom_trigger.dart`) already defines `sym_storm_snow` (`heat_outdoor_clear`) and `sym_sedum_drought` (`roof_sedum_watering`), and `defaultMaintenanceTasks` already includes `ext_outdoor_tap` (`Buitenkraan afsluiten en aftappen vóór de vorst`).

## Goals / Non-Goals

**Goals:**
- Zero-config, zero-API-key, GDPR-friendly weather integration using Open-Meteo (sending only coarse postcode/city coordinates, never exact street address or user identity).
- Deterministic, pure-Dart trigger evaluation separated from HTTP transport so every trigger rule (storm, snow, frost, drought, cooldowns, suppression) is 100% unit-testable without network access.
- Strict offline resilience: cached snapshot + silent retry after 6h TTL, never blocking app startup (`HomeController.init()`).

**Non-Goals:**
- GPS background location tracking or `geolocator` runtime location permissions (postcode/city is sufficient for a fixed home and avoids intrusive permission prompts).
- Push notifications from a cloud weather backend (local notifications, if enabled in `notifications-calendar`, can optionally reflect active alerts when the app refreshes).
- Full 7-day weather forecast widget UI — only actionable maintenance triggers.

## Decisions

1. **Open-Meteo API design (keyless, single forecast call)**
   - **Geocoding**: `https://geocoding-api.open-meteo.com/v1/search?name=<query>&count=5&language=nl&countryCode=NL` to resolve Dutch 4-digit postcode (`1234` extracted from `1234 AB`) or city name to `{name, latitude, longitude}`.
   - **Weather fetch**: Single call to `https://api.open-meteo.com/v1/forecast` with:
     - `latitude`, `longitude`, `timezone=Europe/Amsterdam`
     - `past_days=28` & `forecast_days=4`
     - `daily=temperature_2m_min,precipitation_sum,snowfall_sum,wind_gusts_10m_max`
   - Using `past_days=28` + `forecast_days=4` in ONE forecast endpoint returns all 3 triggers in a single lightweight JSON request (~2 KB) without needing a separate archive API call!
   - *Alternative considered*: KNMI Open Data API. Rejected because KNMI requires API key registration and returns complex NetCDF/station feeds; Open-Meteo is keyless, uses KNMI HARMONIE-AROME high-res Dutch models under the hood, and returns simple JSON.

2. **Pure trigger evaluator (`WeatherTriggerEvaluator`)**
   - Extract `evaluateWeatherTriggers({required WeatherSnapshot snapshot, required HomeProfile profile, required Map<String, List<MaintenanceLogEntry>> logsByTaskId, required Set<String> dismissedEventKeys, required DateTime now})` as a pure function in `lib/services/open_meteo_service.dart`.
   - Event keys include the weather event anchor date (e.g., `storm_2026-11-12`, `frost_2026-11-15`, `drought_2026-07-28`) so dismissing one storm alert does not silence a future storm next month, while preventing re-nagging for the same event.
   - Thresholds:
     - **Storm / Snow**: Any day in `[today - 2d .. today]` with `windGusts10mMax >= 75.0` km/h OR `snowfallSum >= 2.0` cm, and no `heat_outdoor_clear` log on/after the event date.
     - **Night Frost**: Current month in `[9, 10, 11, 12, 1, 2, 3]`, any day in `[today .. today + 3d]` with `temperature2mMin <= 0.0` °C, and no `ext_outdoor_tap` log within the current autumn/winter season (since Sept 1 of current season).
     - **Sedum Drought**: `profile.hasSedumRoof == true`, trailing consecutive days up to yesterday with `precipitationSum < 2.0` mm is `>= 21`, and no `roof_sedum_watering` log within the last 7 days.

3. **State & persistence extensions**
   - Extend `HomeProfile` (`lib/models/home_profile.dart`) with optional backward-compatible fields:
     - `String? postcode`
     - `String? locationName`
     - `double? latitude`
     - `double? longitude`
     - `bool weatherAlertsEnabled` (default `false` so existing users opt in explicitly)
   - Extend `PersistedHomeState` (`lib/services/home_repository.dart`) with optional `weatherSnapshot` (`WeatherSnapshot?`) and `dismissedWeatherEventKeys` (`List<String>`, pruned to recent 30 keys).
   - Call `refreshWeatherAlerts()` asynchronously after `HomeController.init()` (non-blocking) if `weatherAlertsEnabled && latitude != null && snapshotIsStale (> 6h)`.

4. **UI & Error handling**
   - In `HomeScreen`: render active `WeatherAlert` cards directly under the Hero card (above or beside `Bouwstof-fase`) using `AppTheme.terracottaAccent` / `AppTheme.statusSoon` styling with icon, metric badge (e.g., `82 km/u`, `-2,5 °C`, `23 dagen droog`), linked action text, and dismiss button.
   - In `ProfileScreen` (and optional collapsed card in `OnboardingScreen` step 3): add a `Weer-triggers (Open-Meteo)` card with opt-in switch, postcode/plaats input with `Zoek locatie` button, last-updated timestamp, and manual `Nu controleren` refresh action.
   - Inject `http.Client` into `OpenMeteoService` for clean mocked unit testing.

## Risks / Trade-offs

- **Open-Meteo geocoding lookup for 6-character Dutch postcodes (`3511 AB`)** → Normalize Dutch postcodes to 4 digits (`3511`) or allow city fallback (`Utrecht`) and show matching Dutch candidate results so the user confirms the right place.
- **Open-Meteo rate limits or temporary outage** → 6-hour client-side cache TTL prevents excessive calls; network errors are caught and surfaced only on explicit manual refresh, never on passive app launch.
- **Android internet permission** → Ensure `android/app/src/main/AndroidManifest.xml` declares `<uses-permission android:name="android.permission.INTERNET"/>` (already standard in debug, verify release manifest).

## Migration Plan

- All new `HomeProfile` and `PersistedHomeState` fields are nullable or default to `false` / `[]`.
- Existing users stay offline with `weatherAlertsEnabled: false` until they opt in via *Mijn Woning*.
