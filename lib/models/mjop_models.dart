import 'maintenance_task.dart';

enum MjopLineItemSource {
  maintenanceTask,
  capitalItem,
}

/// Long-term capital expenditure item in the 10-year MJOP forecast.
///
/// Built-in default items use [yearsAfterDelivery] (0-based offset where 9 is
/// year 10 of home ownership), while user-created custom items typically set
/// an explicit calendar [targetYear].
class MjopCapitalItem {
  const MjopCapitalItem({
    required this.id,
    required this.title,
    required this.category,
    required this.estimatedCostEuro,
    this.targetYear,
    this.yearsAfterDelivery,
    this.recurrenceYears,
    this.notes,
    this.featureFlag,
    this.isCustom = false,
  });

  final String id;
  final String title;
  final MaintenanceCategory category;
  final double estimatedCostEuro;
  final int? targetYear;
  final int? yearsAfterDelivery;
  final int? recurrenceYears;
  final String? notes;
  final String? featureFlag;
  final bool isCustom;

  /// Resolves the initial calendar year for this capital item.
  int resolveStartYear(DateTime deliveryDate) {
    if (targetYear != null) return targetYear!;
    return deliveryDate.year + (yearsAfterDelivery ?? 0);
  }

  /// Returns all calendar years within [[horizonStartYear], [horizonEndYear]]
  /// in which this item occurs.
  List<int> occurrenceYearsInHorizon({
    required DateTime deliveryDate,
    required int horizonStartYear,
    required int horizonEndYear,
  }) {
    final firstYear = resolveStartYear(deliveryDate);
    final step = recurrenceYears;

    if (step == null || step <= 0) {
      if (firstYear >= horizonStartYear && firstYear <= horizonEndYear) {
        return [firstYear];
      }
      return const [];
    }

    final years = <int>[];
    var year = firstYear;
    while (year < horizonStartYear) {
      year += step;
    }
    while (year <= horizonEndYear) {
      years.add(year);
      year += step;
    }
    return years;
  }

  MjopCapitalItem copyWith({
    String? id,
    String? title,
    MaintenanceCategory? category,
    double? estimatedCostEuro,
    int? targetYear,
    bool clearTargetYear = false,
    int? yearsAfterDelivery,
    int? recurrenceYears,
    bool clearRecurrenceYears = false,
    String? notes,
    bool clearNotes = false,
    String? featureFlag,
    bool? isCustom,
  }) {
    return MjopCapitalItem(
      id: id ?? this.id,
      title: title ?? this.title,
      category: category ?? this.category,
      estimatedCostEuro: estimatedCostEuro ?? this.estimatedCostEuro,
      targetYear: clearTargetYear ? null : (targetYear ?? this.targetYear),
      yearsAfterDelivery: yearsAfterDelivery ?? this.yearsAfterDelivery,
      recurrenceYears: clearRecurrenceYears
          ? null
          : (recurrenceYears ?? this.recurrenceYears),
      notes: clearNotes ? null : (notes ?? this.notes),
      featureFlag: featureFlag ?? this.featureFlag,
      isCustom: isCustom ?? this.isCustom,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category.name,
        'estimatedCostEuro': estimatedCostEuro,
        'targetYear': targetYear,
        'yearsAfterDelivery': yearsAfterDelivery,
        'recurrenceYears': recurrenceYears,
        'notes': notes,
        'featureFlag': featureFlag,
        'isCustom': isCustom,
      };

  factory MjopCapitalItem.fromJson(Map<String, dynamic> json) {
    return MjopCapitalItem(
      id: json['id'] as String,
      title: json['title'] as String,
      category: MaintenanceCategory.values.firstWhere(
        (e) => e.name == json['category'],
        orElse: () => MaintenanceCategory.exterior,
      ),
      estimatedCostEuro: (json['estimatedCostEuro'] as num).toDouble(),
      targetYear: json['targetYear'] as int?,
      yearsAfterDelivery: json['yearsAfterDelivery'] as int?,
      recurrenceYears: json['recurrenceYears'] as int?,
      notes: json['notes'] as String?,
      featureFlag: json['featureFlag'] as String?,
      isCustom: json['isCustom'] as bool? ?? true,
    );
  }
}

/// One grouped line item inside a projected MJOP calendar year.
class MjopLineItem {
  const MjopLineItem({
    required this.id,
    required this.title,
    required this.category,
    required this.source,
    required this.occurrenceCount,
    required this.unitCostEuro,
    required this.totalCostEuro,
    this.subtitle,
    this.isOverridden = false,
    this.isCustomCapitalItem = false,
    this.defaultCostEuro,
  });

  final String id;
  final String title;
  final String? subtitle;
  final MaintenanceCategory category;
  final MjopLineItemSource source;
  final int occurrenceCount;
  final double unitCostEuro;
  final double totalCostEuro;
  final bool isOverridden;
  final bool isCustomCapitalItem;
  final double? defaultCostEuro;
}

/// Projected expenditures for a single calendar year in the 10-year MJOP.
class MjopYearProjection {
  const MjopYearProjection({
    required this.year,
    required this.items,
    required this.totalEuro,
    required this.totalByCategory,
  });

  final int year;
  final List<MjopLineItem> items;
  final double totalEuro;
  final Map<MaintenanceCategory, double> totalByCategory;
}

/// A single completed maintenance log entry with a recorded euro cost.
class SpendLogItem {
  const SpendLogItem({
    required this.taskId,
    required this.taskTitle,
    required this.component,
    required this.category,
    required this.log,
  });

  final String taskId;
  final String taskTitle;
  final String component;
  final MaintenanceCategory category;
  final MaintenanceLogEntry log;
}

/// Aggregated annual spend for one [MaintenanceCategory].
class CategorySpendSummary {
  const CategorySpendSummary({
    required this.category,
    required this.totalEuro,
    required this.entryCount,
    required this.share,
    required this.entries,
  });

  final MaintenanceCategory category;
  final double totalEuro;
  final int entryCount;
  final double share;
  final List<SpendLogItem> entries;
}

/// Complete budget and 10-year MJOP snapshot for the dashboard UI.
class BudgetOverview {
  const BudgetOverview({
    required this.selectedYear,
    required this.availableYears,
    required this.annualSpendTotalEuro,
    required this.spendByCategory,
    required this.yearLogItems,
    required this.tenYearProjection,
    required this.totalTenYearEuro,
    required this.recommendedMonthlySavingsEuro,
    required this.peakYear,
    required this.currentReserveEuro,
    required this.hasVveDisclaimer,
  });

  final int selectedYear;
  final List<int> availableYears;
  final double annualSpendTotalEuro;
  final List<CategorySpendSummary> spendByCategory;
  final List<SpendLogItem> yearLogItems;
  final List<MjopYearProjection> tenYearProjection;
  final double totalTenYearEuro;
  final double recommendedMonthlySavingsEuro;
  final MjopYearProjection? peakYear;
  final double? currentReserveEuro;
  final bool hasVveDisclaimer;
}
