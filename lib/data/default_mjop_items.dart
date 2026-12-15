import '../models/home_profile.dart';
import '../models/maintenance_task.dart';
import '../models/mjop_models.dart';

/// Realistic Dutch new-build capital reserve items included in the 10-year MJOP.
const List<MjopCapitalItem> defaultMjopCapitalItems = [
  MjopCapitalItem(
    id: 'cap_pv_inverter',
    title: 'Omvormer zonnepanelen vervangen',
    category: MaintenanceCategory.solar,
    estimatedCostEuro: 1400,
    yearsAfterDelivery: 9,
    recurrenceYears: 10,
    featureFlag: 'solar',
    notes: 'Gemiddelde levensduur van een PV-omvormer is 10–12 jaar.',
  ),
  MjopCapitalItem(
    id: 'cap_wtw_fan_parts',
    title: 'WTW-ventilatoren / grote revisie',
    category: MaintenanceCategory.ventilation,
    estimatedCostEuro: 650,
    yearsAfterDelivery: 9,
    featureFlag: 'wtw',
    notes: 'Grote revisie van ventilatoren, lagers en warmtewisselaar rond jaar 10.',
  ),
  MjopCapitalItem(
    id: 'cap_heatpump_parts',
    title: 'Expansievat / kleppen warmtepomp',
    category: MaintenanceCategory.heating,
    estimatedCostEuro: 450,
    yearsAfterDelivery: 7,
    notes: 'Preventieve vervanging van expansievat, driewegklep of sensoren.',
  ),
  MjopCapitalItem(
    id: 'cap_sealant_bathroom',
    title: 'Kitwerk badkamer & natte ruimtes vernieuwen',
    category: MaintenanceCategory.water,
    estimatedCostEuro: 350,
    yearsAfterDelivery: 5,
    recurrenceYears: 6,
    notes: 'Voorkomt lekkage en schimmelvorming langs douche, bad en sanitair.',
  ),
];

/// Returns whether a capital item applies to the given [HomeProfile].
bool isMjopItemEnabledForProfile(MjopCapitalItem item, HomeProfile profile) {
  switch (item.featureFlag) {
    case null:
      return true;
    case 'wtw':
      return profile.hasWtw;
    case 'solar':
      return profile.hasSolarPanels;
    case 'quooker':
      return profile.hasQuooker;
    case 'quookerCube':
      return profile.hasQuooker && profile.hasQuookerCube;
    case 'waterSoftener':
      return profile.hasWaterSoftener;
    case 'sedumRoof':
      return profile.hasSedumRoof;
    case 'garageDoor':
      return profile.hasGarageDoor;
    case 'vve':
      return profile.hasVve;
    case 'hybridHeating':
      return profile.heatingType == HeatingType.hybridHeatPump;
    case 'largeFgas':
      return profile.hasLargeFgasSystem;
    default:
      return true;
  }
}

/// Returns active built-in capital items filtered by [profile] and [disabledIds].
List<MjopCapitalItem> activeDefaultMjopItemsFor(
  HomeProfile profile, {
  Set<String> disabledIds = const {},
}) {
  return defaultMjopCapitalItems
      .where(
        (item) =>
            !disabledIds.contains(item.id) &&
            isMjopItemEnabledForProfile(item, profile),
      )
      .toList();
}
