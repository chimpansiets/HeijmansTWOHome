# Spec Delta

## ADDED Requirements

### Requirement: Live notification controls and calendar export in Mijn Woning
The application SHALL connect the existing `Seizoensbundeling`, `Maandelijkse rookmelder-check`, and `Garantie-herinnering vooraf` controls in *Mijn Woning* to live OS notification rescheduling, and SHALL display current notification permission status alongside `Meldingen inschakelen` (when not yet granted), `Testmelding sturen` (when granted), and `Exporteer planning naar agenda (.ics)`.

#### Scenario: Enabling notifications from Mijn Woning requests permission and syncs schedule
- **GIVEN** OS notification permission has not yet been granted
- **WHEN** the user taps `Meldingen inschakelen` on *Mijn Woning* and grants OS permission
- **THEN** the permission status updates to `Actief`, the current notification plan is scheduled immediately, and `Testmelding sturen` becomes available
