import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../data/default_maintenance_tasks.dart';
import '../data/default_mjop_items.dart';
import '../models/maintenance_task.dart';
import '../models/mjop_models.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/task_detail_sheet.dart';

final NumberFormat _nlCentsFormat = NumberFormat('#,##0.00', 'nl_NL');
final NumberFormat _nlWholeFormat = NumberFormat('#,##0', 'nl_NL');

String formatEuroCents(double value) => '€ ${_nlCentsFormat.format(value)}';

String formatEuroWhole(double value) =>
    '€ ${_nlWholeFormat.format(value.round())}';

String _formatCompactEuro(double value) {
  if (value <= 0) return '€0';
  if (value >= 1000) {
    final k = value / 1000;
    final formatted = k >= 10
        ? k.toStringAsFixed(0)
        : k.toStringAsFixed(1).replaceAll('.', ',');
    return '€${formatted}k';
  }
  return '€${value.round()}';
}

class BudgetMjopScreen extends StatefulWidget {
  const BudgetMjopScreen({
    super.key,
    required this.controller,
    this.initialTabIndex = 0,
  });

  final HomeController controller;
  final int initialTabIndex;

  @override
  State<BudgetMjopScreen> createState() => _BudgetMjopScreenState();
}

class _BudgetMjopScreenState extends State<BudgetMjopScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late int _selectedYear;
  int? _selectedMjopYear;

  @override
  void initState() {
    super.initState();
    _selectedYear = DateTime.now().year;
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    )..addListener(_onTabChanged);
  }

  void _onTabChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_onTabChanged)
      ..dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final overview = widget.controller.computeBudgetOverview(_selectedYear);
        final isMjopTab = _tabController.index == 1;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Budget & MJOP'),
            bottom: TabBar(
              controller: _tabController,
              labelColor: AppTheme.forestPrimary,
              unselectedLabelColor: AppTheme.inkMuted,
              indicatorColor: AppTheme.forestPrimary,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
              tabs: const [
                Tab(text: 'Uitgaven'),
                Tab(text: 'Meerjarenplan (MJOP)'),
              ],
            ),
          ),
          floatingActionButton: isMjopTab
              ? FloatingActionButton.extended(
                  onPressed: () => _showCapitalItemSheet(context),
                  backgroundColor: AppTheme.forestPrimary,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('MJOP-post toevoegen'),
                )
              : null,
          body: TabBarView(
            controller: _tabController,
            children: [
              _SpendTab(
                controller: widget.controller,
                overview: overview,
                selectedYear: _selectedYear,
                onSelectYear: (year) => setState(() => _selectedYear = year),
              ),
              _MjopTab(
                controller: widget.controller,
                overview: overview,
                selectedMjopYear: _selectedMjopYear,
                onSelectMjopYear: (year) =>
                    setState(() => _selectedMjopYear = year),
                onEditReserve: () => _showReserveSheet(
                  context,
                  currentReserve: overview.currentReserveEuro,
                ),
                onTapLineItem: (line) => _handleLineItemTap(context, line),
              ),
            ],
          ),
        );
      },
    );
  }

  void _handleLineItemTap(BuildContext context, MjopLineItem line) {
    if (line.isCustomCapitalItem) {
      MjopCapitalItem? existing;
      for (final item in widget.controller.customMjopItems) {
        if (item.id == line.id) {
          existing = item;
          break;
        }
      }
      if (existing != null) {
        _showCapitalItemSheet(context, existing: existing);
        return;
      }
    }
    _showCostOverrideSheet(context, line: line);
  }

  Future<void> _showReserveSheet(
    BuildContext context, {
    double? currentReserve,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.warmCanvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _ReserveFormSheet(
        controller: widget.controller,
        currentReserve: currentReserve,
      ),
    );
  }

  Future<void> _showCostOverrideSheet(
    BuildContext context, {
    required MjopLineItem line,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.warmCanvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _CostOverrideFormSheet(
        controller: widget.controller,
        line: line,
      ),
    );
  }

  Future<void> _showCapitalItemSheet(
    BuildContext context, {
    MjopCapitalItem? existing,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.warmCanvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => _CapitalItemFormSheet(
        controller: widget.controller,
        existing: existing,
      ),
    );
  }
}

