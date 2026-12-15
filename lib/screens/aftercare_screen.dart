import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/delivery_defect.dart';
import '../services/nazorg_export_service.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/add_defect_sheet.dart';

class AftercareScreen extends StatefulWidget {
  const AftercareScreen({
    super.key,
    required this.controller,
    this.exportService,
    this.initialTabIndex = 0,
  });

  final HomeController controller;
  final NazorgExportService? exportService;
  final int initialTabIndex;

  @override
  State<AftercareScreen> createState() => _AftercareScreenState();
}

class _AftercareScreenState extends State<AftercareScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final NazorgExportService _exportService;
  DefectStatus? _statusFilter;
  String? _roomFilter;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
      vsync: this,
    )..addListener(_onTabChanged);
    _exportService =
        widget.exportService ??
        NazorgExportService(photoStore: widget.controller.photoStore);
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

  Future<void> _showExportSheet() {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.warmCanvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _NazorgExportSheet(
        controller: widget.controller,
        exportService: _exportService,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final allDefects = widget.controller.deliveryDefects;
        final milestones = widget.controller.aftercareMilestones;

        // If the selected room no longer has any defects, clear room filter cleanly.
        final presentRooms = _exportService
            .groupDefectsByRoom(allDefects)
            .keys
            .toList();
        final activeRoomFilter =
            (_roomFilter != null && presentRooms.contains(_roomFilter))
            ? _roomFilter
            : null;

        final filteredDefects = allDefects.where((defect) {
          if (_statusFilter != null && defect.status != _statusFilter) {
            return false;
          }
          if (activeRoomFilter != null && defect.room != activeRoomFilter) {
            return false;
          }
          return true;
        }).toList();

        final grouped = _exportService.groupDefectsByRoom(filteredDefects);

        return Scaffold(
          appBar: AppBar(
            title: const Text('Opleverpunten & Nazorg'),
            actions: [
              TextButton.icon(
                onPressed: _showExportSheet,
                icon: const Icon(Icons.ios_share_outlined, size: 18),
                label: const Text('Exporteren'),
              ),
              const SizedBox(width: 4),
            ],
            bottom: TabBar(
              controller: _tabController,
              labelColor: AppTheme.forestPrimary,
              indicatorColor: AppTheme.forestPrimary,
              tabs: const [
                Tab(text: 'Opleverpunten'),
                Tab(text: 'Mijlpalen'),
              ],
            ),
          ),
          floatingActionButton: _tabController.index == 0
              ? FloatingActionButton.extended(
                  onPressed: () => showAddDefectSheet(
                    context,
                    controller: widget.controller,
                    initialRoom: activeRoomFilter,
                  ),
                  backgroundColor: AppTheme.forestPrimary,
                  foregroundColor: Colors.white,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Opleverpunt'),
                )
              : null,
          body: TabBarView(
            controller: _tabController,
            children: [
              _DefectsTab(
                controller: widget.controller,
                allDefects: allDefects,
                groupedDefects: grouped,
                presentRooms: presentRooms,
                statusFilter: _statusFilter,
                roomFilter: activeRoomFilter,
                onStatusFilterChanged: (status) =>
                    setState(() => _statusFilter = status),
                onRoomFilterChanged: (room) =>
                    setState(() => _roomFilter = room),
                onClearFilters: () => setState(() {
                  _statusFilter = null;
                  _roomFilter = null;
                }),
                onOpenExport: _showExportSheet,
              ),
              _MilestonesTab(
                controller: widget.controller,
                milestones: milestones,
                openDefectCount: widget.controller.openDeliveryDefects.length,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _DefectsTab extends StatelessWidget {
  const _DefectsTab({
    required this.controller,
    required this.allDefects,
    required this.groupedDefects,
    required this.presentRooms,
    required this.statusFilter,
    required this.roomFilter,
    required this.onStatusFilterChanged,
    required this.onRoomFilterChanged,
    required this.onClearFilters,
    required this.onOpenExport,
  });

  final HomeController controller;
  final List<DeliveryDefect> allDefects;
  final Map<String, List<DeliveryDefect>> groupedDefects;
  final List<String> presentRooms;
  final DefectStatus? statusFilter;
  final String? roomFilter;
  final ValueChanged<DefectStatus?> onStatusFilterChanged;
  final ValueChanged<String?> onRoomFilterChanged;
  final VoidCallback onClearFilters;
  final VoidCallback onOpenExport;

  int _countForStatus(DefectStatus status) =>
      allDefects.where((d) => d.status == status).length;

  @override
  Widget build(BuildContext context) {
    final openCount = allDefects.where((d) => d.isOpen).length;
    final resolvedCount = allDefects.length - openCount;

    if (allDefects.isEmpty) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 96),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.forestPrimary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.checklist_rtl_rounded,
                      color: AppTheme.forestPrimary,
                      size: 24,
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Nog geen opleverpunten vastgelegd',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.inkDark,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Leg gebreken per ruimte vast met foto\'s, volg de status bij Heijmans Nazorg en exporteer met één tik een compleet overzicht.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.inkMuted,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: () =>
                        showAddDefectSheet(context, controller: controller),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Eerste opleverpunt toevoegen'),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return Column(
      children: [
        // Compact summary & export banner
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$openCount openstaand • $resolvedCount opgelost',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppTheme.inkDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        const Text(
                          'Deel een overzicht per ruimte met Heijmans Nazorg.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonal(
                    onPressed: onOpenExport,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.forestPrimary.withValues(
                        alpha: 0.12,
                      ),
                      foregroundColor: AppTheme.forestPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                    ),
                    child: const Text('Exporteer'),
                  ),
                ],
              ),
            ),
          ),
        ),

        // Status filter chips
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: Row(
            children: [
              FilterChip(
                label: Text('Alles (${allDefects.length})'),
                selected: statusFilter == null,
                showCheckmark: false,
                onSelected: (_) => onStatusFilterChanged(null),
              ),
              const SizedBox(width: 8),
              ...DefectStatus.values.map((status) {
                final count = _countForStatus(status);
                final selected = statusFilter == status;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text('${status.label} ($count)'),
                    selected: selected,
                    showCheckmark: false,
                    selectedColor: status.color.withValues(alpha: 0.18),
                    labelStyle: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      color: selected ? status.color : AppTheme.inkDark,
                    ),
                    onSelected: (_) =>
                        onStatusFilterChanged(selected ? null : status),
                  ),
                );
              }),
            ],
          ),
        ),

        // Room filter chips
        if (presentRooms.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Alle ruimtes'),
                  selected: roomFilter == null,
                  showCheckmark: false,
                  onSelected: (_) => onRoomFilterChanged(null),
                ),
                const SizedBox(width: 8),
                ...presentRooms.map((room) {
                  final selected = roomFilter == room;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(room),
                      selected: selected,
                      showCheckmark: false,
                      onSelected: (_) =>
                          onRoomFilterChanged(selected ? null : room),
                    ),
                  );
                }),
              ],
            ),
          )
        else
          const SizedBox(height: 4),

        // Room-grouped defect cards
        Expanded(
          child: groupedDefects.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text(
                          'Geen opleverpunten gevonden voor dit filter.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppTheme.inkMuted),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: onClearFilters,
                          child: const Text('Filters wissen'),
                        ),
                      ],
                    ),
                  ),
                )
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                  children: [
                    for (final entry in groupedDefects.entries) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 10, bottom: 8),
                        child: Row(
                          children: [
                            Text(
                              entry.key,
                              style: const TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.inkDark,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.forestPrimary.withValues(
                                  alpha: 0.1,
                                ),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '${entry.value.length}',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.forestPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      ...entry.value.map(
                        (defect) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _DefectCard(
                            controller: controller,
                            defect: defect,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

class _DefectCard extends StatelessWidget {
  const _DefectCard({required this.controller, required this.defect});

  final HomeController controller;
  final DeliveryDefect defect;

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM yyyy', 'nl_NL');
    final photos = defect.photoRelativePaths;
    final visiblePhotos = photos.take(4).toList();
    final extraPhotos = photos.length - visiblePhotos.length;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => showDefectDetailSheet(
          context,
          controller: controller,
          defectId: defect.id,
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      defect.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: AppTheme.inkDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: defect.status.color.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      defect.status.label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: defect.status.color,
                      ),
                    ),
                  ),
                ],
              ),
              if (defect.description.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  defect.description.trim(),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.inkMuted,
                    height: 1.35,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _CardMetaTag(text: dateFmt.format(defect.createdAt)),
                  if (defect.heijmansReference != null)
                    _CardMetaTag(text: 'Ref: ${defect.heijmansReference}'),
                  if (defect.scheduledDate != null)
                    _CardMetaTag(
                      text: 'Afspraak: ${dateFmt.format(defect.scheduledDate!)}',
                      color: AppTheme.forestPrimary,
                    ),
                  if (defect.resolvedAt != null)
                    _CardMetaTag(
                      text: 'Opgelost: ${dateFmt.format(defect.resolvedAt!)}',
                      color: AppTheme.statusOk,
                    ),
                ],
              ),
              if (visiblePhotos.isNotEmpty) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    ...visiblePhotos.map(
                      (relPath) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: DefectPhotoThumbnail(
                          photoStore: controller.photoStore,
                          relativePath: relPath,
                          size: 56,
                          onTap: () => showDefectPhotoPreview(
                            context,
                            photoStore: controller.photoStore,
                            relativePath: relPath,
                            title: defect.title,
                          ),
                        ),
                      ),
                    ),
                    if (extraPhotos > 0)
                      Container(
                        width: 44,
                        height: 56,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: AppTheme.warmCanvas,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '+$extraPhotos',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CardMetaTag extends StatelessWidget {
  const _CardMetaTag({required this.text, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? AppTheme.inkMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color != null
            ? color!.withValues(alpha: 0.11)
            : AppTheme.warmCanvas,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}

class _MilestonesTab extends StatelessWidget {
  const _MilestonesTab({
    required this.controller,
    required this.milestones,
    required this.openDefectCount,
  });

  final HomeController controller;
  final List<AftercareMilestone> milestones;
  final int openDefectCount;

  String _countdownLabel(AftercareMilestone milestone) {
    switch (milestone.status) {
      case AftercareMilestoneStatus.passed:
        return 'Verstreken';
      case AftercareMilestoneStatus.approaching:
        if (milestone.daysRemaining == 0) return 'Vandaag';
        if (milestone.daysRemaining == 1) return 'Nog 1 dag';
        return 'Nog ${milestone.daysRemaining} dagen';
      case AftercareMilestoneStatus.upcoming:
        return 'Gepland';
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM yyyy', 'nl_NL');
    final threeMonthMilestone = milestones.firstWhere(
      (m) => m.id == 'milestone_3m_5pct',
      orElse: () => milestones.first,
    );
    final showUrgentNotaryWarning =
        threeMonthMilestone.isApproaching && openDefectCount > 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.forestPrimary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.event_note_outlined,
                    color: AppTheme.forestPrimary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Opleverdatum: ${dateFmt.format(controller.profile.deliveryDate)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: AppTheme.inkDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'Alle nazorg- en Woningborg-termijnen worden automatisch berekend vanaf je opleverdatum.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),

        if (showUrgentNotaryWarning) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppTheme.statusOverdue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppTheme.statusOverdue.withValues(alpha: 0.35),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: AppTheme.statusOverdue,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '5%-regeling nadert (${_countdownLabel(threeMonthMilestone).toLowerCase()})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: AppTheme.statusOverdue,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Je hebt nog $openDefectCount openstaand${openDefectCount == 1 ? '' : 'e'} opleverpunt${openDefectCount == 1 ? '' : 'en'}. Informeer de notaris op tijd schriftelijk (opschortingsrecht) als gebreken niet vóór ${dateFmt.format(threeMonthMilestone.targetDate)} zijn opgelost.',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.inkDark,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 14),
        ...milestones.map((milestone) {
          final isUrgent = milestone.isApproaching;
          final badgeColor = isUrgent
              ? (milestone.id == 'milestone_3m_5pct' && openDefectCount > 0
                    ? AppTheme.statusOverdue
                    : AppTheme.statusSoon)
              : milestone.status.color;

          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppTheme.cardSurface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isUrgent
                      ? badgeColor.withValues(alpha: 0.45)
                      : AppTheme.inkDark.withValues(alpha: 0.08),
                  width: isUrgent ? 1.4 : 1.0,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          milestone.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: AppTheme.inkDark,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _countdownLabel(milestone),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: badgeColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Streefdatum: ${dateFmt.format(milestone.targetDate)} • ${milestone.subtitle}',
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.forestPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    milestone.legalHint,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.inkMuted,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          );
        }),

        const SizedBox(height: 4),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Informatieve herinnering voor huiseigenaren, geen juridisch advies. Raadpleeg altijd je koop-/aannemingsovereenkomst en Woningborg-certificaat voor de exacte voorwaarden.',
            style: TextStyle(
              fontSize: 11.5,
              color: AppTheme.inkMuted,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class _NazorgExportSheet extends StatefulWidget {
  const _NazorgExportSheet({
    required this.controller,
    required this.exportService,
  });

  final HomeController controller;
  final NazorgExportService exportService;

  @override
  State<_NazorgExportSheet> createState() => _NazorgExportSheetState();
}

class _NazorgExportSheetState extends State<_NazorgExportSheet> {
  NazorgExportScope _scope = NazorgExportScope.openOnly;
  bool _busy = false;

  Future<void> _shareText() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.exportService.sharePlainText(
        profile: widget.controller.profile,
        defects: widget.controller.deliveryDefects,
        scope: _scope,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kan tekstoverzicht nu niet delen. Probeer opnieuw.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sharePdf() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.exportService.sharePdfReport(
        profile: widget.controller.profile,
        defects: widget.controller.deliveryDefects,
        milestones: widget.controller.aftercareMilestones,
        scope: _scope,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kan PDF-overzicht nu niet maken. Probeer opnieuw.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final openCount = widget.controller.openDeliveryDefects.length;
    final totalCount = widget.controller.deliveryDefects.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Center(
            child: Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppTheme.inkMuted.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Exporteer voor Heijmans Nazorg',
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkDark,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Kies welke opleverpunten je wilt meenemen en deel als tekst/e-mail of als PDF-rapport met foto\'s.',
            style: TextStyle(fontSize: 13, color: AppTheme.inkMuted),
          ),
          const SizedBox(height: 16),
          SegmentedButton<NazorgExportScope>(
            segments: [
              ButtonSegment<NazorgExportScope>(
                value: NazorgExportScope.openOnly,
                label: Text('Openstaand ($openCount)'),
              ),
              ButtonSegment<NazorgExportScope>(
                value: NazorgExportScope.all,
                label: Text('Alles ($totalCount)'),
              ),
            ],
            selected: {_scope},
            onSelectionChanged: _busy
                ? null
                : (selection) => setState(() => _scope = selection.first),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _busy ? null : _shareText,
            icon: const Icon(Icons.share_outlined, size: 18),
            label: const Text('Tekst / e-mail delen'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _busy ? null : _sharePdf,
            icon: _busy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.picture_as_pdf_outlined, size: 18),
            label: const Text('PDF-overzicht maken'),
          ),
        ],
      ),
    );
  }
}
