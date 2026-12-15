# Woningdossier and Installations

## Purpose

Stores the homeowner's key housing documents, warranty certificates, maintenance reports, and invoices alongside a profile-filtered registry of home installations and installer contact details.

## Requirements

### Requirement: Housing document repository and filtering
The application SHALL maintain a list of housing documents categorized as `Garantiebewijs`, `Onderhoudsrapport`, `Factuur`, `Handleiding`, or `Opleverdocument`, pre-seeded with delivery-date-anchored starter documents, and SHALL allow users to filter by document type, add new documents with optional task linkage, and delete documents.

#### Scenario: Filtering documents by type on Woningdossier
- **GIVEN** the user is on the `Documenten & Facturen` tab of `Woningdossier`
- **WHEN** the user selects the `Garantiebewijs` filter chip
- **THEN** only documents of type `Garantiebewijs` are displayed with their date, provider, reference number, and warranty end date tags

#### Scenario: Adding a document linked to a maintenance task
- **WHEN** the user saves a new document via the `Document` sheet and selects a linked maintenance task
- **THEN** the document appears at the top of `Woningdossier` and is listed under `Gekoppelde dossierdocumenten` on that task's detail sheet

### Requirement: Profile-filtered home installations registry
The application SHALL display an `Installaties` tab in `Woningdossier` listing installed systems filtered by the home's active system toggles, and SHALL allow users to edit each installation's brand/model, serial number, installer name, installer phone number, and notes.

#### Scenario: Installations list reflects enabled home systems
- **GIVEN** `Quooker` is disabled and `Groendak / Sedumdak` is enabled in the home profile
- **WHEN** the user opens the `Installaties` tab
- **THEN** `Sedumdak / Groendak` is listed while `Quooker & CUBE` is excluded

#### Scenario: Editing installation metadata persists changes
- **WHEN** the user taps an installation card, updates its brand/model, serial number, installer contact, or notes, and taps `Gegevens opslaan`
- **THEN** the updated installation metadata is shown immediately and persisted locally
