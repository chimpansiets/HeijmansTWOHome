# Heijmans TWO Home

Een Flutter-app om alles rondom je moderne woning bij te houden, met een slim **Onderhoud**-tabje op basis van de 7 woningcategorieën, dynamische intervallen, seizoensbundeling, signaal-triggers en een gekoppeld **Woningdossier**.

## Functionaliteiten

- **Overzicht**: Conditiescore van het onderhoud, actieve meldingen & aandachtspunten, automatische *bouwstof-fase* banner in de eerste 6 maanden na oplevering en snelle toegang tot *Signaal melden*.
- **Onderhoud**:
  - Alle 7 categorieën (*Ventilatie*, *Verwarming & Warmtepomp*, *Zonnepanelen & Omvormer*, *Water & Sanitair*, *Groendak / Sedumdak*, *Gebouwschil & Tuin*, *Veiligheid & Meterkast*).
  - Weergave per **Prioriteit**, **Seizoensrondes** (Voorjaars- & Najaarsronde) of **Categorie**.
  - **Drie typen meldingen**: kalender-triggers, gebruiks-triggers (o.a. Quooker CUBE 3.500 L verbruiksmeter) en signaal-triggers (*"Waterdruk < 1,5 bar"*, *"Zwakkere waterstraal"*, *"Storm/sneeuwval"*, *"Droogte > 3 weken"*, enz.).
  - **Garantiebewaking**: markeert garantieverplichte taken en slaat rapporten/facturen met één tik op in het Woningdossier.
  - Eigen onderhoudstaken toevoegen en volledige uitvoeringshistorie per taak.
- **Woningdossier**: Overzicht van opleverdocumenten, garantiebewijzen, onderhoudsrapporten, facturen en een lijst met alle installaties (merk/type, serienummer, installateur en notities).
- **Mijn Woning (Profiel)**: Pas opleverdatum, lokale waterhardheid (°dH), drukke weg, veel bomen, verwarmingstype (all-electric of hybride) en aanwezige installaties aan — intervallen en actieve taken schalen direct mee.

## App starten

Zorg op macOS dat de Xcode-licentie is geaccepteerd als je op iOS wilt draaien:

```bash
sudo xcodebuild -license
```

Start daarna de app met Flutter:

```bash
flutter pub get
flutter run
```

Of in de browser (Chrome):

```bash
flutter run -d chrome
```

## Tests & analyse

```bash
flutter analyze
flutter test
```
