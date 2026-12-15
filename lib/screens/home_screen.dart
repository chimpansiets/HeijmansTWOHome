import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/delivery_defect.dart';
import '../models/maintenance_task.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/symptom_sheet.dart';
import '../widgets/task_card.dart';
import '../widgets/task_detail_sheet.dart';
import '../widgets/weather_alert_card.dart';
import 'aftercare_screen.dart';
import 'budget_mjop_screen.dart';
import 'seasonal_walkthrough_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.controller,
    required this.onNavigateToTab,
  });

  final HomeController controller;
  final ValueChanged<int> onNavigateToTab;

  @override
  Widget build(BuildContext context) {
    final profile = controller.profile;
    final urgent = controller.urgentTasks;
    final overdueCount = controller.overdueTasks.length;
    final warrantyTasks = controller.warrantyTasks;
    final weatherAlerts = controller.activeWeatherAlerts;
    final inDustPhase = profile.isInConstructionDustPhase();
    final openDefects = controller.openDeliveryDefects;
    final hasApproachingMilestone = controller.hasApproachingAftercareMilestone;
    final showAftercareBanner =
        openDefects.isNotEmpty || hasApproachingMilestone;
    final nextMilestone = controller.nextRelevantAftercareMilestone;
    final dateFmt = DateFormat('d MMM yyyy', 'nl_NL');

    final now = DateTime.now();
    final budgetOverview = controller.computeBudgetOverview(now.year);
    final activeSeason = (now.month >= 2 && now.month <= 7)
        ? SeasonalBundle.spring
        : SeasonalBundle.autumn;
    final seasonTasks = controller.tasksForSeason(activeSeason);
    final activeSeasonSession = controller.activeWalkthroughFor(activeSeason);
    final walkthroughActionLabel = activeSeasonSession != null
        ? 'Hervat ronde (${activeSeasonSession.completedCount}/${activeSeasonSession.totalTasks})'
        : (activeSeason == SeasonalBundle.spring
              ? 'Start voorjaarsronde'
              : 'Start najaarsronde');

    return Scaffold(
      appBar: AppBar(
        title: const Text('Overzicht'),
        actions: [
          IconButton(
            tooltip: 'Signaal of symptoom melden',
            onPressed: () => showSymptomSheet(context, controller: controller),
            icon: const Icon(Icons.notifications_active_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          // Hero card for the home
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
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            profile.homeName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${profile.address} • Oplevering ${dateFmt.format(profile.deliveryDate)}',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.82),
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _HealthBadge(score: controller.healthScore),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    _HeroMetric(
                      value: '${controller.evaluatedTasks.length}',
                      label: 'Actieve taken',
                    ),
                    const SizedBox(width: 12),
                    _HeroMetric(
                      value: '${urgent.length}',
                      label: overdueCount > 0 ? 'Actie nodig' : 'Binnenkort',
                      highlight: overdueCount > 0,
                    ),
                    const SizedBox(width: 12),
                    _HeroMetric(
                      value: '${warrantyTasks.length}',
                      label: 'Garantie',
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Active weather alerts (Open-Meteo)
          if (weatherAlerts.isNotEmpty) ...[
            for (final alert in weatherAlerts) ...[
              const SizedBox(height: 12),
              WeatherAlertCard(
                alert: alert,
                onTap: () => showTaskDetailSheet(
                  context,
                  controller: controller,
                  taskId: alert.relatedTaskId,
                ),
                onDismiss: () => controller.dismissWeatherAlert(alert.eventKey),
              ),
            ],
          ],

          // Bouwstof-fase smart banner
          if (inDustPhase && profile.hasWtw) ...[
            const SizedBox(height: 14),
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => showTaskDetailSheet(
                context,
                controller: controller,
                taskId: 'vent_wtw_filter_check',
              ),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppTheme.terracottaAccent.withValues(alpha: 0.11),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppTheme.terracottaAccent.withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.air_rounded,
                      color: AppTheme.terracottaAccent,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Bouwstof-fase actief (eerste 6 maanden)',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: AppTheme.inkDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'WTW-filtercontroles staan automatisch versneld op elke 6 weken. Tik om te bekijken.',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.inkDark.withValues(alpha: 0.78),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.terracottaAccent,
                    ),
                  ],
                ),
              ),
            ),
          ],

          // Opleverpunten & Nazorg alert banner
          if (showAftercareBanner) ...[
            const SizedBox(height: 14),
            _AftercareAlertBanner(
              openCount: openDefects.length,
              hasApproachingMilestone: hasApproachingMilestone,
              nextMilestone: nextMilestone,
              dateFmt: dateFmt,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => AftercareScreen(controller: controller),
                ),
              ),
            ),
          ],

          // Quick actions
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.report_problem_outlined,
                  color: AppTheme.terracottaAccent,
                  title: 'Signaal melden',
                  subtitle: 'Druk, straal, storm...',
                  onTap: () =>
                      showSymptomSheet(context, controller: controller),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.folder_copy_outlined,
                  color: AppTheme.forestPrimary,
                  title: 'Woningdossier',
                  subtitle: '${controller.dossierDocuments.length} documenten',
                  onTap: () => onNavigateToTab(2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => BudgetMjopScreen(controller: controller),
                ),
              ),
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
                        Icons.savings_outlined,
                        color: AppTheme.forestPrimary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Onderhoudsbudget & MJOP',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: AppTheme.inkDark,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Spaarpot: ${formatEuroWhole(budgetOverview.recommendedMonthlySavingsEuro)} / maand • ${now.year}: ${formatEuroCents(budgetOverview.annualSpendTotalEuro)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppTheme.inkMuted,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Urgent / Upcoming reminders
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Meldingen & aandachtspunten',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.inkDark,
                ),
              ),
              TextButton(
                onPressed: () => onNavigateToTab(1),
                child: const Text('Alles zien'),
              ),
            ],
          ),
          if (urgent.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppTheme.statusOk.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.verified_rounded,
                        color: AppTheme.statusOk,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Alles op orde!',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Er zijn op dit moment geen achterstallige of urgente onderhoudstaken.',
                            style: TextStyle(
                              fontSize: 13,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...urgent.take(4).map(
                  (evaluated) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TaskCard(
                      evaluated: evaluated,
                      compact: true,
                      onTap: () => showTaskDetailSheet(
                        context,
                        controller: controller,
                        taskId: evaluated.task.id,
                      ),
                    ),
                  ),
                ),

          // Active seasonal bundle card
          const SizedBox(height: 20),
          const Text(
            'Seizoensbundeling',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkDark,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => onNavigateToTab(1),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          decoration: BoxDecoration(
                            color: AppTheme.sageSecondary.withValues(
                              alpha: 0.14,
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            activeSeason == SeasonalBundle.spring
                                ? Icons.wb_sunny_outlined
                                : Icons.eco_outlined,
                            color: AppTheme.forestPrimary,
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                activeSeason == SeasonalBundle.spring
                                    ? 'Voorjaarsronde (mrt – mei)'
                                    : 'Najaarsronde (sep – nov)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${seasonTasks.length} gebundelde buiten- en installatietaken om notificatiemoeheid te voorkomen.',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.inkMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppTheme.inkMuted,
                        ),
                      ],
                    ),
                    if (seasonTasks.isNotEmpty ||
                        activeSeasonSession != null) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: () => openSeasonalWalkthrough(
                            context,
                            controller: controller,
                            season: activeSeason,
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.forestPrimary.withValues(
                              alpha: 0.12,
                            ),
                            foregroundColor: AppTheme.forestPrimary,
                          ),
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: Text(walkthroughActionLabel),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),

          // Warranty tracking card
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        color: AppTheme.statusWarranty,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Garantietaken in beeld',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Je woning heeft ${warrantyTasks.length} onderhoudstaken die belangrijk zijn voor behoud van fabrieksgarantie (o.a. warmtepomp${profile.hasQuooker ? ', WTW en Quooker' : ' en WTW'}). Je ontvangt ${profile.warrantyLeadDays} dagen vooraf een herinnering.',
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.inkMuted,
                      height: 1.4,
                    ),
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

