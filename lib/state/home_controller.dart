import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/default_dossier_data.dart';
import '../data/default_maintenance_tasks.dart';
import '../data/default_mjop_items.dart';
import '../data/default_rooms_and_ral.dart';
import '../models/delivery_defect.dart';
import '../models/dossier_item.dart';
import '../models/home_profile.dart';
import '../models/house_passport.dart';
import '../models/maintenance_task.dart';
import '../models/mjop_models.dart';
import '../models/seasonal_walkthrough_session.dart';
import '../models/warranty_timeline_item.dart';
import '../models/weather_alert.dart';
import '../services/dossier_file_store.dart';
import '../services/home_repository.dart';
import '../services/ics_export_service.dart';
import '../services/local_photo_store.dart';
import '../services/mjop_calculator.dart';
import '../services/notification_scheduler_service.dart';
import '../services/open_meteo_service.dart';

class HomeController extends ChangeNotifier {
  HomeController({
    HomeRepository? repository,
    OpenMeteoService? weatherService,
    LocalNotificationClient? notificationClient,
    NotificationPlanBuilder? notificationPlanBuilder,
    IcsExportService? icsExportService,
    LocalPhotoStore? photoStore,
    DossierFileStore? dossierFileStore,
    this.notificationSyncDebounce = const Duration(milliseconds: 500),
    DateTime Function()? clock,
  }) : _repository = repository ?? HomeRepository(),
       _weatherService = weatherService ?? OpenMeteoService(),
       _notificationClient =
           notificationClient ??
           (kIsWeb
               ? const NoopNotificationClient()
               : FlutterLocalNotificationClient()),
       _notificationPlanBuilder =
           notificationPlanBuilder ?? const NotificationPlanBuilder(),
       _icsExportService = icsExportService ?? const IcsExportService(),
       _photoStore = photoStore ?? LocalPhotoStore(),
       _dossierFileStore = dossierFileStore ?? DossierFileStore(),
       _clock = clock ?? DateTime.now {
    _profile = HomeProfile.initial();
    _installations = createDefaultInstallations();
    _dossierDocuments = createDefaultDossierDocuments(_profile.deliveryDate);
    _passportRooms = createDefaultPassportRooms();
    _usageByTaskId = {'water_quooker_cube': 950};
  }

  static const Duration weatherCacheTtl = Duration(hours: 6);
  static const int _maxDismissedWeatherKeys = 30;

  final HomeRepository _repository;
  final OpenMeteoService _weatherService;
  final LocalNotificationClient _notificationClient;
  final NotificationPlanBuilder _notificationPlanBuilder;
  final IcsExportService _icsExportService;
  final LocalPhotoStore _photoStore;
  final DossierFileStore _dossierFileStore;
  final Duration notificationSyncDebounce;
  final DateTime Function() _clock;
  final MjopCalculator _mjopCalculator = const MjopCalculator();

  bool _isLoaded = false;
  late HomeProfile _profile;
  Map<String, List<MaintenanceLogEntry>> _logsByTaskId = {};
  Map<String, double> _usageByTaskId = {};
  List<MaintenanceTask> _customTasks = [];
  List<DossierDocument> _dossierDocuments = [];
  List<HomeInstallation> _installations = [];
  List<HomeRoom> _passportRooms = [];
  Map<String, double> _taskCostOverrides = {};
  List<MjopCapitalItem> _customMjopItems = [];
  Set<String> _disabledDefaultMjopItemIds = {};
  double? _currentReserveEuro;
  SeasonalWalkthroughSession? _activeWalkthrough;
  WeatherSnapshot? _weatherSnapshot;
  List<String> _dismissedWeatherEventKeys = [];
  List<WeatherAlert> _activeWeatherAlerts = const [];
  bool _isRefreshingWeather = false;
  String? _lastWeatherError;
  NotificationPermissionStatus _notificationPermissionStatus =
      NotificationPermissionStatus.unknown;
  List<ScheduledNotificationItem> _scheduledNotifications = const [];
  String? _pendingNotificationPayload;
  Timer? _notificationSyncTimer;
  List<DeliveryDefect> _deliveryDefects = [];

  bool get isLoaded => _isLoaded;
  LocalPhotoStore get photoStore => _photoStore;
  DossierFileStore get dossierFileStore => _dossierFileStore;
  HomeProfile get profile => _profile;
  Map<String, List<MaintenanceLogEntry>> get logsByTaskId => Map.unmodifiable({
    for (final entry in _logsByTaskId.entries)
      entry.key: List<MaintenanceLogEntry>.unmodifiable(entry.value),
  });
  List<MaintenanceTask> get allKnownTasks =>
      List.unmodifiable([...defaultMaintenanceTasks, ..._customTasks]);
  bool get needsOnboarding => !_profile.hasCompletedOnboarding;
  List<DossierDocument> get dossierDocuments =>
      List.unmodifiable(_dossierDocuments);
  List<HomeRoom> get passportRooms => List.unmodifiable(_passportRooms);
  List<HomeInstallation> get installations => List.unmodifiable(
    _installations.where((inst) {
      switch (inst.id) {
        case 'inst_wtw':
          return _profile.hasWtw;
        case 'inst_solar':
          return _profile.hasSolarPanels;
        case 'inst_quooker':
          return _profile.hasQuooker;
        case 'inst_softener':
          return _profile.hasWaterSoftener;
        case 'inst_sedum':
          return _profile.hasSedumRoof;
        default:
          return true;
      }
    }),
  );
  List<MaintenanceTask> get customTasks => List.unmodifiable(_customTasks);
  Map<String, double> get taskCostOverrides =>
      Map.unmodifiable(_taskCostOverrides);
  List<MjopCapitalItem> get customMjopItems =>
      List.unmodifiable(_customMjopItems);
  Set<String> get disabledDefaultMjopItemIds =>
      Set.unmodifiable(_disabledDefaultMjopItemIds);
  double? get currentReserveEuro => _currentReserveEuro;
  WeatherSnapshot? get weatherSnapshot => _weatherSnapshot;
  List<WeatherAlert> get activeWeatherAlerts =>
      List.unmodifiable(_activeWeatherAlerts);
  bool get isRefreshingWeather => _isRefreshingWeather;
  String? get lastWeatherError => _lastWeatherError;
  List<String> get dismissedWeatherEventKeys =>
      List.unmodifiable(_dismissedWeatherEventKeys);
  NotificationPermissionStatus get notificationPermissionStatus =>
      _notificationPermissionStatus;
  bool get areNotificationsActive =>
      _notificationPermissionStatus == NotificationPermissionStatus.granted;
  List<ScheduledNotificationItem> get scheduledNotifications =>
      List.unmodifiable(_scheduledNotifications);
  String? get pendingNotificationPayload => _pendingNotificationPayload;

  List<MjopCapitalItem> get activeMjopCapitalItems => [
        ...activeDefaultMjopItemsFor(
          _profile,
          disabledIds: _disabledDefaultMjopItemIds,
        ),
        ..._customMjopItems,
      ];

