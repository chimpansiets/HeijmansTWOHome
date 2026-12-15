# Tasks

## 1. Dependencies & Domain Models

- [x] 1.1 Add `url_launcher` to `pubspec.yaml` and configure `tel`/`mailto`/`https` query entries in `ios/Runner/Info.plist` and `android/app/src/main/AndroidManifest.xml`; verify `flutter pub get` and `flutter analyze` succeed cleanly.
- [x] 1.2 Create `lib/models/house_passport.dart` (`HomeRoom`, `PaintColorSpec`, `MaterialSpec`, `MaterialKind`) and `lib/data/default_rooms_and_ral.dart` (default Dutch rooms + common RAL swatch presets); add unit tests verifying JSON serialization and RAL preset lookup via `flutter test`.
- [x] 1.3 Extend `HomeInstallation` (`lib/models/dossier_item.dart`) with optional `installerEmail`, `consumableSpec`, and `reorderUrl` plus URL validation helper; verify unit tests cover legacy JSON fallback and valid/invalid URL rejection.

## 2. Persistence, Controller & External Action Launcher

- [x] 2.1 Implement injectable `lib/services/external_action_launcher.dart` wrapping `url_launcher` for `tel:`, `mailto:`, and `https:` URIs with safe scheme checks; verify unit tests cover valid URIs and blocked schemes.
- [x] 2.2 Extend `PersistedHomeState`, `HomeRepository` (`lib/services/home_repository.dart`), and `HomeController` (`lib/state/home_controller.dart`) with `passportRooms` persistence and CRUD methods (`addRoom`, `renameRoom`, `deleteRoom`, `savePaintSpec`, `deletePaintSpec`, `saveMaterialSpec`, `deleteMaterialSpec`); verify unit tests confirm persistence across reload and default seeding for legacy payloads.

## 3. Huispaspoort UI & Actionable Installation Cards

- [x] 3.1 Build `lib/widgets/huispaspoort_tab.dart` and `lib/widgets/add_passport_item_sheet.dart` with real-time search, expandable room cards, paint swatch chips with RAL picker/custom hex input, and material spec cards styled with `AppTheme`; verify widget tests cover adding a paint RAL entry, adding a material spec, and searching by RAL code.
- [x] 3.2 Update `lib/screens/dossier_screen.dart` to use an explicit 3-tab `TabController` (`Documenten`, `Installaties`, `Huispaspoort`) with tab-aware FAB, extend `_editInstallation` with `installerEmail`, `consumableSpec`, and validated `reorderUrl`, and render one-tap `Bellen`, `Mailen`, and `Nabestellen` buttons on installation cards; verify widget tests cover tab switching, URL validation, and launching actions via mocked `ExternalActionLauncher`.

## 4. End-to-End Verification

- [x] 4.1 Run `flutter analyze` and `flutter test` across the full suite and verify zero analyzer warnings and all new and existing tests pass.
