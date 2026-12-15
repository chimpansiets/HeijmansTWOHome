import 'package:material_ui/material_ui.dart';

enum MaintenanceCategory {
  ventilation(
    'Ventilatie',
    'WTW-systeem & mechanische ventilatie',
    Icons.air_rounded,
    Color(0xFF2D7D9A),
  ),
  heating(
    'Verwarming & Warmtepomp',
    'Warmtepomp, binnen- & buitenunit',
    Icons.thermostat_rounded,
    Color(0xFFC86D4A),
  ),
  solar(
    'Zonnepanelen & Omvormer',
    'PV-installatie en opbrengst',
    Icons.solar_power_rounded,
    Color(0xFFD49B27),
  ),
  water(
    'Water & Sanitair',
    'Quooker & waterontharder',
    Icons.water_drop_rounded,
    Color(0xFF2B6CB0),
  ),
  greenRoof(
    'Groendak / Sedumdak',
    'Sedum, bemesting & afvoer',
    Icons.eco_rounded,
    Color(0xFF3B7A57),
  ),
  exterior(
    'Gebouwschil & Tuin',
    'Schilderwerk, dakgoten, gevel & tuin',
    Icons.home_repair_service_rounded,
    Color(0xFF6B5B53),
  ),
  safety(
    'Veiligheid & Meterkast',
    'Rookmelders, aardlek & brandblusser',
    Icons.shield_outlined,
    Color(0xFFB84747),
  );

  const MaintenanceCategory(this.label, this.subtitle, this.icon, this.color);

  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
}

enum TriggerType {
  calendar('Kalender', Icons.calendar_month_rounded),
  usage('Gebruik', Icons.speed_rounded),
  signal('Signaal', Icons.notifications_active_outlined);

  const TriggerType(this.label, this.icon);
  final String label;
  final IconData icon;
}

enum PerformerType {
  resident('Bewoner'),
  residentOrPro('Bewoner / Vakman'),
  installer('Installateur'),
  specialist('Vakman / Specialist'),
  certifiedTech('Erkend monteur');

  const PerformerType(this.label);
  final String label;

  bool get isDiy =>
      this == PerformerType.resident || this == PerformerType.residentOrPro;
}

enum SeasonalBundle {
  none('Geen seizoensronde'),
  spring('Voorjaarsronde'),
  autumn('Najaarsronde'),
  both('Voorjaar & Najaar');

  const SeasonalBundle(this.label);
  final String label;

  bool get includesSpring =>
      this == SeasonalBundle.spring || this == SeasonalBundle.both;
  bool get includesAutumn =>
      this == SeasonalBundle.autumn || this == SeasonalBundle.both;
}

enum TaskUrgency {
  overdue('Achterstallig'),
  dueSoon('Binnenkort'),
  upcoming('Gepland'),
  onSignal('Op signaal');

  const TaskUrgency(this.label);
  final String label;
}

class MaintenanceLogEntry {
  const MaintenanceLogEntry({
    required this.id,
    required this.completedAt,
    required this.performedBy,
    this.notes,
    this.costEuro,
    this.dossierItemId,
  });

  final String id;
  final DateTime completedAt;
  final String performedBy;
  final String? notes;
  final double? costEuro;
  final String? dossierItemId;

  Map<String, dynamic> toJson() => {
        'id': id,
        'completedAt': completedAt.toIso8601String(),
        'performedBy': performedBy,
        'notes': notes,
        'costEuro': costEuro,
        'dossierItemId': dossierItemId,
      };

  factory MaintenanceLogEntry.fromJson(Map<String, dynamic> json) {
    return MaintenanceLogEntry(
      id: json['id'] as String,
      completedAt: DateTime.parse(json['completedAt'] as String),
      performedBy: json['performedBy'] as String? ?? 'Bewoner',
      notes: json['notes'] as String?,
      costEuro: (json['costEuro'] as num?)?.toDouble(),
      dossierItemId: json['dossierItemId'] as String?,
    );
  }
}

class MaintenanceTask {
  const MaintenanceTask({
    required this.id,
    required this.category,
    required this.component,
    required this.title,
    required this.description,
    required this.baseIntervalDays,
    required this.intervalSummary,
    required this.performer,
    required this.triggerType,
    required this.seasonalBundle,
    this.seasonalMonths = const [],
    this.warrantyRequired = false,
    this.warningTip,
    this.usageUnit,
    this.usageThreshold,
    this.signalHint,
    this.isCustom = false,
    this.featureFlag,
    this.defaultEstimatedCostEuro,
  });

  final String id;
  final MaintenanceCategory category;
  final String component;
  final String title;
  final String description;

