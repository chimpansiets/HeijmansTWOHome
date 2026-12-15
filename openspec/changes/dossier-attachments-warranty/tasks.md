# Tasks

## 1. Dependencies & Extended Dossier/Warranty Models

- [ ] 1.1 Add `file_picker`, `image_picker`, `path_provider`, `pdf`, `printing`, and `share_plus` to `pubspec.yaml` and configure iOS camera/photo usage descriptions in `ios/Runner/Info.plist`; verify `flutter pub get` and `flutter analyze` succeed cleanly.
- [ ] 1.2 Add `DossierAttachment` and backward-compatible `attachments` list to `DossierDocument` (`lib/models/dossier_item.dart`) and create `lib/models/warranty_timeline_item.dart`; verify unit tests cover legacy `DossierDocument.fromJson` compatibility and `DossierAttachment` round-trip serialization.

## 2. File Storage, Warranty Timeline & Backup Services

- [ ] 2.1 Implement `lib/services/dossier_file_store.dart` to copy picked photo/PDF files into `<appDocumentsDir>/dossier_attachments/<docId>/`, enforce the 15 MB size limit, resolve paths safely, and delete individual or document-scoped files; verify unit tests cover copy, size rejection, missing-file fallback, and cleanup.
- [ ] 2.2 Add versioned `exportBackupJson` and validated `parseBackupJson` (with `BackupValidationException`) to `HomeRepository` (`lib/services/home_repository.dart`); verify unit tests cover full state round-trip backup/restore and rejection of invalid/corrupt JSON payloads.
- [ ] 2.3 Extend `HomeController` (`lib/state/home_controller.dart`) with `warrantyTimelineItems` (combining `DossierDocument.warrantyUntil` and enabled `HomeInstallation.warrantyYears`), attachment cleanup on `deleteDossierDocument`, attachment support in `completeTask`, and `exportBackupJson()` / `restoreBackupJson()`; verify unit tests cover lead-day `expiringSoon` classification and delivery-date recalculation.

## 3. Printable Woningdossier PDF Service

- [ ] 3.1 Implement `lib/services/dossier_pdf_export_service.dart` generating the multi-section Dutch Woningdossier PDF (profile, installations, warranty table, maintenance history, document register); verify unit tests assert non-empty valid PDF bytes (`%PDF-`) for both empty-history and populated-history states.

## 4. UI Integration (`Woningdossier`, Sheets & `Mijn Woning`)

- [ ] 4.1 Create `lib/widgets/warranty_timeline_card.dart` rendering sorted horizontal warranty expiry bars with `Actief` / `Verloopt binnenkort` / `Verlopen` badges styled with `AppTheme`, and integrate it plus attachment chips (preview/share) and `PDF exporteren` / `JSON back-up` menu actions into `lib/screens/dossier_screen.dart`; verify widget tests cover timeline rendering and attachment chip display.
- [ ] 4.2 Update `lib/widgets/add_dossier_sheet.dart` and `lib/widgets/task_detail_sheet.dart` with photo/PDF attachment pickers and optional `Garantie t/m` date picker, and add a `Back-up & Herstel` card to `lib/screens/profile_screen.dart` with confirmation dialog before restore; verify widget tests cover adding a warranty date and restore confirmation flow.

## 5. End-to-End Verification

- [ ] 5.1 Run `flutter analyze` and `flutter test` across the full test suite and verify zero analyzer warnings and all tests pass.
