import '../models/home_profile.dart';
import '../models/maintenance_task.dart';
import '../models/mjop_models.dart';

/// Pure calculation service for annual maintenance spend and 10-year MJOP
/// (Meerjarenonderhoudsplan) cost projections.
class MjopCalculator {
  const MjopCalculator();

  static const int horizonYears = 10;
  static const int horizonMonths = horizonYears * 12;

  BudgetOverview compute({
    required List<EvaluatedMaintenanceTask> evaluatedTasks,
    required List<MaintenanceTask> allKnownTasks,
    required Map<String, List<MaintenanceLogEntry>> logsByTaskId,
    required Map<String, double> taskCostOverrides,
    required List<MjopCapitalItem> capitalItems,
    required HomeProfile profile,
    required int selectedYear,
    double? currentReserveEuro,
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    final startYear = now.year;
    final endYear = startYear + horizonYears - 1;

    // -------------------------------------------------------------------------
    // 1. Annual spend aggregation from recorded maintenance logs
    // -------------------------------------------------------------------------
    final taskLookup = <String, MaintenanceTask>{
      for (final task in allKnownTasks) task.id: task,
      for (final evaluated in evaluatedTasks) evaluated.task.id: evaluated.task,
    };

    final yearSet = <int>{startYear, selectedYear};
    final selectedYearLogs = <SpendLogItem>[];

    for (final entry in logsByTaskId.entries) {
      final taskId = entry.key;
      final task = taskLookup[taskId];
      for (final log in entry.value) {
        final cost = log.costEuro;
        if (cost == null || cost <= 0) continue;

        final logYear = log.completedAt.year;
        yearSet.add(logYear);

        if (logYear == selectedYear) {
          selectedYearLogs.add(
            SpendLogItem(
              taskId: taskId,
              taskTitle: task?.title ?? 'Onderhoudstaak',
              component: task?.component ?? 'Algemeen',
              category: task?.category ?? MaintenanceCategory.exterior,
              log: log,
            ),
          );
        }
      }
    }

    selectedYearLogs.sort(
      (a, b) => b.log.completedAt.compareTo(a.log.completedAt),
    );

    final availableYears = yearSet.toList()..sort((a, b) => b.compareTo(a));
    final annualSpendTotal = selectedYearLogs.fold<double>(
      0.0,
      (sum, item) => sum + (item.log.costEuro ?? 0.0),
    );

    final logsByCategory = <MaintenanceCategory, List<SpendLogItem>>{};
    for (final item in selectedYearLogs) {
      logsByCategory.putIfAbsent(item.category, () => []).add(item);
    }

    final spendByCategory = <CategorySpendSummary>[];
    for (final entry in logsByCategory.entries) {
      final categoryTotal = entry.value.fold<double>(
        0.0,
        (sum, item) => sum + (item.log.costEuro ?? 0.0),
      );
      spendByCategory.add(
        CategorySpendSummary(
          category: entry.key,
          totalEuro: categoryTotal,
          entryCount: entry.value.length,
          share: annualSpendTotal > 0 ? categoryTotal / annualSpendTotal : 0.0,
          entries: List.unmodifiable(entry.value),
        ),
      );
    }
    spendByCategory.sort((a, b) {
      final costCmp = b.totalEuro.compareTo(a.totalEuro);
      if (costCmp != 0) return costCmp;
      return a.category.index.compareTo(b.category.index);
    });

    // -------------------------------------------------------------------------
    // 2. Ten-year MJOP projection across [startYear .. startYear + 9]
    // -------------------------------------------------------------------------
    final yearlyItems = <int, List<MjopLineItem>>{
      for (var y = startYear; y <= endYear; y++) y: <MjopLineItem>[],
    };

    // 2a. Recurring scheduled maintenance tasks (grouped per task per year)
    for (final evaluated in evaluatedTasks) {
      final intervalDays = evaluated.effectiveIntervalDays;
      final nextDue = evaluated.nextDueDate;
      if (intervalDays <= 0 || nextDue == null) continue;

      final task = evaluated.task;
      final hasOverride = taskCostOverrides.containsKey(task.id);
      final effectiveCost = hasOverride
          ? taskCostOverrides[task.id]!
          : (task.defaultEstimatedCostEuro ?? 0.0);
      if (effectiveCost <= 0) continue;

      // Clamp overdue tasks from prior years into the current year.
      var cursor = nextDue.year < startYear
          ? startOfToday
          : DateTime(nextDue.year, nextDue.month, nextDue.day);

      final countsByYear = <int, int>{};
      while (cursor.year <= endYear) {
        if (cursor.year >= startYear) {
          countsByYear[cursor.year] = (countsByYear[cursor.year] ?? 0) + 1;
        }
        cursor = cursor.add(Duration(days: intervalDays));
      }

      for (final countEntry in countsByYear.entries) {
        final year = countEntry.key;
        final count = countEntry.value;
        yearlyItems[year]!.add(
          MjopLineItem(
            id: task.id,
            title: task.title,
            subtitle: task.component,
            category: task.category,
            source: MjopLineItemSource.maintenanceTask,
            occurrenceCount: count,
            unitCostEuro: effectiveCost,
            totalCostEuro: effectiveCost * count,
            isOverridden: hasOverride,
            defaultCostEuro: task.defaultEstimatedCostEuro,
          ),
        );
      }
    }

    // 2b. Long-term MJOP capital reserve items (built-in defaults + custom)
    for (final item in capitalItems) {
      final hasOverride =
          !item.isCustom && taskCostOverrides.containsKey(item.id);
      final effectiveCost =
          hasOverride ? taskCostOverrides[item.id]! : item.estimatedCostEuro;
      if (effectiveCost <= 0) continue;

      final years = item.occurrenceYearsInHorizon(
        deliveryDate: profile.deliveryDate,
        horizonStartYear: startYear,
        horizonEndYear: endYear,
      );

      for (final year in years) {
        yearlyItems[year]!.add(
          MjopLineItem(
            id: item.id,
            title: item.title,
            subtitle: item.notes,
            category: item.category,
            source: MjopLineItemSource.capitalItem,
            occurrenceCount: 1,
            unitCostEuro: effectiveCost,
            totalCostEuro: effectiveCost,
            isOverridden: hasOverride,
            isCustomCapitalItem: item.isCustom,
            defaultCostEuro: item.isCustom ? null : item.estimatedCostEuro,
          ),
        );
      }
    }

    // Assemble yearly projection objects
    final projections = <MjopYearProjection>[];
    var totalTenYearEuro = 0.0;
    MjopYearProjection? peakYear;

    for (var y = startYear; y <= endYear; y++) {
      final items = yearlyItems[y]!
        ..sort((a, b) {
          final costCmp = b.totalCostEuro.compareTo(a.totalCostEuro);
          if (costCmp != 0) return costCmp;
          return a.title.compareTo(b.title);
        });

      var yearTotal = 0.0;
      final byCategory = <MaintenanceCategory, double>{};
      for (final line in items) {
        yearTotal += line.totalCostEuro;
        byCategory[line.category] =
            (byCategory[line.category] ?? 0.0) + line.totalCostEuro;
      }

      final projection = MjopYearProjection(
        year: y,
        items: List.unmodifiable(items),
        totalEuro: yearTotal,
        totalByCategory: Map.unmodifiable(byCategory),
      );
      projections.add(projection);
      totalTenYearEuro += yearTotal;

      if (yearTotal > 0 &&
          (peakYear == null || yearTotal > peakYear.totalEuro)) {
        peakYear = projection;
      }
    }

    final recommendedMonthly = totalTenYearEuro <= 0
        ? 0.0
        : (totalTenYearEuro / horizonMonths).ceilToDouble();

    return BudgetOverview(
      selectedYear: selectedYear,
      availableYears: List.unmodifiable(availableYears),
      annualSpendTotalEuro: annualSpendTotal,
      spendByCategory: List.unmodifiable(spendByCategory),
      yearLogItems: List.unmodifiable(selectedYearLogs),
      tenYearProjection: List.unmodifiable(projections),
      totalTenYearEuro: totalTenYearEuro,
      recommendedMonthlySavingsEuro: recommendedMonthly,
      peakYear: peakYear,
      currentReserveEuro: currentReserveEuro,
      hasVveDisclaimer: profile.hasVve,
    );
  }
}
