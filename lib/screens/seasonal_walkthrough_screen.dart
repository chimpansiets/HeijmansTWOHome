import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/maintenance_task.dart';
import '../models/seasonal_walkthrough_session.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';

Future<void> openSeasonalWalkthrough(
  BuildContext context, {
  required HomeController controller,
  required SeasonalBundle season,
}) async {
  await controller.startSeasonalWalkthrough(season);
  if (!context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => SeasonalWalkthroughScreen(
        controller: controller,
        season: season,
      ),
    ),
  );
}

class SeasonalWalkthroughScreen extends StatefulWidget {
  const SeasonalWalkthroughScreen({
    super.key,
    required this.controller,
    required this.season,
  });

  final HomeController controller;
  final SeasonalBundle season;

  @override
  State<SeasonalWalkthroughScreen> createState() =>
      _SeasonalWalkthroughScreenState();
}

class _SeasonalWalkthroughScreenState extends State<SeasonalWalkthroughScreen> {
  final _notesController = TextEditingController();
  final _costController = TextEditingController();
  final _performerController = TextEditingController();
  bool _saveToDossier = false;
  bool _isSubmitting = false;
  String? _loadedTaskId;

  @override
  void initState() {
    super.initState();
    if (widget.controller.activeWalkthroughFor(widget.season) == null) {
      widget.controller.startSeasonalWalkthrough(widget.season);
    }
  }

  @override
  void dispose() {
    _notesController.dispose();
    _costController.dispose();
    _performerController.dispose();
    super.dispose();
  }

  void _syncFormForTask(EvaluatedMaintenanceTask evaluated) {
    if (_loadedTaskId == evaluated.task.id) return;
    _loadedTaskId = evaluated.task.id;
    _notesController.clear();
    _costController.clear();
    _performerController.text = evaluated.task.performer.label;
    _saveToDossier = evaluated.task.warrantyRequired;
  }

