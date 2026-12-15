enum HeatingType {
  allElectricHeatPump('All-electric warmtepomp'),
  hybridHeatPump('Hybride warmtepomp + Cv-ketel');

  const HeatingType(this.label);
  final String label;
}

class HomeProfile {
  const HomeProfile({
    required this.hasCompletedOnboarding,
    required this.homeName,
    required this.address,
    required this.deliveryDate,
    required this.waterHardnessDh,
    required this.nearBusyRoad,
    required this.manyTreesNearby,
    required this.heatingType,
    required this.hasWtw,
    required this.hasSolarPanels,
    required this.hasQuooker,
    required this.hasQuookerCube,
    required this.hasWaterSoftener,
    required this.hasSedumRoof,
    required this.hasGarageDoor,
    required this.hasVve,
    required this.hasLargeFgasSystem,
    required this.bundleSeasonalReminders,
    required this.warrantyLeadDays,
    required this.monthlySmokeAlarmReminder,
    this.postcode,
    this.locationName,
    this.latitude,
    this.longitude,
    this.weatherAlertsEnabled = false,
  });

  factory HomeProfile.initial() {
    final now = DateTime.now();
    // Standard Heijmans TWO home: default delivery date to today so new users
    // start with a clean schedule (and can pick an earlier/future date in onboarding).
    return HomeProfile(
      hasCompletedOnboarding: false,
      homeName: 'Heijmans TWO Home',
      address: 'Nieuwbouwwoning',
      deliveryDate: DateTime(now.year, now.month, now.day),
      waterHardnessDh: 8.0,
      nearBusyRoad: false,
      manyTreesNearby: false,
      heatingType: HeatingType.allElectricHeatPump,
      hasWtw: true,
      hasSolarPanels: true,
      hasQuooker: false,
      hasQuookerCube: false,
      hasWaterSoftener: false,
      hasSedumRoof: true,
      hasGarageDoor: false,
      hasVve: false,
      hasLargeFgasSystem: false,
      bundleSeasonalReminders: true,
      warrantyLeadDays: 30,
      monthlySmokeAlarmReminder: true,
      weatherAlertsEnabled: false,
    );
  }

  final bool hasCompletedOnboarding;
  final String homeName;
  final String address;
  final DateTime deliveryDate;
  final double waterHardnessDh;
  final bool nearBusyRoad;
  final bool manyTreesNearby;
  final HeatingType heatingType;

  // Installed systems
  final bool hasWtw;
  final bool hasSolarPanels;
  final bool hasQuooker;
  final bool hasQuookerCube;
  final bool hasWaterSoftener;
  final bool hasSedumRoof;
  final bool hasGarageDoor;
  final bool hasVve;
  final bool hasLargeFgasSystem;

  // Notification preferences
  final bool bundleSeasonalReminders;
  final int warrantyLeadDays;
  final bool monthlySmokeAlarmReminder;

  // Optional weather trigger location & opt-in (Open-Meteo)
  final String? postcode;
  final String? locationName;
  final double? latitude;
  final double? longitude;
  final bool weatherAlertsEnabled;

  bool get hasWeatherLocation => latitude != null && longitude != null;

  /// First 6 months (~183 days) after delivery is the construction dust phase.
  bool isInConstructionDustPhase([DateTime? reference]) {
    final now = reference ?? DateTime.now();
    final diff = now.difference(deliveryDate).inDays;
    return diff >= 0 && diff <= 183;
  }

  int daysSinceDelivery([DateTime? reference]) {
    final now = reference ?? DateTime.now();
    return now.difference(deliveryDate).inDays;
  }

  String get waterHardnessLabel {
    if (waterHardnessDh < 4) return 'Zeer zacht';
    if (waterHardnessDh < 8) return 'Zacht';
    if (waterHardnessDh < 12) return 'Gemiddeld';
    return 'Hard';
  }

