# Spec Delta

## ADDED Requirements

### Requirement: Attachment picker and warranty expiry date on document creation and task completion
The application SHALL allow users to pick photo or PDF attachments and an optional `Garantie t/m` (`warrantyUntil`) date inside both the `Document toevoegen aan dossier` sheet and the `Rapport / factuur vastleggen in Dossier` section of task completion.

#### Scenario: Saving a warranty maintenance report with attachment from task completion
- **GIVEN** the user is completing the warranty-required `Volledige technische onderhoudsbeurt warmtepomp` task with `Rapport / factuur vastleggen in Dossier` enabled
- **WHEN** the user attaches a photo of the technician's service report and taps `Opslaan`
- **THEN** the auto-created `Onderhoudsrapport` in `Woningdossier` includes the attached photo and links back to the heat pump task

### Requirement: Warranty timeline and export actions in Woningdossier
The application SHALL display the `Garantie-tijdlijn` overview and provide `PDF exporteren` and `JSON back-up` actions directly from the `Woningdossier` app bar menu (with backup/restore also accessible from `Mijn Woning`).

#### Scenario: Accessing dossier PDF export from Woningdossier menu
- **WHEN** the user opens the overflow menu on `Woningdossier` and selects `Exporteer als PDF`
- **THEN** the printable `Woningdossier` PDF is generated and presented in the native print/share preview
