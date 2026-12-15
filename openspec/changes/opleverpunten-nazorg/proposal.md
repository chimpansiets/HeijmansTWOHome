# Proposal

## Why

During the first months after key handover (*oplevering*), Dutch new-build homeowners must track delivery defects (*opleverpunten*), report emerging settling issues (*zettingsscheuren*), and act before critical legal deadlines such as the 3-month *onderhoudstermijn* / *5%-regeling* notary release and Woningborg warranty milestones. Currently, Heijmans TWO Home tracks recurring maintenance and static dossier documents but provides no structured way to log defects per room, follow Heijmans Nazorg status, monitor legal aftercare deadlines, or export a clean defect list to Heijmans Nazorg.

## What Changes

- Add an *Opleverpunten & Nazorg* tracker allowing homeowners to log delivery and post-delivery defects grouped by room, attach local photos, and track resolution status (`Open`, `Gemeld bij Heijmans`, `Ingepland`, `Opgelost`).
- Add automatic aftercare milestones derived from the home's `deliveryDate`, covering the 3-month *onderhoudstermijn* and *5%-regeling* notary deadline (including an early warning window before release), the 6-month settling check (*zettingsscheuren & kitnaden*), and Woningborg warranty periods (general 6-year and major structural 10-year warranties).
- Add an exportable summary for Heijmans Nazorg (structured shareable text/email summary and PDF overview of selected or open defects with room, status, dates, and photos).
- Surface an *Opleverpunten & Nazorg* quick action and milestone/open-defect status card on `Overzicht` when open defects exist or an aftercare deadline is approaching.

## Capabilities

### New Capabilities
- `delivery-defects-and-aftercare`: Room-based delivery and post-delivery defect tracking with photo evidence, status workflow, delivery-date-derived legal/Woningborg milestones, and exportable Heijmans Nazorg summaries.

### Modified Capabilities
- `home-profile-and-onboarding`: Surface aftercare milestone deadlines and open delivery defect counts on the `Overzicht` dashboard with direct navigation to the aftercare tracker.

## Impact

- Models & data: New `lib/models/delivery_defect.dart` (`DeliveryDefect`, `DefectStatus`, `AftercareMilestone`) and default Dutch room presets.
- State & persistence: Extend `HomeController` (`lib/state/home_controller.dart`) and `PersistedHomeState` / `HomeRepository` (`lib/services/home_repository.dart`) with backward-compatible `deliveryDefects` JSON storage under `heijmans_two_home_state_v1`.
- UI: New `lib/screens/aftercare_screen.dart` and `lib/widgets/add_defect_sheet.dart`, plus quick-action/milestone banner integration in `lib/screens/home_screen.dart` and `lib/screens/dossier_screen.dart` styled with `AppTheme`.
- Dependencies (`pubspec.yaml`): `image_picker`, `path_provider`, `share_plus`, `pdf` (for local defect photos and shareable/PDF Nazorg export).
