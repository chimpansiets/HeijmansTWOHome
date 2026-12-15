# Spec Delta

## ADDED Requirements

### Requirement: Aftercare milestone and open defects visibility on Overzicht
The application SHALL surface an `Opleverpunten & Nazorg` entry point on `Overzicht` and SHALL display an actionable aftercare banner whenever open defects exist or an upcoming delivery milestone (3-month *5%-regeling* or 6-month settling check) is within 21 days.

#### Scenario: Overzicht highlights approaching 5%-regeling deadline
- **GIVEN** the home is within 21 days of the 3-month delivery milestone or has one or more unresolved defects
- **WHEN** the user views `Overzicht`
- **THEN** an `Opleverpunten & Nazorg` banner displays the unresolved defect count and next milestone countdown and opens the aftercare tracker when tapped

#### Scenario: Overzicht omits urgent aftercare banner once defects are resolved and early milestones have passed
- **GIVEN** the home is more than 6 months past delivery and has zero unresolved defects
- **WHEN** the user views `Overzicht`
- **THEN** no urgent aftercare banner is shown, while the user can still access `Opleverpunten & Nazorg` via `Woningdossier`