class _SpendTab extends StatelessWidget {
  const _SpendTab({
    required this.controller,
    required this.overview,
    required this.selectedYear,
    required this.onSelectYear,
  });

  final HomeController controller;
  final BudgetOverview overview;
  final int selectedYear;
  final ValueChanged<int> onSelectYear;

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM yyyy', 'nl_NL');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // Year switcher chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: overview.availableYears
                .map(
                  (year) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text('$year'),
                      selected: year == selectedYear,
                      showCheckmark: false,
                      selectedColor: AppTheme.forestPrimary.withValues(
                        alpha: 0.16,
                      ),
                      labelStyle: TextStyle(
                        fontWeight: year == selectedYear
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: year == selectedYear
                            ? AppTheme.forestPrimary
                            : AppTheme.inkDark,
                      ),
                      onSelected: (_) => onSelectYear(year),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
        const SizedBox(height: 12),

        // Annual spend total hero card
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppTheme.forestPrimary, Color(0xFF2B665B)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(22),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Uitgaven in $selectedYear',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                formatEuroCents(overview.annualSpendTotalEuro),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                overview.yearLogItems.isEmpty
                    ? 'Nog geen onderhoudskosten geregistreerd'
                    : '${overview.yearLogItems.length} ${overview.yearLogItems.length == 1 ? 'geregistreerde uitgave' : 'geregistreerde uitgaven'} over ${overview.spendByCategory.length} ${overview.spendByCategory.length == 1 ? 'categorie' : 'categorieën'}',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.84),
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),

        if (overview.yearLogItems.isEmpty) ...[
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.forestPrimary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.receipt_long_outlined,
                      color: AppTheme.forestPrimary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Geen uitgaven vastgelegd in $selectedYear',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                            color: AppTheme.inkDark,
                          ),
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Vul bij het voltooien van een onderhoudstaak de kosten in euro\'s in. Alle geregistreerde bedragen verschijnen hier automatisch per jaar en categorie.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppTheme.inkMuted,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ] else ...[
          const SizedBox(height: 22),
          const Text(
            'Verdeling per categorie',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkDark,
            ),
          ),
          const SizedBox(height: 10),
          ...overview.spendByCategory.map(
            (summary) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _CategorySpendCard(
                summary: summary,
                dateFmt: dateFmt,
                onTapEntry: (entry) {
                  if (controller.findTaskById(entry.taskId) != null) {
                    showTaskDetailSheet(
                      context,
                      controller: controller,
                      taskId: entry.taskId,
                    );
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Alle geregistreerde posten',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkDark,
            ),
          ),
          const SizedBox(height: 10),
          ...overview.yearLogItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Card(
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  onTap: controller.findTaskById(item.taskId) != null
                      ? () => showTaskDetailSheet(
                          context,
                          controller: controller,
                          taskId: item.taskId,
                        )
                      : null,
                  leading: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: item.category.color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      item.category.icon,
                      color: item.category.color,
                      size: 20,
                    ),
                  ),
                  title: Text(
                    item.taskTitle,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    '${item.component} • ${dateFmt.format(item.log.completedAt)} • ${item.log.performedBy}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.inkMuted,
                    ),
                  ),
                  trailing: Text(
                    formatEuroCents(item.log.costEuro ?? 0),
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                      color: AppTheme.inkDark,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _CategorySpendCard extends StatelessWidget {
  const _CategorySpendCard({
    required this.summary,
    required this.dateFmt,
    required this.onTapEntry,
  });

  final CategorySpendSummary summary;
  final DateFormat dateFmt;
  final ValueChanged<SpendLogItem> onTapEntry;

  @override
  Widget build(BuildContext context) {
    final pct = (summary.share * 100).round();

    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: summary.category.color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            summary.category.icon,
            color: summary.category.color,
            size: 20,
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                summary.category.label,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                ),
              ),
            ),
            Text(
              formatEuroCents(summary.totalEuro),
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 14.5,
                color: AppTheme.inkDark,
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  return ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: Stack(
                      children: [
                        Container(
                          height: 7,
                          width: constraints.maxWidth,
                          color: AppTheme.inkDark.withValues(alpha: 0.08),
                        ),
                        Container(
                          height: 7,
                          width:
                              constraints.maxWidth *
                              summary.share.clamp(0.0, 1.0),
                          decoration: BoxDecoration(
                            color: summary.category.color,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 4),
              Text(
                '$pct% van jaaruitgaven • ${summary.entryCount} ${summary.entryCount == 1 ? 'post' : 'posten'}',
                style: const TextStyle(
                  fontSize: 11.5,
                  color: AppTheme.inkMuted,
                ),
              ),
            ],
          ),
        ),
        children: [
          const Divider(height: 12),
          ...summary.entries.map(
            (entry) => InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => onTapEntry(entry),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            entry.taskTitle,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5,
                            ),
                          ),
                          Text(
                            '${dateFmt.format(entry.log.completedAt)} • ${entry.log.performedBy}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      formatEuroCents(entry.log.costEuro ?? 0),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MjopTab extends StatelessWidget {
  const _MjopTab({
    required this.controller,
    required this.overview,
    required this.selectedMjopYear,
    required this.onSelectMjopYear,
    required this.onEditReserve,
    required this.onTapLineItem,
  });

  final HomeController controller;
  final BudgetOverview overview;
  final int? selectedMjopYear;
  final ValueChanged<int?> onSelectMjopYear;
  final VoidCallback onEditReserve;
  final ValueChanged<MjopLineItem> onTapLineItem;

  @override
  Widget build(BuildContext context) {
    final projections = overview.tenYearProjection;
    final visibleYears = selectedMjopYear != null
        ? projections.where((y) => y.year == selectedMjopYear).toList()
        : projections.where((y) => y.items.isNotEmpty).toList();

    final hasCustomizations =
        controller.taskCostOverrides.isNotEmpty ||
        controller.disabledDefaultMjopItemIds.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
      children: [
        if (overview.hasVveDisclaimer) ...[
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: AppTheme.sageSecondary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppTheme.sageSecondary.withValues(alpha: 0.3),
              ),
            ),
            child: const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  color: AppTheme.forestPrimary,
                  size: 20,
                ),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'VvE actief: dit overzicht is een persoonlijke richtlijn en vervangt geen officieel gecertificeerd VvE-MJOP.',
                    style: TextStyle(fontSize: 12.5, color: AppTheme.inkDark),
                  ),
                ),
              ],
            ),
          ),
        ],

        // Onderhoudsspaarpot hero card
        _SavingsHeroCard(
          overview: overview,
          onEditReserve: onEditReserve,
        ),

        const SizedBox(height: 18),

        // 10-year interactive vertical bar chart
        _TenYearBarChartCard(
          projections: projections,
          peakYear: overview.peakYear?.year,
          selectedYear: selectedMjopYear,
          onSelectYear: (year) {
            if (selectedMjopYear == year) {
              onSelectMjopYear(null);
            } else {
              onSelectMjopYear(year);
            }
          },
        ),

        const SizedBox(height: 20),

        // Breakdown header
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              selectedMjopYear != null
                  ? 'Onderhoudsposten $selectedMjopYear'
                  : 'Geplande posten (komende 10 jaar)',
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppTheme.inkDark,
              ),
            ),
            if (selectedMjopYear != null)
              TextButton(
                onPressed: () => onSelectMjopYear(null),
                child: const Text('Alle jaren'),
              ),
          ],
        ),
        const Text(
          'Tik op een post om de richtprijs aan te passen of te bewerken.',
          style: TextStyle(fontSize: 12.5, color: AppTheme.inkMuted),
        ),
        const SizedBox(height: 10),

        if (visibleYears.isEmpty ||
            (selectedMjopYear != null && visibleYears.first.items.isEmpty))
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Text(
                selectedMjopYear != null
                    ? 'Geen verwachte onderhouds- of vervangingskosten in $selectedMjopYear.'
                    : 'Er zijn geen onderhoudsposten met geschatte kosten in de komende 10 jaar.',
                style: const TextStyle(color: AppTheme.inkMuted, fontSize: 13.5),
              ),
            ),
          )
        else
          ...visibleYears.map(
            (yearProj) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: _MjopYearCard(
                projection: yearProj,
                isPeakYear: overview.peakYear?.year == yearProj.year,
                onTapLineItem: onTapLineItem,
              ),
            ),
          ),

        if (hasCustomizations) ...[
          const SizedBox(height: 8),
          _CustomizationsSummaryCard(controller: controller),
        ],
      ],
    );
  }
}