  Future<void> init() async {
    final saved = await _repository.load();
    if (saved != null) {
      _applyPersistedState(saved);
    } else {
      _recomputeWeatherAlerts();
    }
    await _notificationClient.initialize(
      onNotificationTap: receiveNotificationPayload,
    );
    final initialPayload = await _notificationClient
        .getInitialNotificationPayload();
    if (initialPayload != null && initialPayload.isNotEmpty) {
      _pendingNotificationPayload = initialPayload;
    }
    _notificationPermissionStatus = await _notificationClient
        .getPermissionStatus();
    if (_notificationPermissionStatus == NotificationPermissionStatus.granted) {
      await syncNotificationsNow(notify: false);
    }
    _isLoaded = true;
    notifyListeners();

    if (_profile.weatherAlertsEnabled &&
        _profile.hasWeatherLocation &&
        (_weatherSnapshot == null ||
            _weatherSnapshot!.isStale(now: _clock(), ttl: weatherCacheTtl))) {
      unawaited(refreshWeatherAlerts(force: false, silent: true));
    }
  }

  PersistedHomeState _buildPersistedState() => PersistedHomeState(
    profile: _profile,
    logsByTaskId: _logsByTaskId,
    usageByTaskId: _usageByTaskId,
    customTasks: _customTasks,
    dossierDocuments: _dossierDocuments,
    installations: _installations,
    passportRooms: _passportRooms,
    taskCostOverrides: _taskCostOverrides,
    customMjopItems: _customMjopItems,
    disabledDefaultMjopItemIds: _disabledDefaultMjopItemIds,
    currentReserveEuro: _currentReserveEuro,
    activeWalkthrough: _activeWalkthrough,
    weatherSnapshot: _weatherSnapshot,
    dismissedWeatherEventKeys: _dismissedWeatherEventKeys,
    deliveryDefects: _deliveryDefects,
  );

  void _applyPersistedState(PersistedHomeState saved) {
    _profile = saved.profile;
    _logsByTaskId = {
      for (final entry in saved.logsByTaskId.entries)
        entry.key: List<MaintenanceLogEntry>.from(entry.value),
    };
    _usageByTaskId = Map<String, double>.from(saved.usageByTaskId);
    _customTasks = List<MaintenanceTask>.from(saved.customTasks);
    _dossierDocuments = List<DossierDocument>.from(saved.dossierDocuments);
    _installations = List<HomeInstallation>.from(saved.installations);
    _passportRooms = List<HomeRoom>.from(
      saved.passportRooms ?? createDefaultPassportRooms(),
    );
    _taskCostOverrides = Map<String, double>.from(saved.taskCostOverrides);
    _customMjopItems = List<MjopCapitalItem>.from(saved.customMjopItems);
    _disabledDefaultMjopItemIds = Set<String>.from(
      saved.disabledDefaultMjopItemIds,
    );
    _currentReserveEuro = saved.currentReserveEuro;
    final loadedWalkthrough = saved.activeWalkthrough;
    _activeWalkthrough =
        (loadedWalkthrough != null && !loadedWalkthrough.isStale())
        ? loadedWalkthrough
        : null;
    _weatherSnapshot = saved.weatherSnapshot;
    _dismissedWeatherEventKeys = List<String>.from(
      saved.dismissedWeatherEventKeys,
    );
    _deliveryDefects = List<DeliveryDefect>.from(saved.deliveryDefects);
    _pruneActiveWalkthrough();
    _recomputeWeatherAlerts();
  }

  Future<void> _persist() async {
    await _repository.save(_buildPersistedState());
  }

  /// Exports the full persisted home state as a versioned JSON backup string.
  String exportBackupJson({DateTime? exportedAt}) {
    return _repository.exportBackupJson(
      _buildPersistedState(),
      exportedAt: exportedAt ?? _clock(),
    );
  }

  /// Validates a JSON backup string without mutating state.
  PersistedHomeState validateBackupJson(String raw) {
    return _repository.parseBackupJson(raw);
  }

  /// Replaces local state with a previously validated [PersistedHomeState].
  Future<void> restoreFromBackup(PersistedHomeState state) async {
    _applyPersistedState(state);
    _lastWeatherError = null;
    notifyListeners();
    await _persist();
    await syncNotificationsNow();
  }

  /// Parses, validates, and restores the full persisted state from [raw] JSON.
  Future<void> restoreBackupJson(String raw) async {
    final parsed = _repository.parseBackupJson(raw);
    await restoreFromBackup(parsed);
  }

  /// Counts how many tasks would be active for a draft [HomeProfile] (used in onboarding preview).
  int previewTaskCountFor(HomeProfile draft) {
    final allTasks = [...defaultMaintenanceTasks, ..._customTasks];
    return allTasks.where((t) => _isTaskEnabledFor(t, draft)).length;
  }

  bool _isTaskEnabled(MaintenanceTask task) =>
      _isTaskEnabledFor(task, _profile);

  bool _isTaskEnabledFor(MaintenanceTask task, HomeProfile targetProfile) {
    switch (task.featureFlag) {
      case null:
        return true;
      case 'wtw':
        return targetProfile.hasWtw;
      case 'hybridHeating':
        return targetProfile.heatingType == HeatingType.hybridHeatPump;
      case 'largeFgas':
        return targetProfile.hasLargeFgasSystem;
      case 'solar':
        return targetProfile.hasSolarPanels;
      case 'waterSoftener':
        return targetProfile.hasWaterSoftener;
      case 'quooker':
        return targetProfile.hasQuooker;
      case 'quookerCube':
        return targetProfile.hasQuooker && targetProfile.hasQuookerCube;
      case 'sedumRoof':
        return targetProfile.hasSedumRoof;
      case 'garageDoor':
        return targetProfile.hasGarageDoor;
      case 'vve':
        return targetProfile.hasVve;
      default:
        return true;
    }
  }

  /// All active maintenance tasks dynamically evaluated against [HomeProfile].
  List<EvaluatedMaintenanceTask> get evaluatedTasks {
    final now = _clock();
    final allTasks = [...defaultMaintenanceTasks, ..._customTasks];
    final result = <EvaluatedMaintenanceTask>[];

    for (final task in allTasks) {
      if (!_isTaskEnabled(task)) continue;
      result.add(_evaluateTask(task, now));
    }

    result.sort((a, b) {
      final urgencyOrder = a.urgency.index.compareTo(b.urgency.index);
      if (urgencyOrder != 0) return urgencyOrder;
      final aDate = a.nextDueDate;
      final bDate = b.nextDueDate;
      if (aDate != null && bDate != null) {
        return aDate.compareTo(bDate);
      }
      if (aDate != null) return -1;
      if (bDate != null) return 1;
      return a.task.title.compareTo(b.task.title);
    });

    return result;
  }

