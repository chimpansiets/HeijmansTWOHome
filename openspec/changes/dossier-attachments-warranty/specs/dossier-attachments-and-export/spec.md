# Spec Delta

## Purpose

Enables attaching local photo and PDF files to housing dossier documents, visualizing all warranty expiry dates on a unified timeline, backing up and restoring all app data as JSON, and exporting a printable Woningdossier PDF.

## ADDED Requirements

### Requirement: Local photo and PDF attachments on dossier documents
The application SHALL allow users to attach one or more photo (JPEG/PNG) or PDF files to any `DossierDocument` from camera, photo gallery, or device files, store copies locally inside app-managed storage, display attachment badges and preview/open actions on the document card, and delete associated local files when an attachment or document is removed.

#### Scenario: Attaching a PDF invoice to a new dossier document
- **GIVEN** the user opens `Document toevoegen aan dossier`
- **WHEN** the user picks a PDF file `warmtepomp-beurt-2027.pdf`, enters a title, and saves
- **THEN** the file is copied into local app storage, the saved document card displays a PDF attachment chip with filename and size, and tapping the chip opens or shares the PDF

#### Scenario: Deleting a document cleans up its attached files
- **GIVEN** a dossier document has two locally stored attachments
- **WHEN** the user deletes that document from `Woningdossier`
- **THEN** both the document record and its stored attachment files are removed

### Requirement: Visual warranty expiry timeline
The application SHALL compute and display a visual `Garantie-tijdlijn` combining every `DossierDocument` with a `warrantyUntil` date and every enabled `HomeInstallation` with `warrantyYears` (calculated from `deliveryDate`), sorted soonest-expiring first, with horizontal elapsed-time bars and status badges (`Actief`, `Verloopt binnenkort` within `warrantyLeadDays`, or `Verlopen`).

#### Scenario: Expiring warranty is highlighted within the configured lead window
- **GIVEN** `warrantyLeadDays` is 30 days and the WTW installation has a 2-year warranty expiring in 18 days from today
- **WHEN** the user opens the `Garantie-tijdlijn` section in `Woningdossier`
- **THEN** the WTW warranty bar appears near the top with status `Verloopt binnenkort` and shows the exact expiry date and remaining days

#### Scenario: Updating delivery date recalculates installation warranty bars
- **WHEN** the user changes `Opleverdatum` in *Mijn Woning*
- **THEN** all installation-derived warranty end dates in `Garantie-tijdlijn` update automatically while explicit document `warrantyUntil` dates remain preserved

### Requirement: Validated JSON backup export and restore
The application SHALL allow users to export the full persisted home state as a versioned `.json` backup file via the system share/save sheet, and to restore from a previously exported `.json` file after structural validation and explicit user confirmation before replacing current data.

#### Scenario: Exporting and restoring a valid JSON backup
- **GIVEN** the user has logged maintenance history, custom tasks, and dossier records
- **WHEN** the user taps `Back-up exporteren (JSON)` and later imports that file via `Back-up herstellen` and confirms replacement
- **THEN** the application validates the backup schema, restores the profile, maintenance logs, usage counters, custom tasks, dossier documents, and installations, and immediately refreshes all screens

#### Scenario: Rejecting a malformed or incompatible backup file
- **WHEN** the user selects a corrupt JSON file or a JSON file missing required home-state structure during restore
- **THEN** the application displays a clear Dutch error message (`Ongeldig back-upbestand`) and leaves existing local data untouched

### Requirement: Printable Woningdossier PDF export
The application SHALL generate a structured, printable Dutch `Woningdossier` PDF containing the home profile summary, enabled installations with brand/model/serial/installer details, warranty overview table, chronological maintenance log history, and housing document register, and present it in the native print/share preview.

#### Scenario: Generating a complete Woningdossier PDF
- **GIVEN** the home has active installations, recorded maintenance logs, and dossier documents
- **WHEN** the user taps `Woningdossier PDF exporteren` in `Woningdossier`
- **THEN** the application generates a valid multi-section Dutch PDF document with page headers/footers and opens the OS print or share sheet
