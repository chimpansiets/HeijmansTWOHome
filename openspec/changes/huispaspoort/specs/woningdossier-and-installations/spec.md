# Spec Delta

## ADDED Requirements

### Requirement: Installation consumable specifications and one-tap contact and reorder actions
The application SHALL extend installation records in `Woningdossier` with optional `installerEmail`, `consumableSpec` (such as WTW filter type/dimensions or Quooker filter SKU), and `reorderUrl`, and SHALL display one-tap `Bellen`, `Mailen`, and `Nabestellen` action buttons on each installation card whenever the corresponding phone number, email address, or valid `https://` URL is populated.

#### Scenario: One-tap reorder and installer contact actions appear when configured
- **GIVEN** the `WTW-ventilatie-unit` installation has phone `088-1234567`, email `service@installateur.nl`, consumable spec `Zehnder Q350 ISO Coarse + ePM1 (F7)`, and reorder URL `https://example.nl/wtw-filters`
- **WHEN** the user views the `Installaties` tab in `Woningdossier`
- **THEN** the card highlights the consumable spec and renders enabled `Bellen`, `Mailen`, and `Nabestellen` buttons that launch the OS dialer (`tel:`), mail client (`mailto:`), or external browser (`https:`) respectively

#### Scenario: Missing contact or URL hides unavailable action buttons
- **GIVEN** an installation has an empty phone number, no email, and no reorder URL
- **WHEN** the user views the `Installaties` tab
- **THEN** `Bellen`, `Mailen`, and `Nabestellen` buttons are omitted cleanly without rendering broken actions

#### Scenario: Invalid reorder URL is rejected when editing an installation
- **WHEN** the user enters a non-HTTP(S) reorder URL (such as `javascript:alert(1)`) in the installation editor
- **THEN** the form displays a Dutch validation error (`Voer een geldige https:// link in`) and does not save the invalid URL

### Requirement: Huispaspoort tab integrated into Woningdossier
The application SHALL include `Huispaspoort` as a top-level tab inside `Woningdossier` alongside `Documenten` and `Installaties`, with the floating action button adapting to add a document on `Documenten` or a room/paint/material item on `Huispaspoort`.

#### Scenario: Switching to the Huispaspoort tab adapts the action button
- **WHEN** the user switches from `Documenten` to `Huispaspoort` inside `Woningdossier`
- **THEN** the room-by-room passport view renders and the primary floating action button switches from adding a document to adding a paint/material entry or room