  EvaluatedMaintenanceTask? findTaskById(String taskId) {
    for (final item in evaluatedTasks) {
      if (item.task.id == taskId) return item;
    }
    return null;
  }

  List<EvaluatedMaintenanceTask> get urgentTasks => evaluatedTasks
      .where(
        (t) =>
            t.urgency == TaskUrgency.overdue ||
            t.urgency == TaskUrgency.dueSoon,
      )
      .toList();

  List<EvaluatedMaintenanceTask> get overdueTasks =>
      evaluatedTasks.where((t) => t.urgency == TaskUrgency.overdue).toList();

  List<EvaluatedMaintenanceTask> get warrantyTasks =>
      evaluatedTasks.where((t) => t.task.warrantyRequired).toList();

  List<EvaluatedMaintenanceTask> tasksForSeason(SeasonalBundle season) {
    return evaluatedTasks.where((t) {
      if (season == SeasonalBundle.spring) {
        return t.task.seasonalBundle.includesSpring;
      }
      if (season == SeasonalBundle.autumn) {
        return t.task.seasonalBundle.includesAutumn;
      }
      return false;
    }).toList();
  }

  /// Overall maintenance health score from 0 to 100.
  int get healthScore {
    final calendarTasks = evaluatedTasks
        .where((t) => t.urgency != TaskUrgency.onSignal)
        .toList();
    if (calendarTasks.isEmpty) return 100;
    final overdueCount = calendarTasks
        .where((t) => t.urgency == TaskUrgency.overdue)
        .length;
    final dueSoonCount = calendarTasks
        .where((t) => t.urgency == TaskUrgency.dueSoon)
        .length;
    final penalty = (overdueCount * 10) + (dueSoonCount * 3);
    return (100 - penalty).clamp(25, 100);
  }

  EvaluatedMaintenanceTask _evaluateTask(MaintenanceTask task, DateTime now) {
    final logs = List<MaintenanceLogEntry>.from(_logsByTaskId[task.id] ?? [])
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    final lastCompleted = logs.isNotEmpty ? logs.first.completedAt : null;
    final currentUsage = _usageByTaskId[task.id] ?? 0;

    final dynamicCalc = _computeDynamicInterval(task, now);
    final effectiveDays = dynamicCalc.$1;
    final effectiveLabel = dynamicCalc.$2;
    final dynamicReason = dynamicCalc.$3;

    if (effectiveDays <= 0) {
      return EvaluatedMaintenanceTask(
        task: task,
        effectiveIntervalDays: 0,
        effectiveIntervalLabel: effectiveLabel,
        dynamicReason: dynamicReason,
        lastCompletedAt: lastCompleted,
        nextDueDate: null,
        urgency: TaskUrgency.onSignal,
        logs: logs,
        currentUsage: currentUsage,
      );
    }

    final anchorDate = lastCompleted ?? _profile.deliveryDate;
    final nextDue = anchorDate.add(Duration(days: effectiveDays));
    final startOfToday = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(nextDue.year, nextDue.month, nextDue.day);
    final daysRemaining = dueDay.difference(startOfToday).inDays;

    final leadWindow = task.warrantyRequired
        ? _profile.warrantyLeadDays
        : (effectiveDays <= 45 ? 7 : 21);

    TaskUrgency urgency;
    if (daysRemaining < 0) {
      urgency = TaskUrgency.overdue;
    } else if (daysRemaining <= leadWindow) {
      urgency = TaskUrgency.dueSoon;
    } else {
      urgency = TaskUrgency.upcoming;
    }

    // Usage-based override (e.g. Quooker CUBE 3500 L filter)
    final threshold = task.usageThreshold;
    if (threshold != null && threshold > 0) {
      final ratio = currentUsage / threshold;
      if (ratio >= 1.0) {
        urgency = TaskUrgency.overdue;
      } else if (ratio >= 0.85 && urgency == TaskUrgency.upcoming) {
        urgency = TaskUrgency.dueSoon;
      }
    }

    return EvaluatedMaintenanceTask(
      task: task,
      effectiveIntervalDays: effectiveDays,
      effectiveIntervalLabel: effectiveLabel,
      dynamicReason: dynamicReason,
      lastCompletedAt: lastCompleted,
      nextDueDate: nextDue,
      urgency: urgency,
      logs: logs,
      currentUsage: currentUsage,
    );
  }

  /// Returns (effectiveIntervalDays, humanLabel, optionalDynamicReason).
  (int, String, String?) _computeDynamicInterval(
    MaintenanceTask task,
    DateTime now,
  ) {
    final inDustPhase = _profile.isInConstructionDustPhase(now);

    switch (task.id) {
      case 'vent_valves_grilles':
        if (inDustPhase) {
          return (
            30,
            'Elke maand (bouwstof-fase)',
            'Versneld in de eerste 6 maanden na oplevering door bouwstof.',
          );
        }
        return (task.baseIntervalDays, task.intervalSummary, null);

      case 'vent_wtw_filter_check':
        if (inDustPhase) {
          return (
            45,
            'Elke 6 weken (bouwstof-fase)',
            'Eerste 6 maanden na oplevering: filters raken sneller verzadigd door bouwstof.',
          );
        }
        return (task.baseIntervalDays, task.intervalSummary, null);

      case 'vent_wtw_filter_replace':
        if (_profile.nearBusyRoad) {
          return (
            90,
            'Elke 3 maanden (4x per jaar)',
            'Woning ligt nabij drukke weg/snelweg: fijnstof vraagt om 4x per jaar vervangen.',
          );
        }
        return (task.baseIntervalDays, task.intervalSummary, null);

      case 'water_softener_salt':
        if (_profile.waterHardnessDh >= 11) {
          return (
            28,
            'Elke 4 weken bijvullen',
            'Lokale waterhardheid (${_profile.waterHardnessDh.toStringAsFixed(1)} °dH) is hoog.',
          );
        }
        if (_profile.waterHardnessDh < 7) {
          return (
            56,
            'Elke 8 weken bijvullen',
            'Relatief zacht water (${_profile.waterHardnessDh.toStringAsFixed(1)} °dH).',
          );
        }
        return (
          42,
          'Elke 6 weken bijvullen',
          'Afgestemd op gemiddelde waterhardheid (${_profile.waterHardnessDh.toStringAsFixed(1)} °dH).',
        );

      case 'water_quooker_hitac':
        if (_profile.hasWaterSoftener) {
          return (
            1460,
            'Elke 48 maanden',
            'Waterontharder actief: lager kalkgehalte verlengt de levensduur van het HiTAC-filter.',
          );
        }
        if (_profile.waterHardnessDh >= 11) {
          return (
            365,
            'Elke 12 maanden',
            'Hard water (${_profile.waterHardnessDh.toStringAsFixed(1)} °dH) zonder waterontharder.',
          );
        }
        if (_profile.waterHardnessDh >= 7) {
          return (
            1095,
            'Elke 36 maanden',
            'Gemiddelde waterhardheid (${_profile.waterHardnessDh.toStringAsFixed(1)} °dH).',
          );
        }
        return (
          1825,
          'Elke 60 maanden',
          'Zacht water (${_profile.waterHardnessDh.toStringAsFixed(1)} °dH).',
        );

      case 'water_quooker_reservoir':
        if (!_profile.hasWaterSoftener && _profile.waterHardnessDh > 10) {
          return (
            1095,
            'Elke 3 jaar',
            'Water > 10 °dH zonder ontharder: eerder intern ontkalken aanbevolen.',
          );
        }
        return (
          1825,
          'Elke 5 jaar',
          _profile.hasWaterSoftener
              ? 'Waterontharder beschermt het reservoir tegen kalkaanslag.'
              : null,
        );

      case 'roof_sedum_regular':
        if (_profile.manyTreesNearby) {
          return (
            120,
            '3x per jaar (mrt–apr, sep–okt + extra nov)',
            'Veel bomen rondom de woning: extra blad- en afvoercheck in november.',
          );
        }
        return (task.baseIntervalDays, task.intervalSummary, null);

      case 'ext_gutters_roofs':
        if (_profile.manyTreesNearby) {
          return (
            180,
            '2x per jaar (voorjaar & okt/nov)',
            'Veel bomen rondom de woning: vaker bladeren en mos verwijderen.',
          );
        }
        return (task.baseIntervalDays, task.intervalSummary, null);

      default:
        return (task.baseIntervalDays, task.intervalSummary, null);
    }
  }