class _SavingsHeroCard extends StatelessWidget {
  const _SavingsHeroCard({
    required this.overview,
    required this.onEditReserve,
  });

  final BudgetOverview overview;
  final VoidCallback onEditReserve;

  @override
  Widget build(BuildContext context) {
    final peak = overview.peakYear;
    final reserve = overview.currentReserveEuro;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.forestPrimary, Color(0xFF2B665B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.savings_outlined, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(
                'Onderhoudsspaarpot (aanbevolen)',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.88),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${formatEuroWhole(overview.recommendedMonthlySavingsEuro)} / maand',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '10-jaarstotaal gedeeld door 120 maanden (op hele euro\'s naar boven afgerond)',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.78),
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '10-jaarstotaal',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.82),
                          fontSize: 11.5,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatEuroWhole(overview.totalTenYearEuro),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: peak != null
                        ? AppTheme.terracottaAccent.withValues(alpha: 0.88)
                        : Colors.white.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        peak != null ? 'Piekjaar ${peak.year}' : 'Piekjaar',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.9),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        peak != null ? formatEuroWhole(peak.totalEuro) : '€ 0',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onEditReserve,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reserve != null
                              ? 'Huidige spaarpot: ${formatEuroWhole(reserve)}'
                              : 'Huidige spaarpot nog niet ingevuld',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (reserve != null && overview.totalTenYearEuro > 0)
                          Text(
                            'Dekt ${((reserve / overview.totalTenYearEuro) * 100).clamp(0, 100).round()}% van het 10-jaarstotaal',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.8),
                              fontSize: 11.5,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Text(
                    reserve != null ? 'Wijzigen' : 'Invullen',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TenYearBarChartCard extends StatelessWidget {
  const _TenYearBarChartCard({
    required this.projections,
    required this.peakYear,
    required this.selectedYear,
    required this.onSelectYear,
  });

  final List<MjopYearProjection> projections;
  final int? peakYear;
  final int? selectedYear;
  final ValueChanged<int> onSelectYear;

  @override
  Widget build(BuildContext context) {
    final maxEuro = projections.fold<double>(
      0,
      (maxVal, p) => p.totalEuro > maxVal ? p.totalEuro : maxVal,
    );
    final firstYear = projections.isNotEmpty ? projections.first.year : 0;
    final lastYear = projections.isNotEmpty ? projections.last.year : 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '10-jaars prognose ($firstYear – $lastYear)',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                    color: AppTheme.inkDark,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.terracottaAccent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: const Text(
                    'Richtprijzen',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.terracottaAccent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            const Text(
              'Tik op een jaarkolom om de bijbehorende posten te bekijken.',
              style: TextStyle(fontSize: 12, color: AppTheme.inkMuted),
            ),
            const SizedBox(height: 16),
            LayoutBuilder(
              builder: (context, constraints) {
                const minColumnWidth = 44.0;
                final chartWidth = (projections.length * minColumnWidth) >
                        constraints.maxWidth
                    ? projections.length * minColumnWidth
                    : constraints.maxWidth;

                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: SizedBox(
                    width: chartWidth,
                    height: 164,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: projections.map((proj) {
                        final isSelected = selectedYear == proj.year;
                        final isPeak = peakYear == proj.year && maxEuro > 0;
                        final ratio = maxEuro > 0
                            ? (proj.totalEuro / maxEuro).clamp(0.0, 1.0)
                            : 0.0;
                        final barHeight = proj.totalEuro > 0
                            ? (ratio * 100).clamp(8.0, 100.0)
                            : 4.0;

                        final barColor = isSelected
                            ? AppTheme.forestPrimary
                            : isPeak
                            ? AppTheme.terracottaAccent
                            : proj.totalEuro > 0
                            ? AppTheme.sageSecondary.withValues(alpha: 0.72)
                            : AppTheme.inkDark.withValues(alpha: 0.1);

                        return Expanded(
                          child: InkWell(
                            key: ValueKey('mjop_bar_${proj.year}'),
                            borderRadius: BorderRadius.circular(10),
                            onTap: () => onSelectYear(proj.year),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                                vertical: 4,
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  Text(
                                    _formatCompactEuro(proj.totalEuro),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: isSelected || isPeak
                                          ? FontWeight.w800
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? AppTheme.forestPrimary
                                          : isPeak
                                          ? AppTheme.terracottaAccent
                                          : AppTheme.inkMuted,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 220),
                                    height: barHeight,
                                    width: double.infinity,
                                    decoration: BoxDecoration(
                                      color: barColor,
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(8),
                                        bottom: Radius.circular(4),
                                      ),
                                      border: isSelected
                                          ? Border.all(
                                              color: AppTheme.inkDark,
                                              width: 1.4,
                                            )
                                          : null,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    '${proj.year}'.substring(2),
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: isSelected
                                          ? FontWeight.w800
                                          : FontWeight.w600,
                                      color: isSelected
                                          ? AppTheme.forestPrimary
                                          : AppTheme.inkDark,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MjopYearCard extends StatelessWidget {
  const _MjopYearCard({
    required this.projection,
    required this.isPeakYear,
    required this.onTapLineItem,
  });

  final MjopYearProjection projection;
  final bool isPeakYear;
  final ValueChanged<MjopLineItem> onTapLineItem;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: isPeakYear
                ? AppTheme.terracottaAccent.withValues(alpha: 0.1)
                : AppTheme.warmCanvas.withValues(alpha: 0.7),
            child: Row(
              children: [
                Text(
                  '${projection.year}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppTheme.inkDark,
                  ),
                ),
                if (isPeakYear) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.terracottaAccent,
                      borderRadius: BorderRadius.circular(99),
                    ),
                    child: const Text(
                      'Piekjaar',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  formatEuroWhole(projection.totalEuro),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                    color: AppTheme.inkDark,
                  ),
                ),
              ],
            ),
          ),
          for (var i = 0; i < projection.items.length; i++) ...[
            if (i > 0)
              Divider(
                height: 1,
                indent: 68,
                color: AppTheme.inkDark.withValues(alpha: 0.06),
              ),
            _MjopLineRow(
              line: projection.items[i],
              onTap: () => onTapLineItem(projection.items[i]),
            ),
          ],
        ],
      ),
    );
  }
}

class _MjopLineRow extends StatelessWidget {
  const _MjopLineRow({required this.line, required this.onTap});

  final MjopLineItem line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final detailText = line.occurrenceCount > 1
        ? '${line.occurrenceCount}× ${formatEuroWhole(line.unitCostEuro)} • ${line.category.label}'
        : line.subtitle != null && line.subtitle!.isNotEmpty
        ? '${line.category.label} • ${line.subtitle}'
        : line.category.label;

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: line.category.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(
                line.category.icon,
                color: line.category.color,
                size: 19,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          line.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppTheme.inkDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    detailText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.inkMuted,
                    ),
                  ),
                  if (line.isOverridden || line.isCustomCapitalItem) ...[
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color:
                            (line.isCustomCapitalItem
                                    ? AppTheme.terracottaAccent
                                    : AppTheme.forestPrimary)
                                .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        line.isCustomCapitalItem
                            ? 'Eigen MJOP-post'
                            : 'Aangepaste richtprijs',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: line.isCustomCapitalItem
                              ? AppTheme.terracottaAccent
                              : AppTheme.forestPrimary,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  formatEuroWhole(line.totalCostEuro),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    color: AppTheme.inkDark,
                  ),
                ),
                const SizedBox(height: 2),
                const Icon(
                  Icons.edit_outlined,
                  size: 14,
                  color: AppTheme.inkMuted,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomizationsSummaryCard extends StatelessWidget {
  const _CustomizationsSummaryCard({required this.controller});

  final HomeController controller;

  String _titleForId(String id) {
    for (final task in [...defaultMaintenanceTasks, ...controller.customTasks]) {
      if (task.id == id) return task.title;
    }
    for (final item in defaultMjopCapitalItems) {
      if (item.id == id) return item.title;
    }
    return id;
  }

  @override
  Widget build(BuildContext context) {
    final overrides = controller.taskCostOverrides.entries.toList();
    final disabled = controller.disabledDefaultMjopItemIds.toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Aangepaste & uitgeschakelde posten',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14.5,
                color: AppTheme.inkDark,
              ),
            ),
            const SizedBox(height: 8),
            ...overrides.map(
              (entry) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_titleForId(entry.key)} (${formatEuroWhole(entry.value)})',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.inkDark,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          controller.setTaskCostOverride(entry.key, null),
                      child: const Text('Herstel'),
                    ),
                  ],
                ),
              ),
            ),
            ...disabled.map(
              (id) => Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${_titleForId(id)} (uitgeschakeld)',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          controller.setDefaultMjopItemEnabled(id, true),
                      child: const Text('Inschakelen'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CapitalItemFormSheet extends StatefulWidget {
  const _CapitalItemFormSheet({required this.controller, this.existing});

  final HomeController controller;
  final MjopCapitalItem? existing;

  @override
  State<_CapitalItemFormSheet> createState() => _CapitalItemFormSheetState();
}

class _CapitalItemFormSheetState extends State<_CapitalItemFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _costController;
  late final TextEditingController _notesController;

  late MaintenanceCategory _category;
  late int _targetYear;
  int? _recurrenceYears;

  @override
  void initState() {
    super.initState();
    final currentYear = DateTime.now().year;
    final existing = widget.existing;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _costController = TextEditingController(
      text: existing != null
          ? (existing.estimatedCostEuro ==
                    existing.estimatedCostEuro.roundToDouble()
                ? existing.estimatedCostEuro.round().toString()
                : existing.estimatedCostEuro
                      .toStringAsFixed(2)
                      .replaceAll('.', ','))
          : '',
    );
    _notesController = TextEditingController(text: existing?.notes ?? '');
    _category = existing?.category ?? MaintenanceCategory.exterior;
    _targetYear = existing?.targetYear ?? (currentYear + 5);
    _recurrenceYears = existing?.recurrenceYears;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _costController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final currentYear = DateTime.now().year;
    final yearOptions = <int>{
      for (var i = 0; i < 15; i++) currentYear + i,
      _targetYear,
    }.toList()..sort();

    final isEditing = widget.existing != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _SheetHandle(),
              const SizedBox(height: 16),
              Text(
                isEditing ? 'MJOP-post bewerken' : 'Eigen MJOP-post toevoegen',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Omschrijving (bijv. Schutting vernieuwen)',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Vul een omschrijving in'
                    : null,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<MaintenanceCategory>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Categorie'),
                items: MaintenanceCategory.values
                    .map(
                      (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _costController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Geschatte kosten in €',
                  prefixText: '€ ',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) {
                    return 'Vul geschatte kosten in';
                  }
                  final parsed = double.tryParse(
                    v.trim().replaceAll(',', '.'),
                  );
                  if (parsed == null || parsed <= 0) {
                    return 'Vul een bedrag groter dan € 0 in';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _targetYear,
                      decoration: const InputDecoration(labelText: 'Doeljaar'),
                      items: yearOptions.map((y) {
                        final rel = y - currentYear + 1;
                        final label = rel >= 1 && rel <= 10
                            ? '$y (jaar $rel)'
                            : '$y';
                        return DropdownMenuItem(value: y, child: Text(label));
                      }).toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _targetYear = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<int?>(
                      initialValue: _recurrenceYears,
                      decoration: const InputDecoration(labelText: 'Herhaling'),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('Eenmalig')),
                        DropdownMenuItem(value: 2, child: Text('Elke 2 jaar')),
                        DropdownMenuItem(value: 3, child: Text('Elke 3 jaar')),
                        DropdownMenuItem(value: 5, child: Text('Elke 5 jaar')),
                        DropdownMenuItem(value: 6, child: Text('Elke 6 jaar')),
                        DropdownMenuItem(
                          value: 10,
                          child: Text('Elke 10 jaar'),
                        ),
                        DropdownMenuItem(
                          value: 15,
                          child: Text('Elke 15 jaar'),
                        ),
                      ],
                      onChanged: (v) => setState(() => _recurrenceYears = v),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notitie (optioneel)',
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  if (isEditing) ...[
                    Expanded(
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.statusOverdue,
                          side: const BorderSide(color: AppTheme.statusOverdue),
                        ),
                        onPressed: () async {
                          await widget.controller.deleteCustomMjopItem(
                            widget.existing!.id,
                          );
                          if (context.mounted) Navigator.of(context).pop();
                        },
                        child: const Text('Verwijderen'),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      onPressed: () async {
                        if (!_formKey.currentState!.validate()) return;
                        final parsedCost = double.parse(
                          _costController.text.trim().replaceAll(',', '.'),
                        );
                        final notes = _notesController.text.trim().isEmpty
                            ? null
                            : _notesController.text.trim();

                        if (isEditing) {
                          final updated = widget.existing!.copyWith(
                            title: _titleController.text.trim(),
                            category: _category,
                            estimatedCostEuro: parsedCost,
                            targetYear: _targetYear,
                            recurrenceYears: _recurrenceYears,
                            clearRecurrenceYears: _recurrenceYears == null,
                            notes: notes,
                            clearNotes: notes == null,
                          );
                          await widget.controller.updateCustomMjopItem(updated);
                        } else {
                          final created = MjopCapitalItem(
                            id: 'mjop_${DateTime.now().millisecondsSinceEpoch}',
                            title: _titleController.text.trim(),
                            category: _category,
                            estimatedCostEuro: parsedCost,
                            targetYear: _targetYear,
                            recurrenceYears: _recurrenceYears,
                            notes: notes,
                            isCustom: true,
                          );
                          await widget.controller.addCustomMjopItem(created);
                        }
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      child: Text(isEditing ? 'Opslaan' : 'Toevoegen'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReserveFormSheet extends StatefulWidget {
  const _ReserveFormSheet({
    required this.controller,
    required this.currentReserve,
  });

  final HomeController controller;
  final double? currentReserve;

  @override
  State<_ReserveFormSheet> createState() => _ReserveFormSheetState();
}

class _ReserveFormSheetState extends State<_ReserveFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(
      text: widget.currentReserve != null
          ? widget.currentReserve!.round().toString()
          : '',
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SheetHandle(),
            const SizedBox(height: 16),
            const Text(
              'Huidige onderhoudsspaarpot',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Houd vrijblijvend bij hoeveel je al opzij hebt gezet voor woningonderhoud.',
              style: TextStyle(fontSize: 13, color: AppTheme.inkMuted),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _textController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Huidig saldo in €',
                prefixText: '€ ',
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null;
                final parsed = double.tryParse(v.trim().replaceAll(',', '.'));
                if (parsed == null || parsed < 0) {
                  return 'Vul een geldig bedrag in';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (widget.currentReserve != null) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        await widget.controller.updateCurrentReserve(null);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      child: const Text('Wissen'),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () async {
                      if (!_formKey.currentState!.validate()) return;
                      final raw = _textController.text.trim();
                      final parsed = raw.isEmpty
                          ? null
                          : double.tryParse(raw.replaceAll(',', '.'));
                      await widget.controller.updateCurrentReserve(parsed);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    child: const Text('Opslaan'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _CostOverrideFormSheet extends StatefulWidget {
  const _CostOverrideFormSheet({
    required this.controller,
    required this.line,
  });

  final HomeController controller;
  final MjopLineItem line;

  @override
  State<_CostOverrideFormSheet> createState() => _CostOverrideFormSheetState();
}

class _CostOverrideFormSheetState extends State<_CostOverrideFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _textController;

  @override
  void initState() {
    super.initState();
    final cost = widget.line.unitCostEuro;
    _textController = TextEditingController(
      text: cost == cost.roundToDouble()
          ? cost.round().toString()
          : cost.toStringAsFixed(2).replaceAll('.', ','),
    );
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final line = widget.line;
    final isDefaultCapital =
        line.source == MjopLineItemSource.capitalItem &&
        !line.isCustomCapitalItem;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SheetHandle(),
            const SizedBox(height: 16),
            Text(
              line.title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              line.defaultCostEuro != null
                  ? 'Richtprijs (aanpasbaar): ${formatEuroWhole(line.defaultCostEuro!)} per keer. Vul € 0 in als je deze taak zonder materiaalkosten zelf uitvoert.'
                  : 'Pas het geschatte bedrag per keer aan voor jouw 10-jaarsprognose.',
              style: const TextStyle(fontSize: 13, color: AppTheme.inkMuted),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _textController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Geschatte kosten per keer in €',
                prefixText: '€ ',
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Vul een bedrag in (of 0)';
                }
                final parsed = double.tryParse(v.trim().replaceAll(',', '.'));
                if (parsed == null || parsed < 0) {
                  return 'Vul een geldig bedrag in';
                }
                return null;
              },
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (line.isOverridden) ...[
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () async {
                        await widget.controller.setTaskCostOverride(
                          line.id,
                          null,
                        );
                        if (context.mounted) Navigator.of(context).pop();
                      },
                      child: const Text('Herstel richtprijs'),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  flex: 2,
                  child: FilledButton(
                    onPressed: () async {
                      if (!_formKey.currentState!.validate()) return;
                      final parsed = double.parse(
                        _textController.text.trim().replaceAll(',', '.'),
                      );
                      await widget.controller.setTaskCostOverride(
                        line.id,
                        parsed,
                      );
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    child: const Text('Richtprijs opslaan'),
                  ),
                ),
              ],
            ),
            if (isDefaultCapital) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: () async {
                  await widget.controller.setDefaultMjopItemEnabled(
                    line.id,
                    false,
                  );
                  if (context.mounted) Navigator.of(context).pop();
                },
                icon: const Icon(
                  Icons.visibility_off_outlined,
                  size: 18,
                  color: AppTheme.inkMuted,
                ),
                label: const Text(
                  'Post niet meenemen in MJOP',
                  style: TextStyle(color: AppTheme.inkMuted),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 42,
        height: 4,
        decoration: BoxDecoration(
          color: AppTheme.inkMuted.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }
}
