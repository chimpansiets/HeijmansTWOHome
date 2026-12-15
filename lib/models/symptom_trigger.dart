import 'package:material_ui/material_ui.dart';

/// Represents a real-world symptom the homeowner can report so the app
/// immediately surfaces the right maintenance task (Signal-trigger principle).
class SymptomTrigger {
  const SymptomTrigger({
    required this.id,
    required this.label,
    required this.description,
    required this.icon,
    required this.relatedTaskId,
    required this.actionSummary,
  });

  final String id;
  final String label;
  final String description;
  final IconData icon;
  final String relatedTaskId;
  final String actionSummary;
}

const List<SymptomTrigger> defaultSymptomTriggers = [
  SymptomTrigger(
    id: 'sym_water_pressure',
    label: 'Waterdruk < 1,5 bar',
    description:
        'De druk op het hydraulisch circuit van de warmtepomp is laag (< 1,0 bar geeft storing).',
    icon: Icons.speed_rounded,
    relatedTaskId: 'heat_hydraulic_pressure',
    actionSummary: 'Hydraulisch circuit bijvullen & vuilfilter checken',
  ),
  SymptomTrigger(
    id: 'sym_quooker_stream',
    label: 'Zwakkere waterstraal Quooker',
    description:
        'De straal uit de Quooker-kraan spettert of is minder krachtig dan normaal.',
    icon: Icons.water_drop_outlined,
    relatedTaskId: 'water_quooker_perlator',
    actionSummary: 'Kunststof zeefje (perlator) ontkalken in azijn',
  ),
  SymptomTrigger(
    id: 'sym_quooker_co2',
    label: 'Geen bruiswater / CO₂ leeg',
    description:
        'De Quooker CUBE geeft minder of geen bruis meer uit de kraan.',
    icon: Icons.bubble_chart_outlined,
    relatedTaskId: 'water_quooker_cube',
    actionSummary: 'CO₂-cilinder en/of CUBE-filter vervangen',
  ),
  SymptomTrigger(
    id: 'sym_storm_snow',
    label: 'Storm of sneeuwval geweest',
    description:
        'Harde wind, bladval of sneeuw kan de luchtstroom van de buitenunit blokkeren.',
    icon: Icons.air_rounded,
    relatedTaskId: 'heat_outdoor_clear',
    actionSummary: 'Buitenunit vrijmaken (min. 30–50 cm vrije ruimte)',
  ),
  SymptomTrigger(
    id: 'sym_sedum_drought',
    label: 'Droogte (> 3 weken geen regen)',
    description:
        'Het sedumdak oogt rood/droog na langdurige droogte of kort na aanleg.',
    icon: Icons.wb_sunny_outlined,
    relatedTaskId: 'roof_sedum_watering',
    actionSummary: 'Sedumdak gericht bewateren',
  ),
  SymptomTrigger(
    id: 'sym_facade_algae',
    label: 'Algenwaas, vochtige muur of mos',
    description:
        'Gevel blijft lang vochtig, krijgt groene aanslag binnen 1 jaar of er ligt mos in de goot.',
    icon: Icons.house_siding_rounded,
    relatedTaskId: 'ext_facade_cleaning',
    actionSummary: 'Gevelreiniging plannen & vocht oorzaak bekijken',
  ),
  SymptomTrigger(
    id: 'sym_wtw_noise',
    label: 'WTW maakt meer geluid of ruikt muf',
    description:
        'Verstopte filters zorgen voor extra weerstand, geluid en lagere luchtkwaliteit.',
    icon: Icons.filter_alt_outlined,
    relatedTaskId: 'vent_wtw_filter_check',
    actionSummary: 'WTW-filters inspecteren, stofzuigen of vervangen',
  ),
];
