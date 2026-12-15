# Spec Delta

## Purpose

Tracks new-build delivery and post-delivery defects per room with photos and resolution statuses, computes legal and Woningborg aftercare milestones from the home's delivery date, and generates exportable summaries for Heijmans Nazorg.

## ADDED Requirements

### Requirement: Room-based delivery defect logging and status workflow
The application SHALL allow homeowners to create, edit, filter, and delete delivery and post-delivery defects (*opleverpunten*) with a title, room name, description, creation date, optional Heijmans ticket reference, optional scheduled appointment date, and status (`Open`, `Gemeld bij Heijmans`, `Ingepland`, `Opgelost`), and SHALL persist all defects locally.

#### Scenario: Logging a new delivery defect for a room
- **GIVEN** the user opens the *Opleverpunten & Nazorg* tracker
- **WHEN** the user creates a defect titled `Kras op keukenkast` in room `Keuken` with description and taps `Opslaan`
- **THEN** the defect is saved with initial status `Open`, appears under `Keuken` and the `Open` filter, and persists across app restarts

#### Scenario: Updating defect status through the Heijmans Nazorg workflow
- **GIVEN** an existing defect has status `Open`
- **WHEN** the user updates its status to `Gemeld bij Heijmans` with a reference number, then later to `Ingepland` with an appointment date, and finally to `Opgelost`
- **THEN** each status transition is persisted, the resolution timestamp is recorded upon `Opgelost`, and open defect counters decrement immediately

#### Scenario: Filtering defects by room and status
- **GIVEN** defects exist across multiple rooms and statuses
- **WHEN** the user selects the `Gemeld bij Heijmans` status chip or filters by room `Badkamer`
- **THEN** only matching defects are displayed along with accurate counts per status

### Requirement: Photo evidence attachments on defects
The application SHALL allow users to attach one or more local photos from camera or gallery to a defect, preview attached photos inside the defect detail view, and remove attached photos cleanly when edited or when the defect is deleted.

#### Scenario: Attaching and previewing defect photos
- **GIVEN** the user is creating or editing a defect
- **WHEN** the user adds two photos from the device camera or photo library
- **THEN** thumbnails are displayed on the defect card and detail view, tapping a thumbnail opens a full-screen preview, and image files remain accessible offline

#### Scenario: Deleting a defect cleans up its local photo files
- **GIVEN** a defect has locally stored photos attached
- **WHEN** the user confirms deleting the defect
- **THEN** the defect record is removed from persisted state and its local photo files are deleted from app storage

### Requirement: Automatic aftercare milestones derived from delivery date
The application SHALL compute and display an automatic aftercare milestone timeline anchored to the home's delivery date (`deliveryDate`), including the 3-month *onderhoudstermijn* / *5%-regeling* notary deadline (with an approaching warning starting 21 days prior), the 6-month settling inspection (*zettingsscheuren & kitnaden*), and Woningborg warranty milestones (6-year general structural and 10-year major structural).

#### Scenario: Approaching 5%-regeling notary deadline highlights urgency
- **GIVEN** the home's delivery date is 75 days in the past (within 21 days of the 3-month *5%-regeling* deadline) and at least one defect is not `Opgelost`
- **WHEN** the user views the *Mijlpalen* section in *Opleverpunten & Nazorg*
- **THEN** the `3 maanden: Onderhoudstermijn & 5%-regeling` milestone displays an urgent countdown warning reminding the user to notify the notary (*opschortingsrecht*) if defects remain unresolved

#### Scenario: Changing delivery date recalculates all milestones
- **WHEN** the user updates `Opleverdatum` in *Mijn Woning*
- **THEN** all aftercare milestone dates and countdown statuses recalculate immediately without altering recorded defect entries

### Requirement: Exportable Heijmans Nazorg defect summary
The application SHALL generate an exportable summary for Heijmans Nazorg containing the home name, address, delivery date, and selected or all non-resolved defects (grouped by room with status, description, creation date, and reference number) as either shareable plain text or a printable PDF document including defect photo thumbnails.

#### Scenario: Sharing a plain-text Nazorg summary for open defects
- **GIVEN** there are two `Open` defects and one `Opgelost` defect
- **WHEN** the user taps `Exporteer voor Heijmans Nazorg` and chooses `Tekst / e-mail delen` with default open-only scope
- **THEN** the system share sheet opens with a Dutch-formatted summary containing the home details and the two open defects grouped by room, excluding the resolved defect

#### Scenario: Generating a PDF defect report with photos
- **GIVEN** an open defect has at least one attached photo
- **WHEN** the user chooses `PDF-overzicht maken` in the Nazorg export sheet
- **THEN** the application builds a PDF report containing the home header, milestone summary, room-grouped defect list, and embedded photo thumbnails, and opens the native share/print sheet
