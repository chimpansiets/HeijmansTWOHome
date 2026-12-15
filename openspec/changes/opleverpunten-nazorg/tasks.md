# Tasks

## 1. Dependencies & Domain Models

- [x] 1.1 Add `image_picker`, `path_provider`, `share_plus`, and `pdf` to `pubspec.yaml` and configure iOS camera/photo usage descriptions in `ios/Runner/Info.plist`; verify `flutter pub get` and `flutter analyze` succeed cleanly.
- [x] 1.2 Create `lib/models/delivery_defect.dart` with `DefectStatus`, `DeliveryDefect` (with `toJson`/`fromJson`/`copyWith`), `AftercareMilestone`, and default Dutch room presets; add unit tests verifying JSON round-trip serialization and default field handling via `flutter test`.

## 2. State, Persistence & Photo Storage

- [x] 2.1 Implement `lib/services/local_photo_store.dart` to save picked photos to `<appDocumentsDir>/defect_photos/<defectId>/`, resolve absolute paths, and delete individual or defect-scoped photo files; verify unit tests cover save, resolve, and cleanup behavior.
- [x] 2.2 Extend `PersistedHomeState` and `HomeRepository` (`lib/services/home_repository.dart`) to load and save `deliveryDefects` with backward-compatible fallback when the key is missing; verify unit tests pass for both legacy payloads and new defect payloads.
- [x] 2.3 Extend `HomeController` (`lib/state/home_controller.dart`) with defect CRUD (`addDeliveryDefect`, `updateDeliveryDefect`, `updateDefectStatus`, `deleteDeliveryDefect`), `openDeliveryDefects`, `aftercareMilestones`, and `hasApproachingAftercareMilestone`; verify unit tests cover status transitions, `resolvedAt` timestamps, and milestone recalculation when `deliveryDate` changes.

## 3. Heijmans Nazorg Export Service

- [x] 3.1 Implement `lib/services/nazorg_export_service.dart` to build Dutch plain-text summaries (grouped by room, filtered by open-only or all) and PDF defect reports with optional photo thumbnails; verify unit tests assert plain-text formatting, scope filtering, and non-empty PDF byte generation.

## 4. UI Implementation & Dashboard Integration

- [x] 4.1 Create `lib/widgets/add_defect_sheet.dart` and defect detail/edit sheet supporting room selection, status updates, Heijmans reference number, appointment date, and multi-photo add/preview/remove using `AppTheme`; verify widget tests cover creating and editing a defect.
- [x] 4.2 Create `lib/screens/aftercare_screen.dart` with `Opleverpunten` (status & room filters, room-grouped cards) and `Mijlpalen` (3-month 5%-regeling warning, 6-month settling check, 6/10-year Woningborg timeline) plus Nazorg export bottom sheet; verify widget tests cover filtering and milestone rendering.
- [x] 4.3 Wire `Opleverpunten & Nazorg` alert banner into `lib/screens/home_screen.dart` and permanent access card into `lib/screens/dossier_screen.dart`; verify widget tests confirm the banner appears when open defects or an approaching milestone exists and navigates to `AftercareScreen`.

## 5. End-to-End Verification

- [x] 5.1 Run `flutter analyze` and `flutter test` across the full suite and verify zero analyzer warnings and all new and existing tests pass.
