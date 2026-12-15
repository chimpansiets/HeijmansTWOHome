# Proposal

## Why

Currently, `DossierDocument` records in `Woningdossier` only store text metadata (title, provider, reference number, notes) without real PDF or photo attachments, `HomeInstallation.warrantyYears` and `DossierDocument.warrantyUntil` are not aggregated into a visual expiry view, and all app data lives solely in device-local `SharedPreferences` with no backup/restore or printable handover report. Homeowners who need to prove warranty compliance to a manufacturer, switch phones, or hand over a complete *Woningdossier* to future buyers need real file attachments, a clear warranty timeline, JSON backup/restore, and a printable PDF dossier export.

## What Changes

- Support real **photo and PDF file attachments** on `DossierDocument` (picked from camera, photo gallery, or device files), persisted safely in local app storage with in-app viewing/sharing and automatic file cleanup on delete.
- Allow capturing an attachment and optional `warrantyUntil` expiry date both in `AddDossierSheet` and when saving a maintenance report/invoice from `TaskDetailSheet`.
- Add a visual **Garantie-tijdlijn** (Warranty Expiry Timeline) inside `Woningdossier` consolidating `DossierDocument.warrantyUntil` and `HomeInstallation.warrantyYears` (anchored to `HomeProfile.deliveryDate`), color-coded into active (`Actief`), expiring soon within `warrantyLeadDays` (`Verloopt binnenkort`), and expired (`Verlopen`) horizontal progress bars sorted by expiry date.
- Add **JSON backup & restore** for `HomeRepository` (`PersistedHomeState`) accessible from *Mijn Woning* and `Woningdossier`, with schema validation and explicit confirmation before overwriting local state.
- Add a **printable Woningdossier PDF export** generating a clean multi-section Dutch handover report (home profile, active installations & serial numbers, warranty status table, maintenance execution history, and document register) shareable or printable via the OS share/print sheet.

## Capabilities

### New Capabilities
- `dossier-attachments-and-export`: Local photo and PDF attachments on housing documents, visual warranty expiry timeline, validated JSON state backup/restore, and printable Woningdossier PDF export.

### Modified Capabilities
- `woningdossier-and-installations`: Support attaching photo/PDF files and setting warranty expiry dates when adding or saving dossier documents, and integrate the warranty timeline and export actions into `Woningdossier`.

## Impact

- Models: Extend `DossierDocument` (`lib/models/dossier_item.dart`) with backward-compatible `attachments` (`List<DossierAttachment>` containing `id`, `fileName`, `mimeType`, `relativePath`, `sizeBytes`, `addedAt`); add `WarrantyTimelineItem` model (`lib/models/warranty_timeline_item.dart`).
- Services: New `lib/services/dossier_file_store.dart` (local attachment storage & cleanup), `lib/services/dossier_pdf_export_service.dart` (printable PDF generation), and JSON export/import methods (`exportJsonBackup`, `importJsonBackup`) on `HomeRepository` (`lib/services/home_repository.dart`).
- State: Extend `HomeController` (`lib/state/home_controller.dart`) with attachment-aware `addDossierDocument` / `deleteDossierDocument` / `completeTask`, `warrantyTimelineItems`, `exportBackupJson()`, and `restoreBackupJson(String)`.
- UI: Update `lib/screens/dossier_screen.dart`, `lib/widgets/add_dossier_sheet.dart`, `lib/widgets/task_detail_sheet.dart`, and `lib/screens/profile_screen.dart` (Backup & Herstel section), plus new `lib/widgets/warranty_timeline_card.dart` styled with `AppTheme`.
- Dependencies (`pubspec.yaml`): `file_picker`, `image_picker`, `path_provider`, `pdf`, `printing`, `share_plus`.