  Future<void> updateProfile(HomeProfile updated) async {
    final previous = _profile;
    _profile = updated;
    if (!_profile.weatherAlertsEnabled) {
      _lastWeatherError = null;
    }
    _pruneActiveWalkthrough();
    _recomputeWeatherAlerts();
    notifyListeners();
    await _persist();

    final notificationPrefChanged =
        previous.monthlySmokeAlarmReminder !=
            updated.monthlySmokeAlarmReminder ||
        previous.bundleSeasonalReminders != updated.bundleSeasonalReminders ||
        previous.warrantyLeadDays != updated.warrantyLeadDays;
    if (notificationPrefChanged) {
      await syncNotificationsNow();
    } else {
      _scheduleNotificationSync();
    }
  }

  Future<void> completeOnboarding(HomeProfile configuredProfile) async {
    _profile = configuredProfile.copyWith(hasCompletedOnboarding: true);
    if (_logsByTaskId.isEmpty) {
      _dossierDocuments = createDefaultDossierDocuments(_profile.deliveryDate);
    }
    _pruneActiveWalkthrough();
    _recomputeWeatherAlerts();
    notifyListeners();
    await _persist();

    if (_notificationPermissionStatus == NotificationPermissionStatus.granted) {
      await syncNotificationsNow();
    } else if (_notificationPermissionStatus !=
        NotificationPermissionStatus.unsupported) {
      await requestNotificationPermissionAndSync();
    }

    if (_profile.weatherAlertsEnabled && _profile.hasWeatherLocation) {
      unawaited(refreshWeatherAlerts(force: false, silent: true));
    }
  }

  Future<void> reopenOnboarding() async {
    _profile = _profile.copyWith(hasCompletedOnboarding: false);
    notifyListeners();
    await _persist();
  }

  Future<void> completeTask({
    required String taskId,
    required String performedBy,
    DateTime? completedAt,
    String? notes,
    double? costEuro,
    bool saveToDossier = false,
    String? documentId,
    String? documentTitle,
    String? documentReference,
    DateTime? documentWarrantyUntil,
    List<DossierAttachment> documentAttachments = const [],
  }) async {
    final timestamp = completedAt ?? DateTime.now();
    final task = findTaskById(taskId)?.task;
    String? dossierDocId;

    if (saveToDossier && task != null) {
      dossierDocId = (documentId != null && documentId.trim().isNotEmpty)
          ? documentId.trim()
          : 'doc_${timestamp.millisecondsSinceEpoch}';
      final doc = DossierDocument(
        id: dossierDocId,
        title: (documentTitle != null && documentTitle.trim().isNotEmpty)
            ? documentTitle.trim()
            : 'Onderhoud: ${task.component}',
        type: task.warrantyRequired
            ? DossierDocumentType.maintenanceReport
            : DossierDocumentType.invoice,
        categoryName: task.category.label,
        date: timestamp,
        provider: performedBy,
        referenceNumber: documentReference?.trim().isEmpty ?? true
            ? null
            : documentReference!.trim(),
        notes: notes?.trim().isEmpty ?? true ? null : notes!.trim(),
        linkedTaskId: taskId,
        warrantyUntil: documentWarrantyUntil,
        attachments: List<DossierAttachment>.from(documentAttachments),
      );
      _dossierDocuments = [doc, ..._dossierDocuments];
    }

    final entry = MaintenanceLogEntry(
      id: 'log_${timestamp.millisecondsSinceEpoch}',
      completedAt: timestamp,
      performedBy: performedBy,
      notes: notes?.trim().isEmpty ?? true ? null : notes!.trim(),
      costEuro: costEuro,
      dossierItemId: dossierDocId,
    );

    final existing = List<MaintenanceLogEntry>.from(
      _logsByTaskId[taskId] ?? [],
    );
    existing.insert(0, entry);
    _logsByTaskId[taskId] = existing;

    // Reset usage meter when a usage-triggered task (e.g. Quooker CUBE filter) is completed
    if (task?.usageThreshold != null) {
      _usageByTaskId[taskId] = 0;
    }

    _recomputeWeatherAlerts();
    notifyListeners();
    await _persist();
    await syncNotificationsNow();
  }

  Future<void> updateUsage(String taskId, double newValue) async {
    _usageByTaskId[taskId] = newValue.clamp(0, 100000);
    notifyListeners();
    await _persist();
  }

  Future<void> addCustomTask(MaintenanceTask task) async {
    _customTasks = [..._customTasks, task];
    notifyListeners();
    await _persist();
    await syncNotificationsNow();
  }

  Future<void> deleteCustomTask(String taskId) async {
    _customTasks = _customTasks.where((t) => t.id != taskId).toList();
    _logsByTaskId.remove(taskId);
    _usageByTaskId.remove(taskId);
    _taskCostOverrides.remove(taskId);
    _pruneActiveWalkthrough();
    notifyListeners();
    await _persist();
    await syncNotificationsNow();
  }

  Future<void> addDossierDocument(DossierDocument doc) async {
    _dossierDocuments = [doc, ..._dossierDocuments];
    notifyListeners();
    await _persist();
    await syncNotificationsNow();
  }

  Future<void> deleteDossierDocument(String id) async {
    DossierDocument? existing;
    for (final doc in _dossierDocuments) {
      if (doc.id == id) {
        existing = doc;
        break;
      }
    }
    if (existing != null) {
      try {
        await _dossierFileStore.deleteAllForDocument(
          existing.id,
          attachments: existing.attachments,
        );
      } catch (_) {
        // Ignore missing local files during cleanup.
      }
    }
    _dossierDocuments = _dossierDocuments.where((d) => d.id != id).toList();
    notifyListeners();
    await _persist();
    await syncNotificationsNow();
  }

