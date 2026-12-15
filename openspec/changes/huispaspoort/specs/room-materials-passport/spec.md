# Spec Delta

## Purpose

Provides a searchable room-by-room home passport recording paint brands, RAL/color codes with visual swatches, flooring, tiles, grout, and sealant specifications for touch-ups, renovations, and hardware-store visits.

## ADDED Requirements

### Requirement: Room-by-room home passport management
The application SHALL provide a `Huispaspoort` view pre-populated with standard Dutch rooms (`Woonkamer`, `Keuken`, `Hal & Trap`, `Badkamer`, `Slaapkamer`, `Buitenzijde`) and SHALL allow homeowners to add custom rooms, rename rooms, and remove rooms while persisting all room entries locally.

#### Scenario: Adding a custom room to Huispaspoort
- **GIVEN** the user opens the `Huispaspoort` tab in `Woningdossier`
- **WHEN** the user adds a new room named `Zolder / Werkkamer`
- **THEN** `Zolder / Werkkamer` appears in the room list, can hold paint and material entries, and persists across app restarts

### Requirement: Paint color specifications with visual swatches
The application SHALL allow users to record paint entries per room containing surface (`Wanden`, `Plafond`, `Kozijnen`, `Deuren`, `Buitenhoutwerk`, or custom), brand, product/finish (e.g., *Mat*, *Zijdeglans*), color name and RAL/NCS/color code, and a visual color swatch derived either from a built-in common RAL preset or a chosen hex color.

#### Scenario: Saving a paint record with a RAL preset renders its visual swatch
- **GIVEN** the user is adding a paint color to `Woonkamer`
- **WHEN** the user enters brand `Sikkens`, product `Alphacryl Pure Mat SF`, selects preset `RAL 9010 (Zuiver wit)` for surface `Wanden`, and saves
- **THEN** the `Woonkamer` card displays a rendered color swatch circle next to `RAL 9010`, brand, surface, and finish details

#### Scenario: Custom hex color swatch for non-RAL paints
- **WHEN** the user enters a non-RAL color code such as `Farrow & Ball Skimming Stone` and picks a custom hex swatch `#DFD6CB`
- **THEN** the saved paint entry renders the `#DFD6CB` swatch alongside the color name and code

### Requirement: Flooring, tile, grout, and sealant material specifications
The application SHALL allow users to record material specifications per room categorized by type (`Vloer`, `Wandtegels`, `Vloertegels`, `Kit & Voeg`, `Plinten & Afwerking`, `Overig`), storing title, brand/model, color or article code, supplier, and notes (such as batch number, dimensions, or cleaning advice).

#### Scenario: Recording bathroom tiles and sealant colors
- **GIVEN** the user selects room `Badkamer`
- **WHEN** the user adds a `Kit & Voeg` entry with brand `Ottoseal`, color `Jasmijn / C02`, and notes `Sanitairkit douchevloer`
- **THEN** the material specification is displayed under `Badkamer` with its category badge, brand, color code, and notes

### Requirement: Instant search across rooms, paint codes, and materials
The application SHALL provide a search bar in `Huispaspoort` that filters rooms and entries in real time across room names, paint brands, RAL/color codes, material types, suppliers, and notes.

#### Scenario: Searching by RAL code finds matching rooms immediately
- **GIVEN** `Buitenzijde` has a paint entry with code `RAL 7016` and `Keuken` has `RAL 9010`
- **WHEN** the user types `7016` into the `Huispaspoort` search field
- **THEN** only `Buitenzijde` and its matching `RAL 7016` entry are shown