  HomeProfile copyWith({
    bool? hasCompletedOnboarding,
    String? homeName,
    String? address,
    DateTime? deliveryDate,
    double? waterHardnessDh,
    bool? nearBusyRoad,
    bool? manyTreesNearby,
    HeatingType? heatingType,
    bool? hasWtw,
    bool? hasSolarPanels,
    bool? hasQuooker,
    bool? hasQuookerCube,
    bool? hasWaterSoftener,
    bool? hasSedumRoof,
    bool? hasGarageDoor,
    bool? hasVve,
    bool? hasLargeFgasSystem,
    bool? bundleSeasonalReminders,
    int? warrantyLeadDays,
    bool? monthlySmokeAlarmReminder,
    String? postcode,
    String? locationName,
    double? latitude,
    double? longitude,
    bool? weatherAlertsEnabled,
    bool clearWeatherLocation = false,
  }) {
    return HomeProfile(
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      homeName: homeName ?? this.homeName,
      address: address ?? this.address,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      waterHardnessDh: waterHardnessDh ?? this.waterHardnessDh,
      nearBusyRoad: nearBusyRoad ?? this.nearBusyRoad,
      manyTreesNearby: manyTreesNearby ?? this.manyTreesNearby,
      heatingType: heatingType ?? this.heatingType,
      hasWtw: hasWtw ?? this.hasWtw,
      hasSolarPanels: hasSolarPanels ?? this.hasSolarPanels,
      hasQuooker: hasQuooker ?? this.hasQuooker,
      hasQuookerCube: hasQuookerCube ?? this.hasQuookerCube,
      hasWaterSoftener: hasWaterSoftener ?? this.hasWaterSoftener,
      hasSedumRoof: hasSedumRoof ?? this.hasSedumRoof,
      hasGarageDoor: hasGarageDoor ?? this.hasGarageDoor,
      hasVve: hasVve ?? this.hasVve,
      hasLargeFgasSystem: hasLargeFgasSystem ?? this.hasLargeFgasSystem,
      bundleSeasonalReminders:
          bundleSeasonalReminders ?? this.bundleSeasonalReminders,
      warrantyLeadDays: warrantyLeadDays ?? this.warrantyLeadDays,
      monthlySmokeAlarmReminder:
          monthlySmokeAlarmReminder ?? this.monthlySmokeAlarmReminder,
      postcode: clearWeatherLocation ? null : (postcode ?? this.postcode),
      locationName: clearWeatherLocation
          ? null
          : (locationName ?? this.locationName),
      latitude: clearWeatherLocation ? null : (latitude ?? this.latitude),
      longitude: clearWeatherLocation ? null : (longitude ?? this.longitude),
      weatherAlertsEnabled:
          weatherAlertsEnabled ?? this.weatherAlertsEnabled,
    );
  }

  Map<String, dynamic> toJson() => {
        'hasCompletedOnboarding': hasCompletedOnboarding,
        'homeName': homeName,
        'address': address,
        'deliveryDate': deliveryDate.toIso8601String(),
        'waterHardnessDh': waterHardnessDh,
        'nearBusyRoad': nearBusyRoad,
        'manyTreesNearby': manyTreesNearby,
        'heatingType': heatingType.name,
        'hasWtw': hasWtw,
        'hasSolarPanels': hasSolarPanels,
        'hasQuooker': hasQuooker,
        'hasQuookerCube': hasQuookerCube,
        'hasWaterSoftener': hasWaterSoftener,
        'hasSedumRoof': hasSedumRoof,
        'hasGarageDoor': hasGarageDoor,
        'hasVve': hasVve,
        'hasLargeFgasSystem': hasLargeFgasSystem,
        'bundleSeasonalReminders': bundleSeasonalReminders,
        'warrantyLeadDays': warrantyLeadDays,
        'monthlySmokeAlarmReminder': monthlySmokeAlarmReminder,
        'postcode': postcode,
        'locationName': locationName,
        'latitude': latitude,
        'longitude': longitude,
        'weatherAlertsEnabled': weatherAlertsEnabled,
      };

  factory HomeProfile.fromJson(Map<String, dynamic> json) {
    final fallback = HomeProfile.initial();
    return HomeProfile(
      hasCompletedOnboarding:
          json['hasCompletedOnboarding'] as bool? ?? false,
      homeName: json['homeName'] as String? ?? fallback.homeName,
      address: json['address'] as String? ?? fallback.address,
      deliveryDate: DateTime.tryParse(json['deliveryDate'] as String? ?? '') ??
          fallback.deliveryDate,
      waterHardnessDh:
          (json['waterHardnessDh'] as num?)?.toDouble() ??
          fallback.waterHardnessDh,
      nearBusyRoad: json['nearBusyRoad'] as bool? ?? fallback.nearBusyRoad,
      manyTreesNearby:
          json['manyTreesNearby'] as bool? ?? fallback.manyTreesNearby,
      heatingType: HeatingType.values.firstWhere(
        (e) => e.name == json['heatingType'],
        orElse: () => fallback.heatingType,
      ),
      hasWtw: json['hasWtw'] as bool? ?? fallback.hasWtw,
      hasSolarPanels:
          json['hasSolarPanels'] as bool? ?? fallback.hasSolarPanels,
      hasQuooker: json['hasQuooker'] as bool? ?? fallback.hasQuooker,
      hasQuookerCube:
          json['hasQuookerCube'] as bool? ?? fallback.hasQuookerCube,
      hasWaterSoftener:
          json['hasWaterSoftener'] as bool? ?? fallback.hasWaterSoftener,
      hasSedumRoof: json['hasSedumRoof'] as bool? ?? fallback.hasSedumRoof,
      hasGarageDoor: json['hasGarageDoor'] as bool? ?? fallback.hasGarageDoor,
      hasVve: json['hasVve'] as bool? ?? fallback.hasVve,
      hasLargeFgasSystem:
          json['hasLargeFgasSystem'] as bool? ?? fallback.hasLargeFgasSystem,
      bundleSeasonalReminders:
          json['bundleSeasonalReminders'] as bool? ??
          fallback.bundleSeasonalReminders,
      warrantyLeadDays:
          json['warrantyLeadDays'] as int? ?? fallback.warrantyLeadDays,
      monthlySmokeAlarmReminder:
          json['monthlySmokeAlarmReminder'] as bool? ??
          fallback.monthlySmokeAlarmReminder,
      postcode: json['postcode'] as String?,
      locationName: json['locationName'] as String?,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      weatherAlertsEnabled: json['weatherAlertsEnabled'] as bool? ?? false,
    );
  }
}
