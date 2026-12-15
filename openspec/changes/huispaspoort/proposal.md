# Proposal

## Why

Two years after moving into a new-build home, homeowners frequently need to touch up a scuffed wall, match bathroom grout/kit, identify the PVC floor batch, or quickly reorder the exact WTW filter size or call their installer—yet paint tins have faded labels and specs are scattered across emails and supplier quotes. Currently, `Woningdossier` stores high-level documents and basic `HomeInstallation` text notes, with no structured room-by-room materials & paint passport or one-tap call, email, and reorder actions on installations.

## What Changes

- Add a *Huispaspoort* (Room-by-Room Materials & Paint Color Passport) accessible as a dedicated tab in `Woningdossier`, pre-seeded with standard Dutch home spaces (*Woonkamer*, *Keuken*, *Hal & Trap*, *Badkamer*, *Slaapkamer*, *Buitenzijde*) and customizable with user-defined rooms.
- Allow homeowners to store **paint color records** per room (surface such as *Wanden*, *Plafond*, *Kozijnen*, brand such as *Sikkens* / *Sigma* / *Flexa*, product line, RAL/NCS/color code, finish/sheen, and a visual color swatch rendered from a hex color or built-in RAL color lookup).
- Allow homeowners to store **material & finish records** per room (category such as *Vloer*, *Wandtegels*, *Vloertegels*, *Kit & Voeg*, *Vensterbank / Plinten*, *Raamdecoratie*, brand/model, color/article code, supplier, and batch/maintenance notes).
- Add cross-room search across paint codes, RAL numbers, brands, and materials so homeowners standing in a hardware store (*bouwmarkt*) can look up any color or spec in seconds.
- Extend `HomeInstallation` with structured consumable/filter specifications (e.g., filter type/dimensions, article code, reorder URL, installer email) and one-tap **Bellen** (`tel:`), **Mailen** (`mailto:`), and **Nabestellen** (`https:`) action buttons on each installation card.

## Capabilities

### New Capabilities
- `room-materials-passport`: Room-by-room home passport storing paint colors with visual swatches and RAL/color codes, flooring/tile/grout/kit material specifications, custom rooms, and instant search.

### Modified Capabilities
- `woningdossier-and-installations`: Add structured consumable/filter specifications, installer email, reorder links, and one-tap call/email/reorder actions to installations, and integrate the `Huispaspoort` tab in `Woningdossier`.

## Impact

- Models & data: New `lib/models/house_passport.dart` (`HomeRoom`, `PaintColorSpec`, `MaterialSpec`, `MaterialKind`) and `lib/data/default_rooms_and_ral.dart` (default Dutch rooms + common Dutch architectural RAL swatches like RAL 9010, RAL 9016, RAL 9001, RAL 7016, RAL 7021, RAL 9005). Extend `HomeInstallation` (`lib/models/dossier_item.dart`) with optional `installerEmail`, `consumableSpec`, `reorderUrl`.
- State & persistence: Extend `HomeController` (`lib/state/home_controller.dart`) and `PersistedHomeState` / `HomeRepository` (`lib/services/home_repository.dart`) with backward-compatible `passportRooms` JSON storage.
- UI: Update `lib/screens/dossier_screen.dart` to a 3-tab `TabBar` (`Documenten`, `Installaties`, `Huispaspoort`), add `lib/widgets/huispaspoort_tab.dart`, `lib/widgets/add_passport_item_sheet.dart`, and one-tap action chips on installation cards using `AppTheme`.
- Dependencies (`pubspec.yaml`): `url_launcher` (for `tel:`, `mailto:`, and external `https:` reorder URLs).
