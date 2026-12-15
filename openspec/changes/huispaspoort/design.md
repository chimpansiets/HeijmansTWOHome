# Design

## Context

See `proposal.md` for motivation. `DossierScreen` (`lib/screens/dossier_screen.dart`) currently hosts a 2-tab `DefaultTabController` (`Documenten & Facturen` and `Installaties`) backed by `HomeController.dossierDocuments` and `HomeController.installations`. `HomeInstallation` (`lib/models/dossier_item.dart`) already stores `installerName`, `installerPhone`, `serialNumber`, `warrantyYears`, and `notes` (which currently asks users to write filter types in free-form notes).

## Goals / Non-Goals

**Goals:**
- Provide a crisp, hardware-store-ready `Huispaspoort` right inside `Woningdossier` without adding a 5th bottom navigation tab.
- Make paint swatches immediately recognizable with built-in common Dutch RAL presets (e.g., RAL 9010, RAL 9016, RAL 9001, RAL 7016, RAL 7021, RAL 7035, RAL 9005, RAL 6009) plus free hex input.
- Turn `HomeInstallation` from passive text into actionable one-tap `Bellen`, `Mailen`, and `Nabestellen` cards using `url_launcher` with safe scheme validation.

**Non-Goals:**
- Camera-based colorimeter / spectrophotometer paint matching (phone camera white balance makes RAL matching unreliable).
- Full room-measurement / floorplan CAD editor.
- Affiliate or vendor-locked filter store integrations (homeowner pastes any trusted `https://` reorder URL).

## Decisions

1. **Data model (`lib/models/house_passport.dart`)**
   - `enum MaterialKind { flooring, wallTile, floorTile, groutSealant, trim, windowCovering, other }` with Dutch labels (`Vloer`, `Wandtegels`, `Vloertegels`, `Kit & Voeg`, `Plinten & Afwerking`, `Raamdecoratie`, `Overig`) and Material icons.
   - `class PaintColorSpec`: `id`, `surface`, `brand`, `productLine`, `colorCode` (e.g. `RAL 9010`), `colorName`, `finish` (e.g. `Mat`, `Zijdeglans`), `swatchHex` (`int` ARGB, e.g. `0xFFF4F2EA`), `notes`.
   - `class MaterialSpec`: `id`, `kind` (`MaterialKind`), `title`, `brandModel`, `colorOrArticleCode`, `supplier`, `notes`.
   - `class HomeRoom`: `id`, `name`, `iconName` (mapped safely to Material icons), `paints` (`List<PaintColorSpec>`), `materials` (`List<MaterialSpec>`).
   - Seed `createDefaultPassportRooms()` when `passportRooms` is absent in persisted JSON (`Woonkamer`, `Keuken`, `Hal & Trap`, `Badkamer`, `Slaapkamer`, `Buitenzijde`) so the screen immediately feels structured and inviting on first open.

2. **`HomeInstallation` backward-compatible extension**
   - Add three optional nullable fields to `HomeInstallation` (`lib/models/dossier_item.dart`):
     - `final String? installerEmail;`
     - `final String? consumableSpec;` (e.g. `ISO Coarse + ePM1 (F7) 500x160mm`)
     - `final String? reorderUrl;`
   - Validate `reorderUrl` before saving and before launching: accept only `Uri.tryParse` with `scheme == 'https'` or `scheme == 'http'` and a non-empty host.
   - Wrap `url_launcher` (`launchUrl`) behind a thin injectable `ExternalActionLauncher` (`lib/services/external_action_launcher.dart`) so widget tests can verify `tel:`, `mailto:`, and `https:` launches without platform channel crashes, and handle launch failure with a friendly Dutch SnackBar.

3. **3-tab `DossierScreen` with reactive FAB**
   - Replace `DefaultTabController` in `DossierScreen` with an explicit `TabController(length: 3, vsync: this)` so `_DossierScreenState` listens to tab index changes and adapts the FAB:
     - Tab 0 (`Documenten`): FAB `Document` → `showAddDossierSheet`
     - Tab 1 (`Installaties`): No FAB (installations are profile-driven and edited by tapping cards)
     - Tab 2 (`Huispaspoort`): FAB `Toevoegen` → opens choice sheet for `Verfkleur`, `Materiaal`, or `Kamer toevoegen`.
   - Shorten Tab 0 label from `Documenten & Facturen` to `Documenten` so all 3 tabs fit cleanly on 375px iPhone screens without wrapping.

4. **Built-in Dutch RAL color swatch catalog**
   - Provide `lib/data/default_rooms_and_ral.dart` with ~20 most common Dutch architectural RAL colors (`RAL 9010`, `RAL 9016`, `RAL 9001`, `RAL 9003`, `RAL 9005`, `RAL 7016`, `RAL 7021`, `RAL 7022`, `RAL 7035`, `RAL 7039`, `RAL 7044`, `RAL 6009`, `RAL 5011`, `RAL 1013`, etc.) so typing or picking a RAL code automatically previews the visual swatch, while also allowing a preset palette / custom `#RRGGBB` input.

## Risks / Trade-offs

- **iOS/Android URL scheme queries** → Add `LSApplicationQueriesSchemes` (`tel`, `mailto`, `https`) in `ios/Runner/Info.plist` and `<queries>` intents in `android/app/src/main/AndroidManifest.xml` so `canLaunchUrl` / `launchUrl` works reliably on Android 11+ and iOS.
- **Shortening `Documenten & Facturen` tab label** → Check `test/widget_test.dart` (currently asserts `find.text('Woningdossier')`, not the tab label) and keep all existing tests green.

## Migration Plan

- Backward-compatible additions to `HomeInstallation` (`fromJson` defaults new fields to `null`) and `PersistedHomeState` (`passportRooms` defaults to `createDefaultPassportRooms()` when missing).
- Existing installation notes remain untouched; users can gradually move filter specs into the structured `consumableSpec` field.