class _HealthBadge extends StatelessWidget {
  const _HealthBadge({required this.score});

  final int score;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            '$score%',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          Text(
            'Conditie',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  const _HeroMetric({
    required this.value,
    required this.label,
    this.highlight = false,
  });

  final String value;
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
        decoration: BoxDecoration(
          color: highlight
              ? AppTheme.terracottaAccent.withValues(alpha: 0.9)
              : Colors.white.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              value,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 1),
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

class _AftercareAlertBanner extends StatelessWidget {
  const _AftercareAlertBanner({
    required this.openCount,
    required this.hasApproachingMilestone,
    required this.nextMilestone,
    required this.dateFmt,
    required this.onTap,
  });

  final int openCount;
  final bool hasApproachingMilestone;
  final AftercareMilestone? nextMilestone;
  final DateFormat dateFmt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isUrgent = hasApproachingMilestone && openCount > 0;
    final accent = isUrgent
        ? AppTheme.statusOverdue
        : (hasApproachingMilestone
              ? AppTheme.statusSoon
              : AppTheme.forestPrimary);

    final parts = <String>[
      if (openCount > 0)
        '$openCount openstaand${openCount == 1 ? ' opleverpunt' : 'e opleverpunten'}'
      else
        'Geen openstaande punten',
      if (nextMilestone != null)
        nextMilestone!.isApproaching
            ? (nextMilestone!.daysRemaining == 0
                  ? '${nextMilestone!.title.split(':').first} is vandaag'
                  : 'Mijlpaal over ${nextMilestone!.daysRemaining} ${nextMilestone!.daysRemaining == 1 ? 'dag' : 'dagen'} (${dateFmt.format(nextMilestone!.targetDate)})')
            : 'Volgende mijlpaal: ${dateFmt.format(nextMilestone!.targetDate)}',
    ];

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: accent.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: accent.withValues(alpha: 0.32)),
        ),
        child: Row(
          children: [
            Icon(
              isUrgent
                  ? Icons.warning_amber_rounded
                  : Icons.checklist_rtl_rounded,
              color: accent,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Opleverpunten & Nazorg',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13.5,
                      color: AppTheme.inkDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    parts.join(' • '),
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.inkDark.withValues(alpha: 0.8),
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: accent),
          ],
        ),
      ),
    );
  }
}

class _QuickActionCard extends StatelessWidget {
  const _QuickActionCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 10),
              Text(
                title,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                  color: AppTheme.inkDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(fontSize: 12, color: AppTheme.inkMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