  /// 0 means pure signal-based (no fixed calendar interval).
  final int baseIntervalDays;
  final String intervalSummary;
  final PerformerType performer;
  final TriggerType triggerType;
  final SeasonalBundle seasonalBundle;

  /// Preferred calendar months (1..12), e.g., [3, 4, 9, 10] for sedum roof.
  final List<int> seasonalMonths;
  final bool warrantyRequired;
  final String? warningTip;

  /// Optional usage trigger metadata (e.g. 3500 L for Quooker CUBE filter).
  final String? usageUnit;
  final double? usageThreshold;

  /// Optional signal hint displayed for signal-based or hybrid tasks.
  final String? signalHint;

  final bool isCustom;

  /// Links a task to an optional installation toggle in [HomeProfile].
  final String? featureFlag;

  /// Optional baseline cost estimate in EUR for MJOP projections.
  final double? defaultEstimatedCostEuro;

  Map<String, dynamic> toJson() => {
        'id': id,
        'category': category.name,
        'component': component,
        'title': title,
        'description': description,
        'baseIntervalDays': baseIntervalDays,
        'intervalSummary': intervalSummary,
        'performer': performer.name,
        'triggerType': triggerType.name,
        'seasonalBundle': seasonalBundle.name,
        'seasonalMonths': seasonalMonths,
        'warrantyRequired': warrantyRequired,
        'warningTip': warningTip,
        'usageUnit': usageUnit,
        'usageThreshold': usageThreshold,
        'signalHint': signalHint,
        'isCustom': isCustom,
        'featureFlag': featureFlag,
        'defaultEstimatedCostEuro': defaultEstimatedCostEuro,
      };

  factory MaintenanceTask.fromJson(Map<String, dynamic> json) {
    return MaintenanceTask(
      id: json['id'] as String,
      category: MaintenanceCategory.values.firstWhere(
        (e) => e.name == json['category'],
        orElse: () => MaintenanceCategory.exterior,
      ),
      component: json['component'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      baseIntervalDays: json['baseIntervalDays'] as int? ?? 180,
      intervalSummary: json['intervalSummary'] as String? ?? 'Halfjaarlijks',
      performer: PerformerType.values.firstWhere(
        (e) => e.name == json['performer'],
        orElse: () => PerformerType.resident,
      ),
      triggerType: TriggerType.values.firstWhere(
        (e) => e.name == json['triggerType'],
        orElse: () => TriggerType.calendar,
      ),
      seasonalBundle: SeasonalBundle.values.firstWhere(
        (e) => e.name == json['seasonalBundle'],
        orElse: () => SeasonalBundle.none,
      ),
      seasonalMonths:
          (json['seasonalMonths'] as List<dynamic>?)
              ?.map((e) => e as int)
              .toList() ??
          const [],
      warrantyRequired: json['warrantyRequired'] as bool? ?? false,
      warningTip: json['warningTip'] as String?,
      usageUnit: json['usageUnit'] as String?,
      usageThreshold: (json['usageThreshold'] as num?)?.toDouble(),
      signalHint: json['signalHint'] as String?,
      isCustom: json['isCustom'] as bool? ?? false,
      featureFlag: json['featureFlag'] as String?,
      defaultEstimatedCostEuro: (json['defaultEstimatedCostEuro'] as num?)
          ?.toDouble(),
    );
  }
}

/// Computed runtime view of a [MaintenanceTask] given the current [HomeProfile],
/// completion history, and optional usage counter.
class EvaluatedMaintenanceTask {
  const EvaluatedMaintenanceTask({
    required this.task,
    required this.effectiveIntervalDays,
    required this.effectiveIntervalLabel,
    required this.dynamicReason,
    required this.lastCompletedAt,
    required this.nextDueDate,
    required this.urgency,
    required this.logs,
    this.currentUsage = 0,
  });

  final MaintenanceTask task;
  final int effectiveIntervalDays;
  final String effectiveIntervalLabel;
  final String? dynamicReason;
  final DateTime? lastCompletedAt;
  final DateTime? nextDueDate;
  final TaskUrgency urgency;
  final List<MaintenanceLogEntry> logs;
  final double currentUsage;

  double? get usageProgress {
    final threshold = task.usageThreshold;
    if (threshold == null || threshold <= 0) return null;
    return (currentUsage / threshold).clamp(0.0, 1.0);
  }

  int? get daysUntilDue {
    if (nextDueDate == null) return null;
    final today = DateTime.now();
    final startOfToday = DateTime(today.year, today.month, today.day);
    final dueDay = DateTime(
      nextDueDate!.year,
      nextDueDate!.month,
      nextDueDate!.day,
    );
    return dueDay.difference(startOfToday).inDays;
  }
}