  Future<void> _handleComplete() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      final rawCost = _costController.text.trim().replaceAll(',', '.');
      final parsedCost = rawCost.isEmpty ? null : double.tryParse(rawCost);
      await widget.controller.completeCurrentWalkthroughTask(
        performedBy: _performerController.text,
        notes: _notesController.text,
        costEuro: parsedCost,
        saveToDossier: _saveToDossier,
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _handleSkip() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await widget.controller.skipCurrentWalkthroughTask();
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  Future<void> _handlePrevious() async {
    if (_isSubmitting) return;
    await widget.controller.previousWalkthroughTask();
  }

  Future<void> _handleRevisitSkipped() async {
    if (_isSubmitting) return;
    _loadedTaskId = null;
    await widget.controller.revisitSkippedWalkthroughTasks();
  }

  Future<void> _handleFinish() async {
    if (_isSubmitting) return;
    setState(() => _isSubmitting = true);
    try {
      await widget.controller.clearWalkthrough();
      if (mounted) {
        Navigator.of(context).pop();
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final session = widget.controller.activeWalkthroughFor(widget.season);
        if (session == null) {
          return Scaffold(
            backgroundColor: AppTheme.warmCanvas,
            appBar: AppBar(title: Text(widget.season.label)),
            body: const Center(
              child: CircularProgressIndicator(color: AppTheme.forestPrimary),
            ),
          );
        }

        final isFinished = session.isFinished;
        final evaluated = isFinished
            ? null
            : widget.controller.currentWalkthroughTask;
        if (evaluated != null) {
          _syncFormForTask(evaluated);
        }

        final progressValue = isFinished
            ? 1.0
            : (session.totalTasks == 0
                  ? 1.0
                  : ((session.currentIndex + 1) / session.totalTasks).clamp(
                      0.0,
                      1.0,
                    ));

        return Scaffold(
          backgroundColor: AppTheme.warmCanvas,
          body: SafeArea(
            child: Column(
              children: [
                _WalkthroughHeader(
                  season: session.season,
                  session: session,
                  progressValue: progressValue,
                  canGoBack: !isFinished && session.currentIndex > 0,
                  onBack: _handlePrevious,
                  onClose: () => Navigator.of(context).pop(),
                ),
                Expanded(
                  child: isFinished || evaluated == null
                      ? _WalkthroughSummaryView(
                          controller: widget.controller,
                          session: session,
                          onRevisitSkipped: _handleRevisitSkipped,
                        )
                      : _WalkthroughStepView(
                          evaluated: evaluated,
                          notesController: _notesController,
                          costController: _costController,
                          performerController: _performerController,
                          saveToDossier: _saveToDossier,
                          onSaveToDossierChanged: (value) {
                            setState(() => _saveToDossier = value);
                          },
                        ),
                ),
                _WalkthroughBottomBar(
                  isFinished: isFinished || evaluated == null,
                  isSubmitting: _isSubmitting,
                  onSkip: _handleSkip,
                  onComplete: _handleComplete,
                  onFinish: _handleFinish,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WalkthroughHeader extends StatelessWidget {
  const _WalkthroughHeader({
    required this.season,
    required this.session,
    required this.progressValue,
    required this.canGoBack,
    required this.onBack,
    required this.onClose,
  });

  final SeasonalBundle season;
  final SeasonalWalkthroughSession session;
  final double progressValue;
  final bool canGoBack;
  final VoidCallback onBack;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final stepPillText = session.isFinished
        ? 'Ronde voltooid'
        : 'Stap ${session.displayStepNumber} van ${session.totalTasks}';

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (canGoBack)
                IconButton(
                  tooltip: 'Vorige stap',
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back_rounded),
                )
              else
                const SizedBox(width: 8),
              Icon(
                season == SeasonalBundle.spring
                    ? Icons.wb_sunny_outlined
                    : Icons.eco_outlined,
                color: season == SeasonalBundle.spring
                    ? AppTheme.statusSoon
                    : AppTheme.terracottaAccent,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  season.label,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.inkDark,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.forestPrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  stepPillText,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.forestPrimary,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Sluiten (voortgang wordt bewaard)',
                onPressed: onClose,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: progressValue,
                minHeight: 6,
                backgroundColor: AppTheme.inkDark.withValues(alpha: 0.08),
                color: AppTheme.forestPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WalkthroughStepView extends StatelessWidget {
  const _WalkthroughStepView({
    required this.evaluated,
    required this.notesController,
    required this.costController,
    required this.performerController,
    required this.saveToDossier,
    required this.onSaveToDossierChanged,
  });

  final EvaluatedMaintenanceTask evaluated;
  final TextEditingController notesController;
  final TextEditingController costController;
  final TextEditingController performerController;
  final bool saveToDossier;
  final ValueChanged<bool> onSaveToDossierChanged;

  Color _urgencyColor(TaskUrgency urgency) {
    switch (urgency) {
      case TaskUrgency.overdue:
        return AppTheme.statusOverdue;
      case TaskUrgency.dueSoon:
        return AppTheme.statusSoon;
      case TaskUrgency.upcoming:
        return AppTheme.statusOk;
      case TaskUrgency.onSignal:
        return AppTheme.inkMuted;
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = evaluated.task;
    final dateFmt = DateFormat('d MMM yyyy', 'nl_NL');
    final urgencyColor = _urgencyColor(evaluated.urgency);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: task.category.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        task.category.icon,
                        color: task.category.color,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${task.category.label} • ${task.component}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _MetaPill(
                                label: evaluated.urgency.label,
                                color: urgencyColor,
                              ),
                              _MetaPill(
                                label: task.performer.label,
                                color: AppTheme.forestPrimary,
                                icon: Icons.person_outline_rounded,
                              ),
                              if (task.warrantyRequired)
                                const _MetaPill(
                                  label: 'Garantie',
                                  color: AppTheme.statusWarranty,
                                  icon: Icons.verified_user_outlined,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  task.title,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.inkDark,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  task.description,
                  style: const TextStyle(
                    fontSize: 14.5,
                    height: 1.45,
                    color: AppTheme.inkDark,
                  ),
                ),
                const Divider(height: 24),
                Row(
                  children: [
                    const Icon(
                      Icons.repeat_rounded,
                      size: 16,
                      color: AppTheme.inkMuted,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        evaluated.effectiveIntervalLabel,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.inkMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                    if (evaluated.nextDueDate != null)
                      Text(
                        'Gepland: ${dateFmt.format(evaluated.nextDueDate!)}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        if (evaluated.dynamicReason != null) ...[
          const SizedBox(height: 12),
          _CalloutBanner(
            icon: Icons.auto_awesome_rounded,
            color: AppTheme.forestPrimary,
            title: 'Dynamisch interval actief',
            body: evaluated.dynamicReason!,
          ),
        ],
        if (task.warningTip != null) ...[
          const SizedBox(height: 12),
          _CalloutBanner(
            icon: Icons.warning_amber_rounded,
            color: AppTheme.statusSoon,
            title: 'Let op',
            body: task.warningTip!,
            prominent: true,
          ),
        ],
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Snelle registratie (optioneel)',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.inkDark,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesController,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Notitie',
                    hintText: 'Bijv. filtertype, druk of bijzonderheden',
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: costController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Kosten in €',
                          prefixText: '€ ',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: performerController,
                        decoration: const InputDecoration(
                          labelText: 'Uitgevoerd door',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'Vastleggen in Woningdossier',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  subtitle: task.warrantyRequired
                      ? const Text(
                          'Aanbevolen voor behoud van fabrieksgarantie',
                          style: TextStyle(fontSize: 12),
                        )
                      : null,
                  value: saveToDossier,
                  onChanged: onSaveToDossierChanged,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _WalkthroughSummaryView extends StatelessWidget {
  const _WalkthroughSummaryView({
    required this.controller,
    required this.session,
    required this.onRevisitSkipped,
  });

  final HomeController controller;
  final SeasonalWalkthroughSession session;
  final VoidCallback onRevisitSkipped;

  @override
  Widget build(BuildContext context) {
    final euroFmt = NumberFormat('#,##0.00', 'nl_NL');
    final skippedTasks = session.skippedTaskIds
        .map(controller.findTaskById)
        .whereType<EvaluatedMaintenanceTask>()
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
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
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${session.season.label} afgerond!',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Je woningonderhoud is weer bijgewerkt.',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  _SummaryMetric(
                    value: '${session.completedCount}',
                    label: 'Afgevinkt',
                  ),
                  const SizedBox(width: 10),
                  _SummaryMetric(
                    value: '${session.skippedCount}',
                    label: 'Overgeslagen',
                  ),
                  const SizedBox(width: 10),
                  _SummaryMetric(
                    value: '€ ${euroFmt.format(session.sessionTotalCostEuro)}',
                    label: 'Gelogde kosten',
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.statusOk.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.verified_rounded,
                    color: AppTheme.statusOk,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Actuele woningconditie',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: AppTheme.inkDark,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Je conditiescore staat nu op ${controller.healthScore}%.',
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${controller.healthScore}%',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.forestPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (skippedTasks.isNotEmpty) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        color: AppTheme.statusSoon,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Overgeslagen taken (${skippedTasks.length})',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.inkDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ...skippedTasks.map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        children: [
                          Icon(
                            item.task.category.icon,
                            size: 18,
                            color: item.task.category.color,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.task.component,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                    color: AppTheme.inkDark,
                                  ),
                                ),
                                Text(
                                  item.task.title,
                                  style: const TextStyle(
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
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: onRevisitSkipped,
                      icon: const Icon(Icons.replay_rounded, size: 18),
                      label: const Text('Overgeslagen taken bekijken'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _WalkthroughBottomBar extends StatelessWidget {
  const _WalkthroughBottomBar({
    required this.isFinished,
    required this.isSubmitting,
    required this.onSkip,
    required this.onComplete,
    required this.onFinish,
  });

  final bool isFinished;
  final bool isSubmitting;
  final VoidCallback onSkip;
  final VoidCallback onComplete;
  final VoidCallback onFinish;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface,
        border: Border(
          top: BorderSide(color: AppTheme.inkDark.withValues(alpha: 0.07)),
        ),
      ),
      child: isFinished
          ? SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: isSubmitting ? null : onFinish,
                child: const Text('Klaar'),
              ),
            )
          : Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: isSubmitting ? null : onSkip,
                    child: const Text('Overslaan'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: FilledButton.icon(
                    onPressed: isSubmitting ? null : onComplete,
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Afvinken & volgende'),
                  ),
                ),
              ],
            ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label, required this.color, this.icon});

  final String label;
  final Color color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _CalloutBanner extends StatelessWidget {
  const _CalloutBanner({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    this.prominent = false,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final bool prominent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: prominent ? 0.14 : 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: color.withValues(alpha: prominent ? 0.45 : 0.25),
          width: prominent ? 1.4 : 1.0,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
                    color: color,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.inkDark,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryMetric extends StatelessWidget {
  const _SummaryMetric({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.13),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.88),
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
