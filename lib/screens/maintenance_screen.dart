import 'package:material_ui/material_ui.dart';

import '../models/maintenance_task.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/add_task_sheet.dart';
import '../widgets/symptom_sheet.dart';
import '../widgets/task_card.dart';
import '../widgets/task_detail_sheet.dart';
import 'budget_mjop_screen.dart';
import 'seasonal_walkthrough_screen.dart';

enum MaintenanceViewMode { agenda, seasons, categories }

enum _TaskFilter { all, actionNeeded, warranty, diy, pro }

class MaintenanceScreen extends StatefulWidget {
  const MaintenanceScreen({
    super.key,
    required this.controller,
    this.requestedViewMode,
    this.viewModeRequestVersion = 0,
  });

  final HomeController controller;
  final MaintenanceViewMode? requestedViewMode;
  final int viewModeRequestVersion;

  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  MaintenanceViewMode _viewMode = MaintenanceViewMode.agenda;
  _TaskFilter _filter = _TaskFilter.all;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    if (widget.requestedViewMode != null) {
      _viewMode = widget.requestedViewMode!;
    }
  }

  @override
  void didUpdateWidget(covariant MaintenanceScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.requestedViewMode != null &&
        widget.viewModeRequestVersion != oldWidget.viewModeRequestVersion) {
      setState(() => _viewMode = widget.requestedViewMode!);
    }
  }

  List<EvaluatedMaintenanceTask> _applyFilters(
    List<EvaluatedMaintenanceTask> source,
  ) {
    final query = _searchQuery.trim().toLowerCase();
    return source.where((item) {
      if (query.isNotEmpty) {
        final haystack =
            '${item.task.title} ${item.task.component} ${item.task.category.label} ${item.task.description}'
                .toLowerCase();
        if (!haystack.contains(query)) return false;
      }
      switch (_filter) {
        case _TaskFilter.all:
          return true;
        case _TaskFilter.actionNeeded:
          return item.urgency == TaskUrgency.overdue ||
              item.urgency == TaskUrgency.dueSoon;
        case _TaskFilter.warranty:
          return item.task.warrantyRequired;
        case _TaskFilter.diy:
          return item.task.performer.isDiy;
        case _TaskFilter.pro:
          return !item.task.performer.isDiy;
      }
    }).toList();
  }

  Future<void> _quickComplete(EvaluatedMaintenanceTask evaluated) async {
    await widget.controller.completeTask(
      taskId: evaluated.task.id,
      performedBy: evaluated.task.performer.label,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${evaluated.task.component} afgevinkt!'),
        action: SnackBarAction(
          label: 'Details',
          onPressed: () => showTaskDetailSheet(
            context,
            controller: widget.controller,
            taskId: evaluated.task.id,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final allTasks = widget.controller.evaluatedTasks;
    final filtered = _applyFilters(allTasks);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Onderhoud'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Agenda-export (.ics)',
            icon: const Icon(Icons.event_available_outlined),
            onSelected: (value) async {
              switch (value) {
                case 'full':
                  await widget.controller.exportFullScheduleToCalendar();
                case 'spring':
                  await widget.controller.exportSeasonalRoundToCalendar(
                    SeasonalBundle.spring,
                  );
                case 'autumn':
                  await widget.controller.exportSeasonalRoundToCalendar(
                    SeasonalBundle.autumn,
                  );
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'full',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.calendar_month_outlined, size: 20),
                  title: Text('Exporteer onderhoudsagenda (.ics)'),
                ),
              ),
              PopupMenuItem(
                value: 'spring',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.wb_sunny_outlined, size: 20),
                  title: Text('Voorjaarsronde (.ics)'),
                ),
              ),
              PopupMenuItem(
                value: 'autumn',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.eco_outlined, size: 20),
                  title: Text('Najaarsronde (.ics)'),
                ),
              ),
            ],
          ),
          IconButton(
            tooltip: 'Budget & MJOP',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => BudgetMjopScreen(controller: widget.controller),
              ),
            ),
            icon: const Icon(Icons.savings_outlined),
          ),
          TextButton.icon(
            onPressed: () =>
                showSymptomSheet(context, controller: widget.controller),
            icon: const Icon(Icons.notifications_active_outlined, size: 18),
            label: const Text('Signaal'),
          ),
          const SizedBox(width: 6),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () =>
            showAddTaskSheet(context, controller: widget.controller),
        backgroundColor: AppTheme.forestPrimary,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Eigen taak'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Column(
              children: [
                TextField(
                  onChanged: (value) => setState(() => _searchQuery = value),
                  decoration: InputDecoration(
                    hintText: 'Zoek op onderdeel, bijv. WTW, warmtepomp, dakgoot...',
                    prefixIcon: const Icon(Icons.search_rounded),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () => setState(() => _searchQuery = ''),
                            icon: const Icon(Icons.close_rounded, size: 18),
                          )
                        : null,
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<MaintenanceViewMode>(
                    segments: const [
                      ButtonSegment(
                        value: MaintenanceViewMode.agenda,
                        label: Text('Prioriteit'),
                        icon: Icon(Icons.checklist_rounded, size: 17),
                      ),
                      ButtonSegment(
                        value: MaintenanceViewMode.seasons,
                        label: Text('Seizoenen'),
                        icon: Icon(Icons.wb_sunny_outlined, size: 17),
                      ),
                      ButtonSegment(
                        value: MaintenanceViewMode.categories,
                        label: Text('Categorie'),
                        icon: Icon(Icons.grid_view_rounded, size: 17),
                      ),
                    ],
                    selected: {_viewMode},
                    onSelectionChanged: (set) {
                      setState(() => _viewMode = set.first);
                    },
                  ),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _buildFilterChip(_TaskFilter.all, 'Alles (${allTasks.length})'),
                      const SizedBox(width: 8),
                      _buildFilterChip(
                        _TaskFilter.actionNeeded,
                        'Actie nodig (${widget.controller.urgentTasks.length})',
                      ),
                      const SizedBox(width: 8),
                      _buildFilterChip(_TaskFilter.warranty, 'Garantie'),
                      const SizedBox(width: 8),
                      _buildFilterChip(_TaskFilter.diy, 'Zelf doen'),
                      const SizedBox(width: 8),
                      _buildFilterChip(_TaskFilter.pro, 'Vakman'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: switch (_viewMode) {
              MaintenanceViewMode.agenda => _buildAgendaList(filtered),
              MaintenanceViewMode.seasons => _buildSeasonsList(filtered),
              MaintenanceViewMode.categories => _buildCategoriesList(filtered),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(_TaskFilter filter, String label) {
    final selected = _filter == filter;
    return FilterChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppTheme.forestPrimary.withValues(alpha: 0.16),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? AppTheme.forestPrimary : AppTheme.inkDark,
      ),
      onSelected: (_) => setState(() => _filter = filter),
    );
  }

  Widget _buildAgendaList(List<EvaluatedMaintenanceTask> tasks) {
    if (tasks.isEmpty) {
      return const _EmptyState(
        message: 'Geen onderhoudstaken gevonden voor dit filter.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      itemCount: tasks.length,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        final evaluated = tasks[index];
        return TaskCard(
          evaluated: evaluated,
          onTap: () => showTaskDetailSheet(
            context,
            controller: widget.controller,
            taskId: evaluated.task.id,
          ),
          onQuickComplete: () => _quickComplete(evaluated),
        );
      },
    );
  }

  Widget _buildSeasonsList(List<EvaluatedMaintenanceTask> filtered) {
    final spring = filtered
        .where((t) => t.task.seasonalBundle.includesSpring)
        .toList();
    final autumn = filtered
        .where((t) => t.task.seasonalBundle.includesAutumn)
        .toList();
    final continuous = filtered
        .where((t) => t.task.seasonalBundle == SeasonalBundle.none)
        .toList();

    final springSession = widget.controller.activeWalkthroughFor(
      SeasonalBundle.spring,
    );
    final autumnSession = widget.controller.activeWalkthroughFor(
      SeasonalBundle.autumn,
    );
    final hasSpringTasks =
        widget.controller.tasksForSeason(SeasonalBundle.spring).isNotEmpty ||
        springSession != null;
    final hasAutumnTasks =
        widget.controller.tasksForSeason(SeasonalBundle.autumn).isNotEmpty ||
        autumnSession != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      children: [
        _SeasonSection(
          title: 'Voorjaarsronde (mrt – mei)',
          subtitle:
              'Buitenschil, terras, sedumdak, zonnepanelen & voorjaarsfilters',
          icon: Icons.wb_sunny_outlined,
          color: AppTheme.statusSoon,
          tasks: spring,
          actionLabel: springSession != null
              ? 'Hervat ronde (${springSession.completedCount}/${springSession.totalTasks})'
              : 'Start ronde',
          onStartWalkthrough: hasSpringTasks
              ? () => openSeasonalWalkthrough(
                  context,
                  controller: widget.controller,
                  season: SeasonalBundle.spring,
                )
              : null,
          onExportIcs: hasSpringTasks
              ? () => widget.controller.exportSeasonalRoundToCalendar(
                  SeasonalBundle.spring,
                )
              : null,
          onTaskTap: (id) => showTaskDetailSheet(
            context,
            controller: widget.controller,
            taskId: id,
          ),
          onQuickComplete: _quickComplete,
        ),
        const SizedBox(height: 18),
        _SeasonSection(
          title: 'Najaarsronde (sep – nov)',
          subtitle:
              'Dakgoten, buitenkraan vorstvrij, sedumdak, radiatoren & wintertijd',
          icon: Icons.eco_outlined,
          color: AppTheme.terracottaAccent,
          tasks: autumn,
          actionLabel: autumnSession != null
              ? 'Hervat ronde (${autumnSession.completedCount}/${autumnSession.totalTasks})'
              : 'Start ronde',
          onStartWalkthrough: hasAutumnTasks
              ? () => openSeasonalWalkthrough(
                  context,
                  controller: widget.controller,
                  season: SeasonalBundle.autumn,
                )
              : null,
          onExportIcs: hasAutumnTasks
              ? () => widget.controller.exportSeasonalRoundToCalendar(
                  SeasonalBundle.autumn,
                )
              : null,
          onTaskTap: (id) => showTaskDetailSheet(
            context,
            controller: widget.controller,
            taskId: id,
          ),
          onQuickComplete: _quickComplete,
        ),
        const SizedBox(height: 18),
        _SeasonSection(
          title: 'Doorlopend, meerjarig & op signaal',
          subtitle:
              'Maandelijkse checks, kwartaalcontroles, installateur & symptomen',
          icon: Icons.autorenew_rounded,
          color: AppTheme.forestPrimary,
          tasks: continuous,
          onTaskTap: (id) => showTaskDetailSheet(
            context,
            controller: widget.controller,
            taskId: id,
          ),
          onQuickComplete: _quickComplete,
        ),
      ],
    );
  }

  Widget _buildCategoriesList(List<EvaluatedMaintenanceTask> filtered) {
    final groups = <(MaintenanceCategory, List<EvaluatedMaintenanceTask>)>[];
    for (final category in MaintenanceCategory.values) {
      final items = filtered.where((t) => t.task.category == category).toList();
      if (items.isNotEmpty) {
        groups.add((category, items));
      }
    }

    if (groups.isEmpty) {
      return const _EmptyState(
        message: 'Geen categorieën met taken voor dit filter.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
      itemCount: groups.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final (category, items) = groups[index];
        final urgentInGroup = items
            .where(
              (t) =>
                  t.urgency == TaskUrgency.overdue ||
                  t.urgency == TaskUrgency.dueSoon,
            )
            .length;

        return Card(
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            initiallyExpanded: index == 0 || urgentInGroup > 0,
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 6,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: category.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(category.icon, color: category.color),
            ),
            title: Text(
              category.label,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            subtitle: Text(
              '${items.length} taken${urgentInGroup > 0 ? ' • $urgentInGroup actie nodig' : ''}',
              style: const TextStyle(fontSize: 12.5, color: AppTheme.inkMuted),
            ),
            children: [
              ...items.map(
                (evaluated) => Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TaskCard(
                    evaluated: evaluated,
                    onTap: () => showTaskDetailSheet(
                      context,
                      controller: widget.controller,
                      taskId: evaluated.task.id,
                    ),
                    onQuickComplete: () => _quickComplete(evaluated),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _SeasonSection extends StatelessWidget {
  const _SeasonSection({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.tasks,
    required this.onTaskTap,
    required this.onQuickComplete,
    this.actionLabel,
    this.onStartWalkthrough,
    this.onExportIcs,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final List<EvaluatedMaintenanceTask> tasks;
  final ValueChanged<String> onTaskTap;
  final ValueChanged<EvaluatedMaintenanceTask> onQuickComplete;
  final String? actionLabel;
  final VoidCallback? onStartWalkthrough;
  final VoidCallback? onExportIcs;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$title (${tasks.length})',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.inkDark,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (actionLabel != null && onStartWalkthrough != null) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: onStartWalkthrough,
                style: FilledButton.styleFrom(
                  backgroundColor: color.withValues(alpha: 0.14),
                  foregroundColor: AppTheme.inkDark,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
                icon: Icon(Icons.play_arrow_rounded, size: 18, color: color),
                label: Text(actionLabel!),
              ),
              if (onExportIcs != null)
                OutlinedButton.icon(
                  onPressed: onExportIcs,
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.event_available_outlined, size: 17),
                  label: const Text('Agenda (.ics)'),
                ),
            ],
          ),
        ],
        const SizedBox(height: 10),
        if (tasks.isEmpty)
          const Card(
            child: Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Geen taken in deze bundel voor het huidige filter.',
                style: TextStyle(color: AppTheme.inkMuted),
              ),
            ),
          )
        else
          ...tasks.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: TaskCard(
                evaluated: item,
                onTap: () => onTaskTap(item.task.id),
                onQuickComplete: () => onQuickComplete(item),
              ),
            ),
          ),
      ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle_outline_rounded,
              size: 48,
              color: AppTheme.inkMuted.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.inkMuted, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}
