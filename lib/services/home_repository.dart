import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/default_rooms_and_ral.dart';
import '../models/delivery_defect.dart';
import '../models/dossier_item.dart';
import '../models/home_profile.dart';
import '../models/house_passport.dart';
import '../models/maintenance_task.dart';
import '../models/mjop_models.dart';
import '../models/seasonal_walkthrough_session.dart';
import '../models/weather_alert.dart';

class PersistedHomeState {
  const PersistedHomeState({
    required this.profile,
    required this.logsByTaskId,
    required this.usageByTaskId,
    required this.customTasks,
    required this.dossierDocuments,
    required this.installations,
    this.passportRooms,
    this.taskCostOverrides = const {},
    this.customMjopItems = const [],
    this.disabledDefaultMjopItemIds = const {},
    this.currentReserveEuro,
    this.activeWalkthrough,
    this.weatherSnapshot,
    this.dismissedWeatherEventKeys = const [],
    this.deliveryDefects = const [],
  });

  final HomeProfile profile;
  final Map<String, List<MaintenanceLogEntry>> logsByTaskId;
  final Map<String, double> usageByTaskId;
  final List<MaintenanceTask> customTasks;
  final List<DossierDocument> dossierDocuments;
  final List<HomeInstallation> installations;
  final List<HomeRoom>? passportRooms;
  final Map<String, double> taskCostOverrides;
  final List<MjopCapitalItem> customMjopItems;
  final Set<String> disabledDefaultMjopItemIds;
  final double? currentReserveEuro;
  final SeasonalWalkthroughSession? activeWalkthrough;
  final WeatherSnapshot? weatherSnapshot;
  final List<String> dismissedWeatherEventKeys;
  final List<DeliveryDefect> deliveryDefects;
}

class BackupValidationException implements Exception {
  const BackupValidationException(this.message);

  final String message;

  @override
  String toString() => message;
}

class HomeRepository {
  static const _storageKey = 'heijmans_two_home_state_v1';
  static const int backupSchemaVersion = 1;
  static const String backupAppId = 'heijmans_two_home';