  Future<void> removeAttachmentFromDocument(
    String documentId,
    String attachmentId,
  ) async {
    DossierAttachment? removed;
    _dossierDocuments = _dossierDocuments.map((doc) {
      if (doc.id != documentId) return doc;
      for (final att in doc.attachments) {
        if (att.id == attachmentId) {
          removed = att;
          break;
        }
      }
      return doc.copyWith(
        attachments: doc.attachments
            .where((att) => att.id != attachmentId)
            .toList(),
      );
    }).toList();

    if (removed != null) {
      try {
        await _dossierFileStore.deleteAttachment(removed!);
      } catch (_) {
        // Ignore missing local files during cleanup.
      }
    }
    notifyListeners();
    await _persist();
  }

  /// Unified warranty timeline combining enabled [HomeInstallation.warrantyYears]
  /// (anchored to `profile.deliveryDate`) and explicit [DossierDocument.warrantyUntil]
  /// dates, sorted soonest-expiring first.
  List<WarrantyTimelineItem> get warrantyTimelineItems {
    final now = _clock();
    final leadDays = _profile.warrantyLeadDays;
    final delivery = _profile.deliveryDate;
    final items = <WarrantyTimelineItem>[];

    for (final inst in installations) {
      final years = inst.warrantyYears;
      if (years == null || years <= 0) continue;
      final endDate = DateTime(delivery.year + years, delivery.month, delivery.day);
      items.add(
        WarrantyTimelineItem.compute(
          id: 'inst_warranty_${inst.id}',
          title: inst.name,
          subtitle: 'Installatie • $years jaar garantie',
          sourceKind: WarrantySourceKind.installation,
          startDate: delivery,
          endDate: endDate,
          leadDays: leadDays,
          referenceDate: now,
          sourceId: inst.id,
        ),
      );
    }

    for (final doc in _dossierDocuments) {
      final until = doc.warrantyUntil;
      if (until == null) continue;
      final subtitle = (doc.provider != null && doc.provider!.trim().isNotEmpty)
          ? '${doc.type.label} • ${doc.provider}'
          : '${doc.type.label} • ${doc.categoryName}';
      items.add(
        WarrantyTimelineItem.compute(
          id: 'doc_warranty_${doc.id}',
          title: doc.title,
          subtitle: subtitle,
          sourceKind: WarrantySourceKind.document,
          startDate: doc.date,
          endDate: until,
          leadDays: leadDays,
          referenceDate: now,
          sourceId: doc.id,
        ),
      );
    }

    items.sort((a, b) {
      final dateOrder = a.endDate.compareTo(b.endDate);
      if (dateOrder != 0) return dateOrder;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return List.unmodifiable(items);
  }

  Future<void> updateInstallation(HomeInstallation updated) async {
    _installations = _installations
        .map((item) => item.id == updated.id ? updated : item)
        .toList();
    notifyListeners();
    await _persist();
  }

  List<DossierDocument> documentsForTask(String taskId) =>
      _dossierDocuments.where((d) => d.linkedTaskId == taskId).toList();

  // --- Budget & MJOP ---

  BudgetOverview computeBudgetOverview(int year, {DateTime? referenceDate}) {
    return _mjopCalculator.compute(
      evaluatedTasks: evaluatedTasks,
      allKnownTasks: [...defaultMaintenanceTasks, ..._customTasks],
      logsByTaskId: _logsByTaskId,
      taskCostOverrides: _taskCostOverrides,
      capitalItems: activeMjopCapitalItems,
      profile: _profile,
      selectedYear: year,
      currentReserveEuro: _currentReserveEuro,
      referenceDate: referenceDate,
    );
  }

  Future<void> setTaskCostOverride(String itemId, double? costEuro) async {
    if (costEuro == null) {
      _taskCostOverrides.remove(itemId);
    } else {
      _taskCostOverrides[itemId] = costEuro < 0 ? 0 : costEuro;
    }
    notifyListeners();
    await _persist();
  }

  Future<void> addCustomMjopItem(MjopCapitalItem item) async {
    _customMjopItems = [..._customMjopItems, item];
    notifyListeners();
    await _persist();
  }

  Future<void> updateCustomMjopItem(MjopCapitalItem updated) async {
    _customMjopItems = _customMjopItems
        .map((item) => item.id == updated.id ? updated : item)
        .toList();
    notifyListeners();
    await _persist();
  }

  Future<void> deleteCustomMjopItem(String id) async {
    _customMjopItems = _customMjopItems.where((item) => item.id != id).toList();
    notifyListeners();
    await _persist();
  }

  Future<void> setDefaultMjopItemEnabled(String id, bool enabled) async {
    if (enabled) {
      _disabledDefaultMjopItemIds.remove(id);
    } else {
      _disabledDefaultMjopItemIds.add(id);
    }
    notifyListeners();
    await _persist();
  }

  Future<void> updateCurrentReserve(double? amountEuro) async {
    _currentReserveEuro = amountEuro == null
        ? null
        : (amountEuro < 0 ? 0 : amountEuro);
    notifyListeners();
    await _persist();
  }

  // --- Seasonal Walkthrough ---

  SeasonalWalkthroughSession? get activeWalkthrough =>
      (_activeWalkthrough != null && !_activeWalkthrough!.isStale())
      ? _activeWalkthrough
      : null;

  SeasonalWalkthroughSession? activeWalkthroughFor(SeasonalBundle season) {
    final session = activeWalkthrough;
    if (session == null || session.season != season) return null;
    return session;
  }

  EvaluatedMaintenanceTask? get currentWalkthroughTask {
    final taskId = activeWalkthrough?.currentTaskId;
    if (taskId == null) return null;
    return findTaskById(taskId);
  }

  void _pruneActiveWalkthrough() {
    final session = _activeWalkthrough;
    if (session == null) return;
    if (session.isStale()) {
      _activeWalkthrough = null;
      return;
    }

    final activeIds = evaluatedTasks.map((e) => e.task.id).toSet();
    final prunedTaskIds = session.taskIds.where(activeIds.contains).toList();
    if (prunedTaskIds.isEmpty) {
      _activeWalkthrough = null;
      return;
    }

    final prefixLength = session.currentIndex.clamp(0, session.taskIds.length);
    final removedBeforeCurrent = session.taskIds
        .take(prefixLength)
        .where((id) => !activeIds.contains(id))
        .length;
    final adjustedIndex = (session.currentIndex - removedBeforeCurrent).clamp(
      0,
      prunedTaskIds.length,
    );

    _activeWalkthrough = session.copyWith(
      taskIds: prunedTaskIds,
      currentIndex: adjustedIndex,
      completedTaskIds: session.completedTaskIds
          .where(activeIds.contains)
          .toList(),
      skippedTaskIds: session.skippedTaskIds.where(activeIds.contains).toList(),
    );
  }

  Future<SeasonalWalkthroughSession?> startSeasonalWalkthrough(
    SeasonalBundle season, {
    bool forceRestart = false,
  }) async {
    if (!forceRestart && activeWalkthroughFor(season) != null) {
      _pruneActiveWalkthrough();
      if (_activeWalkthrough != null) {
        notifyListeners();
        await _persist();
        return _activeWalkthrough;
      }
    }

    final orderedTasks = List<EvaluatedMaintenanceTask>.from(
      tasksForSeason(season),
    )..sort((a, b) {
        final diyOrder = (a.task.performer.isDiy ? 0 : 1).compareTo(
          b.task.performer.isDiy ? 0 : 1,
        );
        if (diyOrder != 0) return diyOrder;
        final urgencyOrder = a.urgency.index.compareTo(b.urgency.index);
        if (urgencyOrder != 0) return urgencyOrder;
        final categoryOrder = a.task.category.index.compareTo(
          b.task.category.index,
        );
        if (categoryOrder != 0) return categoryOrder;
        return a.task.title.compareTo(b.task.title);
      });

    _activeWalkthrough = SeasonalWalkthroughSession(
      season: season,
      taskIds: orderedTasks.map((t) => t.task.id).toList(),
      currentIndex: 0,
      completedTaskIds: const [],
      skippedTaskIds: const [],
      sessionTotalCostEuro: 0,
      startedAt: DateTime.now(),
    );
    notifyListeners();
    await _persist();
    return _activeWalkthrough;
  }

  Future<void> completeCurrentWalkthroughTask({
    String? performedBy,
    DateTime? completedAt,
    String? notes,
    double? costEuro,
    bool saveToDossier = false,
    String? documentTitle,
    String? documentReference,
  }) async {
    final session = activeWalkthrough;
    final taskId = session?.currentTaskId;
    if (session == null || taskId == null) return;

    final evaluated = findTaskById(taskId);
    final effectivePerformer =
        (performedBy != null && performedBy.trim().isNotEmpty)
        ? performedBy.trim()
        : (evaluated?.task.performer.label ?? 'Bewoner');

    final updatedCompleted = session.completedTaskIds.contains(taskId)
        ? session.completedTaskIds
        : [...session.completedTaskIds, taskId];
    final updatedSkipped = session.skippedTaskIds
        .where((id) => id != taskId)
        .toList();
    final addedCost = (costEuro != null && costEuro > 0) ? costEuro : 0.0;

    _activeWalkthrough = session.copyWith(
      currentIndex: (session.currentIndex + 1).clamp(0, session.taskIds.length),
      completedTaskIds: updatedCompleted,
      skippedTaskIds: updatedSkipped,
      sessionTotalCostEuro: session.sessionTotalCostEuro + addedCost,
    );

    await completeTask(
      taskId: taskId,
      performedBy: effectivePerformer,
      completedAt: completedAt,
      notes: notes,
      costEuro: costEuro,
      saveToDossier: saveToDossier,
      documentTitle: documentTitle,
      documentReference: documentReference,
    );
  }

  Future<void> skipCurrentWalkthroughTask() async {
    final session = activeWalkthrough;
    final taskId = session?.currentTaskId;
    if (session == null || taskId == null) return;

    final updatedSkipped =
        (!session.completedTaskIds.contains(taskId) &&
            !session.skippedTaskIds.contains(taskId))
        ? [...session.skippedTaskIds, taskId]
        : session.skippedTaskIds;

    _activeWalkthrough = session.copyWith(
      currentIndex: (session.currentIndex + 1).clamp(0, session.taskIds.length),
      skippedTaskIds: updatedSkipped,
    );
    notifyListeners();
    await _persist();
  }

  Future<void> previousWalkthroughTask() async {
    final session = activeWalkthrough;
    if (session == null || session.currentIndex <= 0) return;

    _activeWalkthrough = session.copyWith(
      currentIndex: session.currentIndex - 1,
    );
    notifyListeners();
    await _persist();
  }

  Future<void> revisitSkippedWalkthroughTasks() async {
    final session = activeWalkthrough;
    if (session == null || session.skippedTaskIds.isEmpty) return;

    final activeIds = evaluatedTasks.map((e) => e.task.id).toSet();
    final activeSkipped = session.skippedTaskIds
        .where(activeIds.contains)
        .toList();
    if (activeSkipped.isEmpty) {
      _activeWalkthrough = session.copyWith(skippedTaskIds: const []);
      notifyListeners();
      await _persist();
      return;
    }

    final skippedSet = activeSkipped.toSet();
    final keptTasks = session.taskIds
        .where((id) => activeIds.contains(id) && !skippedSet.contains(id))
        .toList();
    final reorderedTaskIds = [...keptTasks, ...activeSkipped];

    _activeWalkthrough = session.copyWith(
      taskIds: reorderedTaskIds,
      currentIndex: keptTasks.length,
      skippedTaskIds: const [],
    );
    notifyListeners();
    await _persist();
  }

  Future<void> clearWalkthrough() async {
    _activeWalkthrough = null;
    notifyListeners();
    await _persist();
  }

  // --- Weather Triggers (Open-Meteo) ---

  void _recomputeWeatherAlerts() {
    if (!_profile.weatherAlertsEnabled || _weatherSnapshot == null) {
      _activeWeatherAlerts = const [];
      return;
    }
    _activeWeatherAlerts = evaluateWeatherTriggers(
      snapshot: _weatherSnapshot!,
      profile: _profile,
      logsByTaskId: _logsByTaskId,
      dismissedEventKeys: _dismissedWeatherEventKeys.toSet(),
      now: _clock(),
    );
  }

  Future<List<WeatherLocationCandidate>> searchWeatherLocations(String query) {
    return _weatherService.searchLocations(query);
  }

  Future<void> setWeatherAlertsEnabled(bool enabled) async {
    _profile = _profile.copyWith(weatherAlertsEnabled: enabled);
    _lastWeatherError = null;
    _recomputeWeatherAlerts();
    notifyListeners();
    await _persist();

    if (enabled && _profile.hasWeatherLocation) {
      await refreshWeatherAlerts(force: false);
    }
  }

  Future<bool> setWeatherLocation({
    required String locationName,
    required double latitude,
    required double longitude,
    String? postcode,
    bool enableAlerts = true,
  }) async {
    _profile = _profile.copyWith(
      postcode: postcode,
      locationName: locationName,
      latitude: latitude,
      longitude: longitude,
      weatherAlertsEnabled: enableAlerts || _profile.weatherAlertsEnabled,
    );
    _lastWeatherError = null;
    _recomputeWeatherAlerts();
    notifyListeners();
    await _persist();

    if (_profile.weatherAlertsEnabled) {
      return refreshWeatherAlerts(force: true);
    }
    return true;
  }

  Future<bool> refreshWeatherAlerts({
    bool force = false,
    bool silent = false,
  }) async {
    if (!_profile.weatherAlertsEnabled || !_profile.hasWeatherLocation) {
      _lastWeatherError = null;
      _recomputeWeatherAlerts();
      notifyListeners();
      return false;
    }

    final now = _clock();
    final snapshot = _weatherSnapshot;
    final sameCoordinates =
        snapshot != null &&
        (snapshot.latitude - _profile.latitude!).abs() < 0.001 &&
        (snapshot.longitude - _profile.longitude!).abs() < 0.001;

    if (!force &&
        snapshot != null &&
        sameCoordinates &&
        !snapshot.isStale(now: now, ttl: weatherCacheTtl)) {
      _recomputeWeatherAlerts();
      notifyListeners();
      return true;
    }

    if (_isRefreshingWeather) return false;

    _isRefreshingWeather = true;
    if (!silent) {
      _lastWeatherError = null;
    }
    notifyListeners();

    try {
      final fetched = await _weatherService.fetchWeatherSnapshot(
        latitude: _profile.latitude!,
        longitude: _profile.longitude!,
        locationName: _profile.locationName,
        now: now,
      );
      _weatherSnapshot = fetched;
      _lastWeatherError = null;
      _recomputeWeatherAlerts();
      _isRefreshingWeather = false;
      notifyListeners();
      await _persist();
      return true;
    } on OpenMeteoException catch (e) {
      if (!silent) {
        _lastWeatherError = e.message;
      }
      _recomputeWeatherAlerts();
      _isRefreshingWeather = false;
      notifyListeners();
      return false;
    } catch (_) {
      if (!silent) {
        _lastWeatherError =
            'Kan weergegevens nu niet ophalen. Probeer het later opnieuw.';
      }
      _recomputeWeatherAlerts();
      _isRefreshingWeather = false;
      notifyListeners();
      return false;
    }
  }

  Future<void> dismissWeatherAlert(String eventKey) async {
    if (!_dismissedWeatherEventKeys.contains(eventKey)) {
      final updated = [..._dismissedWeatherEventKeys, eventKey];
      _dismissedWeatherEventKeys = updated.length > _maxDismissedWeatherKeys
          ? updated.sublist(updated.length - _maxDismissedWeatherKeys)
          : updated;
    }
    _recomputeWeatherAlerts();
    notifyListeners();
    await _persist();
  }

  // --- Huispaspoort ---

  Future<HomeRoom?> addRoom({
    required String name,
    String iconName = 'meeting_room',
  }) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return null;
    final room = HomeRoom(
      id: 'room_${DateTime.now().microsecondsSinceEpoch}',
      name: trimmed,
      iconName: iconName,
    );
    _passportRooms = [..._passportRooms, room];
    notifyListeners();
    await _persist();
    return room;
  }

  Future<void> renameRoom(
    String roomId,
    String newName, {
    String? iconName,
  }) async {
    final trimmed = newName.trim();
    if (trimmed.isEmpty) return;
    _passportRooms = _passportRooms
        .map(
          (room) => room.id == roomId
              ? room.copyWith(name: trimmed, iconName: iconName ?? room.iconName)
              : room,
        )
        .toList();
    notifyListeners();
    await _persist();
  }

  Future<void> deleteRoom(String roomId) async {
    _passportRooms = _passportRooms.where((r) => r.id != roomId).toList();
    notifyListeners();
    await _persist();
  }

  Future<void> savePaintSpec(String roomId, PaintColorSpec spec) async {
    _passportRooms = _passportRooms.map((room) {
      if (room.id != roomId) return room;
      final exists = room.paints.any((p) => p.id == spec.id);
      final updatedPaints = exists
          ? room.paints.map((p) => p.id == spec.id ? spec : p).toList()
          : [...room.paints, spec];
      return room.copyWith(paints: updatedPaints);
    }).toList();
    notifyListeners();
    await _persist();
  }

  Future<void> deletePaintSpec(String roomId, String paintId) async {
    _passportRooms = _passportRooms.map((room) {
      if (room.id != roomId) return room;
      return room.copyWith(
        paints: room.paints.where((p) => p.id != paintId).toList(),
      );
    }).toList();
    notifyListeners();
    await _persist();
  }

  Future<void> saveMaterialSpec(String roomId, MaterialSpec spec) async {
    _passportRooms = _passportRooms.map((room) {
      if (room.id != roomId) return room;
      final exists = room.materials.any((m) => m.id == spec.id);
      final updatedMaterials = exists
          ? room.materials.map((m) => m.id == spec.id ? spec : m).toList()
          : [...room.materials, spec];
      return room.copyWith(materials: updatedMaterials);
    }).toList();
    notifyListeners();
    await _persist();
  }

  Future<void> deleteMaterialSpec(String roomId, String materialId) async {
    _passportRooms = _passportRooms.map((room) {
      if (room.id != roomId) return room;
      return room.copyWith(
        materials: room.materials.where((m) => m.id != materialId).toList(),
      );
    }).toList();
    notifyListeners();
    await _persist();
  }

  // --- Local Notifications ---

  void receiveNotificationPayload(String payload) {
    final trimmed = payload.trim();
    if (trimmed.isEmpty) return;
    _pendingNotificationPayload = trimmed;
    notifyListeners();
  }

  String? consumePendingNotificationPayload() {
    final payload = _pendingNotificationPayload;
    _pendingNotificationPayload = null;
    return payload;
  }

  void _scheduleNotificationSync() {
    if (_notificationPermissionStatus != NotificationPermissionStatus.granted) {
      return;
    }
    _notificationSyncTimer?.cancel();
    if (notificationSyncDebounce <= Duration.zero) {
      unawaited(syncNotificationsNow());
      return;
    }
    _notificationSyncTimer = Timer(notificationSyncDebounce, () {
      unawaited(syncNotificationsNow());
    });
  }

  Future<void> syncNotificationsNow({bool notify = true}) async {
    _notificationSyncTimer?.cancel();
    _notificationSyncTimer = null;

    if (_notificationPermissionStatus != NotificationPermissionStatus.granted) {
      _scheduledNotifications = const [];
      if (notify) notifyListeners();
      return;
    }

    final plan = _notificationPlanBuilder.build(
      profile: _profile,
      tasks: evaluatedTasks,
      documents: _dossierDocuments,
      now: _clock(),
    );
    _scheduledNotifications = plan;
    await _notificationClient.syncPlan(plan);
    if (notify) notifyListeners();
  }

  Future<NotificationPermissionStatus>
  requestNotificationPermissionAndSync() async {
    _notificationPermissionStatus = await _notificationClient
        .requestPermission();
    if (_notificationPermissionStatus == NotificationPermissionStatus.granted) {
      await syncNotificationsNow();
    } else {
      _scheduledNotifications = const [];
      notifyListeners();
    }
    return _notificationPermissionStatus;
  }

  Future<void> refreshNotificationPermissionStatus() async {
    _notificationPermissionStatus = await _notificationClient
        .getPermissionStatus();
    if (_notificationPermissionStatus == NotificationPermissionStatus.granted) {
      await syncNotificationsNow();
    } else {
      _scheduledNotifications = const [];
      notifyListeners();
    }
  }

  Future<void> sendTestNotification() async {
    if (_notificationPermissionStatus != NotificationPermissionStatus.granted) {
      return;
    }
    await _notificationClient.showTestNotification();
  }

  Future<bool> openNotificationSettings() {
    return _notificationClient.openSystemSettings();
  }

  // --- Calendar Export (.ics) ---

  Future<bool> exportTaskToCalendar(EvaluatedMaintenanceTask evaluated) async {
    if (evaluated.nextDueDate == null) return false;
    final ics = _icsExportService.buildTaskIcs(
      evaluated,
      _profile,
      now: _clock(),
    );
    await _icsExportService.shareIcs(
      icsContent: ics,
      fileName: 'heijmans-two-${evaluated.task.id}.ics',
      subject: '${evaluated.task.component}: ${evaluated.task.title}',
    );
    return true;
  }

  Future<void> exportSeasonalRoundToCalendar(SeasonalBundle season) async {
    final tasks = tasksForSeason(season);
    final ics = _icsExportService.buildSeasonalRoundIcs(
      season: season,
      tasks: tasks,
      profile: _profile,
      now: _clock(),
    );
    final label = season == SeasonalBundle.spring
        ? 'voorjaarsronde'
        : 'najaarsronde';
    await _icsExportService.shareIcs(
      icsContent: ics,
      fileName: 'heijmans-two-$label.ics',
      subject: 'Heijmans TWO ${season.label}',
    );
  }

  Future<void> exportFullScheduleToCalendar() async {
    final ics = _icsExportService.buildFullScheduleIcs(
      tasks: evaluatedTasks,
      documents: _dossierDocuments,
      profile: _profile,
      now: _clock(),
    );
    await _icsExportService.shareIcs(
      icsContent: ics,
      fileName: 'heijmans-two-onderhoud.ics',
      subject: '${_profile.homeName} - Onderhoudsagenda',
    );
  }

  // --- Opleverpunten & Nazorg ---

  List<DeliveryDefect> get deliveryDefects =>
      List.unmodifiable(_deliveryDefects);

  List<DeliveryDefect> get openDeliveryDefects =>
      List.unmodifiable(_deliveryDefects.where((d) => d.isOpen));

  List<AftercareMilestone> get aftercareMilestones => computeAftercareMilestones(
        _profile.deliveryDate,
        referenceDate: _clock(),
      );

  bool get hasApproachingAftercareMilestone => aftercareMilestones.any(
        (m) => m.isEarlyAftercare && m.isApproaching,
      );

  AftercareMilestone? get nextRelevantAftercareMilestone {
    final milestones = aftercareMilestones;
    for (final milestone in milestones) {
      if (milestone.isApproaching) return milestone;
    }
    for (final milestone in milestones) {
      if (!milestone.isPassed) return milestone;
    }
    return null;
  }

  List<String> get defectRoomOptions {
    final seen = <String>{};
    final result = <String>[];
    for (final name in [
      ...defaultDefectRoomPresets,
      ..._passportRooms.map((r) => r.name),
      ..._deliveryDefects.map((d) => d.room),
    ]) {
      final trimmed = name.trim();
      if (trimmed.isNotEmpty && seen.add(trimmed)) {
        result.add(trimmed);
      }
    }
    return result;
  }

  DeliveryDefect? findDeliveryDefectById(String defectId) {
    for (final defect in _deliveryDefects) {
      if (defect.id == defectId) return defect;
    }
    return null;
  }

  Future<DeliveryDefect> addDeliveryDefect(DeliveryDefect defect) async {
    final now = _clock();
    final normalized = defect.copyWith(
      updatedAt: now,
      resolvedAt: defect.status.isResolved
          ? (defect.resolvedAt ?? now)
          : null,
      clearResolvedAt: !defect.status.isResolved,
    );
    _deliveryDefects = [normalized, ..._deliveryDefects];
    notifyListeners();
    await _persist();
    return normalized;
  }

  Future<void> updateDeliveryDefect(DeliveryDefect updated) async {
    final existing = findDeliveryDefectById(updated.id);
    if (existing == null) return;

    final removedPhotos = existing.photoRelativePaths
        .where((p) => !updated.photoRelativePaths.contains(p))
        .toList();
    for (final photoPath in removedPhotos) {
      try {
        await _photoStore.deletePhoto(photoPath);
      } catch (_) {
        // Ignore missing local files during cleanup.
      }
    }

    final now = _clock();
    final normalized = updated.copyWith(
      updatedAt: now,
      resolvedAt: updated.status.isResolved
          ? (updated.resolvedAt ?? existing.resolvedAt ?? now)
          : null,
      clearResolvedAt: !updated.status.isResolved,
    );

    _deliveryDefects = _deliveryDefects
        .map((d) => d.id == normalized.id ? normalized : d)
        .toList();
    notifyListeners();
    await _persist();
  }

  Future<void> updateDefectStatus(
    String defectId,
    DefectStatus status, {
    String? heijmansReference,
    DateTime? scheduledDate,
    bool clearScheduledDate = false,
  }) async {
    final existing = findDeliveryDefectById(defectId);
    if (existing == null) return;

    final now = _clock();
    final trimmedRef = heijmansReference?.trim();
    final updated = existing.copyWith(
      status: status,
      updatedAt: now,
      resolvedAt: status.isResolved ? (existing.resolvedAt ?? now) : null,
      clearResolvedAt: !status.isResolved,
      heijmansReference: (trimmedRef != null && trimmedRef.isNotEmpty)
          ? trimmedRef
          : existing.heijmansReference,
      clearHeijmansReference: trimmedRef != null && trimmedRef.isEmpty,
      scheduledDate: scheduledDate ?? existing.scheduledDate,
      clearScheduledDate: clearScheduledDate,
    );

    _deliveryDefects = _deliveryDefects
        .map((d) => d.id == defectId ? updated : d)
        .toList();
    notifyListeners();
    await _persist();
  }

  Future<void> deleteDeliveryDefect(String defectId) async {
    final existing = findDeliveryDefectById(defectId);
    if (existing == null) return;

    try {
      await _photoStore.deletePhotosForDefect(
        existing.id,
        relativePaths: existing.photoRelativePaths,
      );
    } catch (_) {
      // Ignore cleanup errors if files were already removed.
    }

    _deliveryDefects = _deliveryDefects
        .where((d) => d.id != defectId)
        .toList();
    notifyListeners();
    await _persist();
  }

  @override
  void dispose() {
    _notificationSyncTimer?.cancel();
    super.dispose();
  }
}
