# Design

## Context

See `proposal.md` for motivation. Heijmans TWO Home currently stores all app state as a single JSON payload under `heijmans_two_home_state_v1` in `SharedPreferences` via `HomeRepository`, managed by a single `HomeController` (`ChangeNotifier`) and rendered across a 4-tab `AppShell` (`Overzicht`, `Onderhoud`, `Dossier`, `Woning`) using `AppTheme`. `HomeProfile` already captures `deliveryDate`, `homeName`, and `address`, and computes the 6-month `isInConstructionDustPhase()`.

## Goals / Non-Goals

**Goals:**
- Provide a first-class *Opleverpunten & Nazorg* tracker grounded in Dutch new-build conventions (*onderhoudstermijn*, *5%-regeling* notaris, *zettingsscheuren*, Woningborg).
- Preserve full backward compatibility with existing `heijmans_two_home_state_v1` JSON state (missing `deliveryDefects` defaults to an empty list).
- Store defect photos reliably as local files in the app's documents directory rather than base64 strings inside `SharedPreferences`.
- Keep the 4-tab `AppShell` clean by entering `AftercareScreen` via `Overzicht` (banner + quick action) and a dedicated entry card/header action in `DossierScreen`.

**Non-Goals:**
- Direct API integration with the Heijmans online customer portal (*Mijn Heijmans*) — export uses standard shareable text/email and PDF.
- Cloud sync or multi-user collaboration on defects.
- Legal advice engine; milestone copy provides clear informative reminders only.

## Decisions

1. **Data model & backward-compatible persistence**
   - Add `lib/models/delivery_defect.dart` with:
     - `enum DefectStatus { open, reportedToHeijmans, scheduled, resolved }` with Dutch labels (`Open`, `Gemeld bij Heijmans`, `Ingepland`, `Opgelost`) and status colors aligned with `AppTheme` (`statusOverdue`, `statusSoon`, `forestPrimary`, `statusOk`).
     - `class DeliveryDefect` (`id`, `title`, `room`, `description`, `status`, `createdAt`, `updatedAt`, `resolvedAt`, `heijmansReference`, `scheduledDate`, `photoRelativePaths`).
     - `class AftercareMilestone` (computed value object, not persisted: `id`, `title`, `subtitle`, `targetDate`, `status` [`upcoming`, `approaching`, `passed`], `legalHint`).
   - Add `deliveryDefects` to `PersistedHomeState` in `lib/services/home_repository.dart`, defaulting to `const []` when absent in older saved payloads.
   - *Alternative considered*: Creating a separate `SharedPreferences` key for defects. Rejected so JSON backup/restore (in `dossier-attachments-warranty`) captures the full state consistently in one `PersistedHomeState`.

2. **Photo storage strategy**
   - Store defect photos under `<appDocumentsDir>/defect_photos/<defectId>/<uuid>.jpg`, persisting only relative paths (`defect_photos/...`) in `DeliveryDefect.photoRelativePaths`.
   - Use a small `LocalPhotoStore` helper service (`lib/services/local_photo_store.dart`) that compresses picked images (`maxWidth: 1600`, `imageQuality: 82`) via `image_picker` and deletes files on photo removal or defect deletion.
   - On Flutter Web (`kIsWeb`), fall back gracefully by disabling local file storage or informing the user that local photo capture requires iOS/Android.
   - *Alternative considered*: Storing base64 in `SharedPreferences`. Rejected due to platform size limits and slow JSON decode times.

3. **Milestone computation rules**
   - Compute milestones dynamically in `HomeController.aftercareMilestones` from `_profile.deliveryDate` using exact calendar month/year offsets (`DateTime(y, m + 3, d)`, `m + 6`, `y + 6`, `y + 10`):
     - **3 months**: *Onderhoudstermijn & 5%-regeling (notaris)* — warning window: 21 days before target date (`daysRemaining >= 0 && daysRemaining <= 21`).
     - **6 months**: *Zettingscontrole (krimpscheuren & kitnaden)* — aligns with end of `bouwstof-fase`.
     - **6 years**: *Woningborg algemene garantie (6 jaar)* — general structural & finishing warranty period.
     - **10 years**: *Woningborg ernstige constructieve gebreken (10 jaar)* — major structural warranty period.
   - *Alternative considered*: Persisting milestones as editable tasks. Rejected because milestones are legal dates strictly derived from `deliveryDate`; computing them dynamically prevents stale dates when `deliveryDate` is corrected.

4. **Heijmans Nazorg export service**
   - Create `lib/services/nazorg_export_service.dart` supporting:
     - Plain-text summary formatted cleanly in Dutch (home name, address, delivery date, count of included points, room-grouped bullet items with status, date, ref, description) shared via `share_plus`.
     - PDF generation using the `pdf` package embedding home header, milestone table, room-grouped defects, and scaled photo thumbnails when files exist, shared via `share_plus` (`XFile.fromData`).
   - Provide an export scope toggle in the bottom sheet (`Alleen openstaande punten` default vs `Alle opleverpunten inclusief opgelost`).

5. **Navigation & UI integration**
   - Keep `AppShell` at 4 tabs to avoid crowding bottom navigation.
   - Add `AftercareScreen` (`lib/screens/aftercare_screen.dart`) with two sections/tabs (`Opleverpunten` and `Mijlpalen`), room & status filter chips, FAB `Opleverpunt`, and AppBar `Exporteren` action.
   - On `HomeScreen`: render an `Opleverpunten & Nazorg` banner below the `Bouwstof-fase` banner whenever `controller.openDeliveryDefects.isNotEmpty || controller.hasApproachingAftercareMilestone`, and add an entry tile in `DossierScreen` so it remains permanently reachable.

## Risks / Trade-offs

- **Local photo files lost on app uninstall** → Mitigate by storing relative paths cleanly and allowing PDF export for durable record keeping (and future backup integration).
- **Platform permissions for camera/gallery on iOS/Android** → Add `NSCameraUsageDescription` / `NSPhotoLibraryUsageDescription` to `ios/Runner/Info.plist` during implementation and handle denied permissions with a clear Dutch SnackBar.
- **Dutch legal phrasing accuracy** → Frame 5%-regeling and Woningborg milestone descriptions as informative homeowner checklists rather than legal counsel, referencing the homeowner's *koop-/aannemingsovereenkomst*.

## Migration Plan

- Backward-compatible schema addition to `PersistedHomeState` (`deliveryDefects` defaults to `[]`).
- No data migration required; existing users keep all profile, task, and dossier data untouched.
- Rollback: removing the new files and ignoring the optional `deliveryDefects` JSON key leaves the existing app fully functional.
