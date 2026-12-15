import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum DefectStatus {
  open('Open', Icons.error_outline_rounded, AppTheme.statusOverdue),
  reportedToHeijmans(
    'Gemeld bij Heijmans',
    Icons.send_outlined,
    AppTheme.statusSoon,
  ),
  scheduled(
    'Ingepland',
    Icons.event_available_outlined,
    AppTheme.forestPrimary,
  ),
  resolved(
    'Opgelost',
    Icons.check_circle_outline_rounded,
    AppTheme.statusOk,
  );

  const DefectStatus(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;

  bool get isResolved => this == DefectStatus.resolved;
  bool get isOpen => !isResolved;
}

const List<String> defaultDefectRoomPresets = [
  'Woonkamer',
  'Keuken',
  'Hal & Trap',
  'Toilet',
  'Badkamer',
  'Slaapkamer',
  'Zolder / Techniekruimte',
  'Berging / Garage',
  'Buitenzijde / Tuin',
  'Algemeen',
];

class DeliveryDefect {
  const DeliveryDefect({
    required this.id,
    required this.title,
    required this.room,
    this.description = '',
    this.status = DefectStatus.open,
    required this.createdAt,
    required this.updatedAt,
    this.resolvedAt,
    this.heijmansReference,
    this.scheduledDate,
    this.photoRelativePaths = const [],
  });

  final String id;
  final String title;
  final String room;
  final String description;
  final DefectStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? resolvedAt;
  final String? heijmansReference;
  final DateTime? scheduledDate;
  final List<String> photoRelativePaths;

  bool get isOpen => status.isOpen;
  bool get isResolved => status.isResolved;

  DeliveryDefect copyWith({
    String? id,
    String? title,
    String? room,
    String? description,
    DefectStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
    DateTime? resolvedAt,
    bool clearResolvedAt = false,
    String? heijmansReference,
    bool clearHeijmansReference = false,
    DateTime? scheduledDate,
    bool clearScheduledDate = false,
    List<String>? photoRelativePaths,
  }) {
    return DeliveryDefect(
      id: id ?? this.id,
      title: title ?? this.title,
      room: room ?? this.room,
      description: description ?? this.description,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      resolvedAt: clearResolvedAt ? null : (resolvedAt ?? this.resolvedAt),
      heijmansReference: clearHeijmansReference
          ? null
          : (heijmansReference ?? this.heijmansReference),
      scheduledDate: clearScheduledDate
          ? null
          : (scheduledDate ?? this.scheduledDate),
      photoRelativePaths: photoRelativePaths != null
          ? List.unmodifiable(photoRelativePaths)
          : this.photoRelativePaths,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'room': room,
        'description': description,
        'status': status.name,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        if (resolvedAt != null) 'resolvedAt': resolvedAt!.toIso8601String(),
        if (heijmansReference != null) 'heijmansReference': heijmansReference,
        if (scheduledDate != null)
          'scheduledDate': scheduledDate!.toIso8601String(),
        'photoRelativePaths': photoRelativePaths,
      };

  factory DeliveryDefect.fromJson(Map<String, dynamic> json) {
    final now = DateTime.now();
    final createdAt =
        DateTime.tryParse(json['createdAt'] as String? ?? '') ?? now;
    final updatedAt =
        DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? createdAt;
    final rawRoom = (json['room'] as String?)?.trim() ?? '';
    final rawRef = (json['heijmansReference'] as String?)?.trim();

    return DeliveryDefect(
      id: (json['id'] as String?)?.trim().isNotEmpty == true
          ? (json['id'] as String).trim()
          : 'defect_${createdAt.microsecondsSinceEpoch}',
      title: (json['title'] as String?)?.trim() ?? '',
      room: rawRoom.isEmpty ? 'Algemeen' : rawRoom,
      description: (json['description'] as String?) ?? '',
      status: DefectStatus.values.firstWhere(
        (e) => e.name == json['status'],
        orElse: () => DefectStatus.open,
      ),
      createdAt: createdAt,
      updatedAt: updatedAt,
      resolvedAt: json['resolvedAt'] is String
          ? DateTime.tryParse(json['resolvedAt'] as String)
          : null,
      heijmansReference: (rawRef != null && rawRef.isNotEmpty) ? rawRef : null,
      scheduledDate: json['scheduledDate'] is String
          ? DateTime.tryParse(json['scheduledDate'] as String)
          : null,
      photoRelativePaths: List.unmodifiable(
        ((json['photoRelativePaths'] as List<dynamic>?) ?? const [])
            .whereType<String>()
            .where((path) => path.trim().isNotEmpty),
      ),
    );
  }
}

enum AftercareMilestoneStatus {
  upcoming('Gepland', AppTheme.forestPrimary),
  approaching('Binnenkort', AppTheme.statusSoon),
  passed('Verstreken', AppTheme.inkMuted);

  const AftercareMilestoneStatus(this.label, this.color);

  final String label;
  final Color color;
}

class AftercareMilestone {
  const AftercareMilestone({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.targetDate,
    required this.status,
    required this.legalHint,
    required this.daysRemaining,
    this.isEarlyAftercare = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final DateTime targetDate;
  final AftercareMilestoneStatus status;
  final String legalHint;
  final int daysRemaining;
  final bool isEarlyAftercare;

  bool get isApproaching => status == AftercareMilestoneStatus.approaching;
  bool get isPassed => status == AftercareMilestoneStatus.passed;
}

/// Adds [months] to [date] while clamping the day to the last valid day of the
/// target calendar month (avoiding overflow such as Jan 31 + 3 months -> May 1).
DateTime addCalendarMonths(DateTime date, int months) {
  final zeroBasedMonth = (date.month - 1) + months;
  final targetYear = date.year + (zeroBasedMonth ~/ 12);
  final targetMonth = (zeroBasedMonth % 12) + 1;
  final lastDayOfTargetMonth = DateTime(targetYear, targetMonth + 1, 0).day;
  final clampedDay = date.day > lastDayOfTargetMonth
      ? lastDayOfTargetMonth
      : date.day;
  return DateTime(targetYear, targetMonth, clampedDay);
}

DateTime addCalendarYears(DateTime date, int years) =>
    addCalendarMonths(date, years * 12);

/// Computes legal and Woningborg aftercare milestones anchored to [deliveryDate].
List<AftercareMilestone> computeAftercareMilestones(
  DateTime deliveryDate, {
  DateTime? referenceDate,
  int warningWindowDays = 21,
}) {
  final now = referenceDate ?? DateTime.now();
  final todayUtc = DateTime.utc(now.year, now.month, now.day);
  final deliveryDay = DateTime(
    deliveryDate.year,
    deliveryDate.month,
    deliveryDate.day,
  );

  AftercareMilestone build({
    required String id,
    required String title,
    required String subtitle,
    required DateTime targetDate,
    required String legalHint,
    bool isEarlyAftercare = false,
  }) {
    final targetUtc = DateTime.utc(
      targetDate.year,
      targetDate.month,
      targetDate.day,
    );
    final daysRemaining = targetUtc.difference(todayUtc).inDays;
    final AftercareMilestoneStatus status;
    if (daysRemaining < 0) {
      status = AftercareMilestoneStatus.passed;
    } else if (daysRemaining <= warningWindowDays) {
      status = AftercareMilestoneStatus.approaching;
    } else {
      status = AftercareMilestoneStatus.upcoming;
    }
    return AftercareMilestone(
      id: id,
      title: title,
      subtitle: subtitle,
      targetDate: targetDate,
      status: status,
      legalHint: legalHint,
      daysRemaining: daysRemaining,
      isEarlyAftercare: isEarlyAftercare,
    );
  }

  return [
    build(
      id: 'milestone_3m_5pct',
      title: '3 maanden: Onderhoudstermijn & 5%-regeling',
      subtitle: 'Notaris geeft het 5%-depot vrij tenzij je tijdig meldt.',
      targetDate: addCalendarMonths(deliveryDay, 3),
      legalHint:
          'Controleer openstaande opleverpunten vóór deze datum. Blijven gebreken onopgelost? Informeer de notaris schriftelijk (opschortingsrecht) en raadpleeg je koop-/aannemingsovereenkomst.',
      isEarlyAftercare: true,
    ),
    build(
      id: 'milestone_6m_settling',
      title: '6 maanden: Zettingscontrole (krimpscheuren & kitnaden)',
      subtitle: 'Einde bouwstof-fase en eerste droging van de woning.',
      targetDate: addCalendarMonths(deliveryDay, 6),
      legalHint:
          'Loop wanden, plafonds, trappen en kitnaden in badkamer en keuken na op zettings- en krimpscheuren. Meld afwijkende gebreken tijdig bij Heijmans Nazorg (zie je koop-/aannemingsovereenkomst).',
      isEarlyAftercare: true,
    ),
    build(
      id: 'milestone_6y_woningborg',
      title: '6 jaar: Woningborg algemene garantie',
      subtitle: 'Algemene bouwtechnische garantie op de woning.',
      targetDate: addCalendarYears(deliveryDay, 6),
      legalHint:
          'Woningborg kent doorgaans een algemene garantietermijn van 6 jaar na oplevering (met kortere termijnen voor specifieke onderdelen). Informatieve herinnering — raadpleeg je Woningborg-certificaat.',
    ),
    build(
      id: 'milestone_10y_woningborg',
      title: '10 jaar: Woningborg ernstige constructieve gebreken',
      subtitle: 'Garantie bij ernstige gebreken aan de hoofddraagconstructie.',
      targetDate: addCalendarYears(deliveryDay, 10),
      legalHint:
          'Voor ernstige gebreken die de hechtheid van de constructie aantasten geldt doorgaans een Woningborg-termijn van 10 jaar. Informatieve herinnering — zie je koop-/aannemingsovereenkomst en Woningborg-regeling.',
    ),
  ];
}