  Future<PersistedHomeState?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) return null;

    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      return _stateFromMap(map);
    } catch (_) {
      return null;
    }
  }

  Future<void> save(PersistedHomeState state) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_storageKey, jsonEncode(_stateToMap(state)));
  }

  /// Exports [state] inside a versioned JSON backup envelope.
  String exportBackupJson(PersistedHomeState state, {DateTime? exportedAt}) {
    final envelope = <String, dynamic>{
      'schemaVersion': backupSchemaVersion,
      'app': backupAppId,
      'exportedAt': (exportedAt ?? DateTime.now()).toUtc().toIso8601String(),
      'state': _stateToMap(state),
    };
    return const JsonEncoder.withIndent('  ').convert(envelope);
  }

  /// Strictly validates a JSON backup payload and returns the decoded
  /// [PersistedHomeState] or throws [BackupValidationException].
  PersistedHomeState parseBackupJson(String raw) {
    if (raw.trim().isEmpty) {
      throw const BackupValidationException(
        'Ongeldig back-upbestand: het bestand is leeg.',
      );
    }

    final Object? decoded;
    try {
      decoded = jsonDecode(raw);
    } catch (_) {
      throw const BackupValidationException(
        'Ongeldig back-upbestand: geen geldige JSON-structuur.',
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const BackupValidationException(
        'Ongeldig back-upbestand: onverwachte bestandsindeling.',
      );
    }

    final app = decoded['app'];
    if (app != backupAppId) {
      throw const BackupValidationException(
        'Ongeldig back-upbestand: dit bestand hoort niet bij Heijmans TWO Home.',
      );
    }

    final version = decoded['schemaVersion'];
    if (version is! int || version < 1 || version > backupSchemaVersion) {
      throw const BackupValidationException(
        'Ongeldig back-upbestand: niet-ondersteunde back-upversie.',
      );
    }

    final stateMap = decoded['state'];
    if (stateMap is! Map<String, dynamic>) {
      throw const BackupValidationException(
        'Ongeldig back-upbestand: woninggegevens ontbreken.',
      );
    }

    final profileMap = stateMap['profile'];
    if (profileMap is! Map<String, dynamic> ||
        profileMap['deliveryDate'] is! String ||
        DateTime.tryParse(profileMap['deliveryDate'] as String) == null) {
      throw const BackupValidationException(
        'Ongeldig back-upbestand: woningprofiel is incompleet of beschadigd.',
      );
    }

    try {
      return _stateFromMap(stateMap);
    } catch (_) {
      throw const BackupValidationException(
        'Ongeldig back-upbestand: gegevens konden niet veilig worden ingelezen.',
      );
    }
  }

  PersistedHomeState _stateFromMap(Map<String, dynamic> map) {
    final profile = HomeProfile.fromJson(
      map['profile'] as Map<String, dynamic>,
    );

    final logsRaw =
        (map['logsByTaskId'] as Map<String, dynamic>?) ?? const {};
    final logsByTaskId = <String, List<MaintenanceLogEntry>>{};
    for (final entry in logsRaw.entries) {
      final list = (entry.value as List<dynamic>)
          .map(
            (item) =>
                MaintenanceLogEntry.fromJson(item as Map<String, dynamic>),
          )
          .toList();
      logsByTaskId[entry.key] = list;
    }

    final usageRaw =
        (map['usageByTaskId'] as Map<String, dynamic>?) ?? const {};
    final usageByTaskId = <String, double>{
      for (final entry in usageRaw.entries)
        entry.key: (entry.value as num).toDouble(),
    };

    final customTasks =
        ((map['customTasks'] as List<dynamic>?) ?? const [])
            .map(
              (item) =>
                  MaintenanceTask.fromJson(item as Map<String, dynamic>),
            )
            .toList();

    final dossierDocuments =
        ((map['dossierDocuments'] as List<dynamic>?) ?? const [])
            .map(
              (item) =>
                  DossierDocument.fromJson(item as Map<String, dynamic>),
            )
            .toList();

    final installations =
        ((map['installations'] as List<dynamic>?) ?? const [])
            .map(
              (item) =>
                  HomeInstallation.fromJson(item as Map<String, dynamic>),
            )
            .toList();

    final passportRooms = map['passportRooms'] is List<dynamic>
        ? (map['passportRooms'] as List<dynamic>)
              .map((item) => HomeRoom.fromJson(item as Map<String, dynamic>))
              .toList()
        : createDefaultPassportRooms();

    final overridesRaw =
        (map['taskCostOverrides'] as Map<String, dynamic>?) ?? const {};
    final taskCostOverrides = <String, double>{
      for (final entry in overridesRaw.entries)
        entry.key: (entry.value as num).toDouble(),
    };

    final customMjopItems =
        ((map['customMjopItems'] as List<dynamic>?) ?? const [])
            .map(
              (item) =>
                  MjopCapitalItem.fromJson(item as Map<String, dynamic>),
            )
            .toList();

    final disabledDefaultMjopItemIds =
        ((map['disabledDefaultMjopItemIds'] as List<dynamic>?) ?? const [])
            .map((e) => e as String)
            .toSet();

    final currentReserveEuro = (map['currentReserveEuro'] as num?)?.toDouble();

    final walkthroughRaw = map['activeWalkthrough'] as Map<String, dynamic>?;
    final activeWalkthrough = walkthroughRaw != null
        ? SeasonalWalkthroughSession.fromJson(walkthroughRaw)
        : null;

    final weatherSnapshotRaw = map['weatherSnapshot'] as Map<String, dynamic>?;
    final weatherSnapshot = weatherSnapshotRaw != null
        ? WeatherSnapshot.fromJson(weatherSnapshotRaw)
        : null;

    final dismissedWeatherEventKeys =
        ((map['dismissedWeatherEventKeys'] as List<dynamic>?) ?? const [])
            .whereType<String>()
            .toList();

    final deliveryDefects =
        ((map['deliveryDefects'] as List<dynamic>?) ?? const [])
            .whereType<Map<String, dynamic>>()
            .map(DeliveryDefect.fromJson)
            .toList();

    return PersistedHomeState(
      profile: profile,
      logsByTaskId: logsByTaskId,
      usageByTaskId: usageByTaskId,
      customTasks: customTasks,
      dossierDocuments: dossierDocuments,
      installations: installations,
      passportRooms: passportRooms,
      taskCostOverrides: taskCostOverrides,
      customMjopItems: customMjopItems,
      disabledDefaultMjopItemIds: disabledDefaultMjopItemIds,
      currentReserveEuro: currentReserveEuro,
      activeWalkthrough: activeWalkthrough,
      weatherSnapshot: weatherSnapshot,
      dismissedWeatherEventKeys: dismissedWeatherEventKeys,
      deliveryDefects: deliveryDefects,
    );
  }

  Map<String, dynamic> _stateToMap(PersistedHomeState state) => {
    'profile': state.profile.toJson(),
    'logsByTaskId': {
      for (final entry in state.logsByTaskId.entries)
        entry.key: entry.value.map((e) => e.toJson()).toList(),
    },
    'usageByTaskId': state.usageByTaskId,
    'customTasks': state.customTasks.map((e) => e.toJson()).toList(),
    'dossierDocuments': state.dossierDocuments
        .map((e) => e.toJson())
        .toList(),
    'installations': state.installations.map((e) => e.toJson()).toList(),
    if (state.passportRooms != null)
      'passportRooms': state.passportRooms!.map((e) => e.toJson()).toList(),
    'taskCostOverrides': state.taskCostOverrides,
    'customMjopItems': state.customMjopItems.map((e) => e.toJson()).toList(),
    'disabledDefaultMjopItemIds': state.disabledDefaultMjopItemIds.toList(),
    'currentReserveEuro': state.currentReserveEuro,
    if (state.activeWalkthrough != null)
      'activeWalkthrough': state.activeWalkthrough!.toJson(),
    if (state.weatherSnapshot != null)
      'weatherSnapshot': state.weatherSnapshot!.toJson(),
    'dismissedWeatherEventKeys': state.dismissedWeatherEventKeys,
    'deliveryDefects': state.deliveryDefects.map((e) => e.toJson()).toList(),
  };
}
