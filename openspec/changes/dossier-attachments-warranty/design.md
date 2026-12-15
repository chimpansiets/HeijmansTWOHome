# Design

## Context

See `proposal.md` for motivation. `DossierDocument` (`lib/models/dossier_item.dart`) already defines `DateTime? warrantyUntil`, and `HomeInstallation` already defines `int? warrantyYears` (seeded with 2–10 years in `lib/data/default_dossier_data.dart`), while `HomeProfile` defines `deliveryDate` and `warrantyLeadDays`. `HomeRepository` (`lib/services/home_repository.dart`) already serializes the entire app state as a single JSON object under `heijmans_two_home_state_v1`.

## Goals / Non-Goals

**Goals:**
- Keep binary attachments (photos and PDFs) out of `SharedPreferences` by storing copied files under `<appDocumentsDir>/dossier_attachments/<docId>/` and storing only lightweight `DossierAttachment` metadata (relative paths) in JSON.
- Unify document-level (`warrantyUntil`) and installation-level (`deliveryDate + warrantyYears`) warranty data into a clean, deduplicated visual timeline.
- Make JSON backup/restore strictly validated and atomic so corrupt files can never brick the user's state.
- Generate crisp Dutch handover PDFs using `pdf` + `printing` without requiring network connectivity or cloud servers.

**Non-Goals:**
- Cloud Drive / iCloud automatic background sync (users can save the exported `.json` backup to iCloud Drive / Google Drive via the native OS share sheet).
- Bundling multi-megabyte binary PDF/photo attachments inside the `.json` text backup file (note this clearly in the backup UI: JSON backs up all structured state and metadata, while PDF export / OS device backup covers binary files).
- OCR or automatic warranty-date extraction from uploaded PDFs.

## Decisions

1. **`DossierAttachment` metadata & `DossierFileStore`**
   - Add `class DossierAttachment` in `lib/models/dossier_item.dart`: `id`, `fileName`, `mimeType` (`application/pdf`, `image/jpeg`, `image/png`), `relativePath`, `sizeBytes`, `addedAt`.
   - Extend `DossierDocument` with `final List<DossierAttachment> attachments;` defaulting to `const []` in constructor and `fromJson`.
   - Implement `lib/services/dossier_file_store.dart`:
     - Copies picked files (from `file_picker` for PDFs/images or `image_picker` for camera/gallery) into `<appDocumentsDir>/dossier_attachments/<docId>/<id>_<sanitizedName>` so original OS temporary cache files being purged never break saved documents.
     - Enforces a sensible per-file size guard (e.g., 15 MB max) with a clear Dutch warning if exceeded.
     - Deletes files on `deleteAttachment` and `deleteAllForDocument(docId)` when a `DossierDocument` is deleted.
     - For viewing: renders images in an in-app `InteractiveViewer` dialog and PDFs via `printing` (`PdfPreview` or `Printing.sharePdf`) so both work smoothly on iOS/Android without extra native viewer SDKs.

2. **Unified `WarrantyTimelineItem` computation**
   - Create `lib/models/warranty_timeline_item.dart` with `enum WarrantyStatus { expired, expiringSoon, active }` and `WarrantyTimelineItem` (`id`, `title`, `subtitle`, `sourceKind` [`installation` | `document`], `startDate`, `endDate`, `status`, `daysRemaining`, `progress` clamped `0.0..1.0`).
   - Compute `HomeController.warrantyTimelineItems`:
     - From each enabled `HomeInstallation` where `warrantyYears != null && warrantyYears! > 0`: `startDate = profile.deliveryDate`, `endDate = DateTime(d.year + years, d.month, d.day)`.
     - From each `DossierDocument` where `warrantyUntil != null`: `startDate = doc.date`, `endDate = doc.warrantyUntil!`.
     - Classify `daysRemaining < 0` → `expired` (`AppTheme.statusOverdue`), `daysRemaining <= profile.warrantyLeadDays` → `expiringSoon` (`AppTheme.statusSoon`), else → `active` (`AppTheme.statusWarranty` / `AppTheme.statusOk`).
     - Sort ascending by `endDate` (expiring soonest at top, with expired items grouped cleanly or tagged clearly).

3. **Versioned JSON backup & restore in `HomeRepository`**
   - Wrap the serialized `PersistedHomeState` payload in a backup envelope:
     ```json
     {
       "schemaVersion": 1,
       "app": "heijmans_two_home",
       "exportedAt": "2026-12-15T12:00:00.000Z",
       "state": { ...PersistedHomeState payload... }
     }
     ```
   - `HomeRepository.parseBackupJson(String raw)` validates envelope keys (`app == 'heijmans_two_home'`, `schemaVersion <= 1`, valid `state.profile` map) and returns a typed `PersistedHomeState` or throws a structured `BackupValidationException` with a Dutch user message.
   - `HomeController.restoreFromBackup(PersistedHomeState state)` replaces in-memory fields, calls `_persist()`, and calls `notifyListeners()`.
   - When restoring on a new device where relative attachment files don't exist locally, display an informative badge (`Bestand niet lokaal op dit apparaat`) on the attachment chip rather than crashing.

4. **Printable Woningdossier PDF (`DossierPdfExportService`)**
   - Create `lib/services/dossier_pdf_export_service.dart` using `package:pdf/widgets.dart`:
     - Cover header styled with Heijmans TWO Home palette (`#1F4E46` forest primary, `#F6F5F0` warm tint) showing home name, address, delivery date, export date, and condition score.
     - Section 1: *Woningprofiel & geïnstalleerde systemen*.
     - Section 2: *Installaties & servicecontacten* table (name, brand/model, serial number, installer, phone, warranty).
     - Section 3: *Garantie-overzicht* table derived from `warrantyTimelineItems`.
     - Section 4: *Onderhoudshistorie* table of all recorded `MaintenanceLogEntry` items (date, component/task, performer, cost €, notes).
     - Section 5: *Documentenregister* table listing all `DossierDocument` entries, reference numbers, and attachment filenames.
   - Launch via `Printing.layoutPdf` / `Printing.sharePdf` (`printing` package) so users can print directly via AirPrint/Android Print or save/share as PDF.

## Risks / Trade-offs

- **Attachment files excluded from JSON backup** → Explicitly note in the backup sheet (*"JSON bevat alle gegevens en historie; PDF/foto-bijlagen blijven op dit apparaat"*) and keep missing-file handling graceful on restore.
- **Large PDF generation on low-end devices** → Run PDF byte building cleanly and avoid embedding full-resolution raw attachments inline in the summary PDF (list filenames in the register; users can share individual PDF attachments directly).
- **Platform file-picker & camera permissions** → Configure `NSCameraUsageDescription` / `NSPhotoLibraryUsageDescription` in `ios/Runner/Info.plist` and handle Flutter Web cleanly by using bytes/download fallback where `path_provider` is unavailable.

## Migration Plan

- Backward-compatible optional `attachments` field on `DossierDocument` (defaults to `[]`).
- No existing storage key changes (`heijmans_two_home_state_v1` preserved).
