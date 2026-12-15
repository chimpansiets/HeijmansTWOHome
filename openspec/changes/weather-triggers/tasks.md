# Tasks

## 1. Dependencies, Profile Extension & Weather Models

- [ ] 1.1 Add `http` to `pubspec.yaml` and verify `android/app/src/main/AndroidManifest.xml` includes `android.permission.INTERNET`; verify `flutter pub get` and `flutter analyze` succeed cleanly.
- [ ] 1.2 Extend `HomeProfile` (`lib/models/home_profile.dart`) with optional `postcode`, `locationName`, `latitude`, `longitude`, and `weatherAlertsEnabled` (default `false`); verify unit tests cover backward-compatible `fromJson` with legacy profiles and round-trip `toJson`.
- [ ] 1.3 Create `lib/models/weather_alert.dart` defining `WeatherAlertKind`, `WeatherAlert`, `DailyWeatherPoint`, and `WeatherSnapshot` with JSON serialization; verify unit tests cover round-trip serialization.

## 2. Open-Meteo Service & Pure Trigger Evaluator

- [ ] 2.1 Implement `lib/services/open_meteo_service.dart` with injectable `http.Client` for Dutch postcode/city geocoding (normalizing `1234 AB` to `1234`) and single-request `past_days=28&forecast_days=4` daily weather fetch; verify mocked HTTP unit tests cover success, empty geocoding, and timeout/error handling.
- [ ] 2.2 Implement pure `evaluateWeatherTriggers` rules for storm/snowfall (`>= 75 km/h` or `>= 2 cm` in last 48h), night frost (`<= 0 °C` in next 72h during Sep–Mar unless `ext_outdoor_tap` completed this season), and sedum drought (`>= 21` dry days `< 2 mm` only when `hasSedumRoof` is true and not watered in 7d); verify unit tests cover every trigger threshold, suppression rule, and dismissal key.

## 3. State & Cache Persistence

- [ ] 3.1 Extend `PersistedHomeState` and `HomeRepository` (`lib/services/home_repository.dart`) with optional `weatherSnapshot` and `dismissedWeatherEventKeys`; verify unit tests cover backward-compatible loading and persistence.
- [ ] 3.2 Extend `HomeController` (`lib/state/home_controller.dart`) with `activeWeatherAlerts`, `refreshWeatherAlerts({bool force = false})` respecting the 6h cache TTL, `dismissWeatherAlert(String eventKey)`, and automatic alert re-evaluation upon `completeTask`; verify unit tests confirm completing `heat_outdoor_clear` clears an active storm alert immediately.

## 4. UI Integration (`Overzicht`, `Mijn Woning` & Onboarding)

- [ ] 4.1 Render active `WeatherAlert` cards on `lib/screens/home_screen.dart` linking to `showTaskDetailSheet` for `alert.relatedTaskId` with a dismiss button; verify widget tests confirm tapping an alert opens the linked task detail sheet and dismissing removes the card.
- [ ] 4.2 Add `Weer-triggers (Open-Meteo)` opt-in toggle, Dutch postcode/city search picker, last-checked status, and `Nu controleren` button to `lib/screens/profile_screen.dart` (and optional setup in `lib/screens/onboarding_screen.dart` step 3); verify widget tests cover toggling and location display.

## 5. End-to-End Verification

- [ ] 5.1 Run `flutter analyze` and `flutter test` across the full test suite and verify zero analyzer warnings and all tests pass.
