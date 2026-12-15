import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/maintenance_task.dart';
import '../theme/app_theme.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.evaluated,
    required this.onTap,
    this.onQuickComplete,
    this.compact = false,
  });

  final EvaluatedMaintenanceTask evaluated;
  final VoidCallback onTap;
  final VoidCallback? onQuickComplete;
  final bool compact;

  Color _urgencyColor(TaskUrgency urgency) {
    switch (urgency) {
      case TaskUrgency.overdue:
        return AppTheme.statusOverdue;
      case TaskUrgency.dueSoon:
        return AppTheme.statusSoon;
      case TaskUrgency.upcoming:
        return AppTheme.statusOk;
      case TaskUrgency.onSignal:
        return AppTheme.sageSecondary;
    }
  }

  String _dueLabel() {
    if (evaluated.urgency == TaskUrgency.onSignal) {
      return 'Alleen op signaal';
    }
    final days = evaluated.daysUntilDue;
    final date = evaluated.nextDueDate;
    if (days == null || date == null) return evaluated.effectiveIntervalLabel;

    final formatted = DateFormat('d MMM yyyy', 'nl_NL').format(date);
    if (days < 0) {
      return '${days.abs()} d te laat ($formatted)';
    }
    if (days == 0) {
      return 'Vandaag gepland';
    }
    if (days <= 30) {
      return 'Over $days d ($formatted)';
    }
    return formatted;
  }

  @override
  Widget build(BuildContext context) {
    final task = evaluated.task;
    final urgencyColor = _urgencyColor(evaluated.urgency);
    final usageProgress = evaluated.usageProgress;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(compact ? 14 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: task.category.color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      task.category.icon,
                      color: task.category.color,
                      size: 21,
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
                                task.component,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: AppTheme.inkMuted,
                                ),
                              ),
                            ),
                            _StatusPill(
                              label: evaluated.urgency.label,
                              color: urgencyColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          task.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.inkDark,
                            height: 1.25,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  _MetaChip(
                    icon: Icons.schedule_rounded,
                    text: _dueLabel(),
                    highlightColor: evaluated.urgency == TaskUrgency.overdue
                        ? AppTheme.statusOverdue
                        : null,
                  ),
                  _MetaChip(
                    icon: task.performer.isDiy
                        ? Icons.person_outline_rounded
                        : Icons.engineering_outlined,
                    text: task.performer.label,
                  ),
                  if (task.warrantyRequired)
                    const _MetaChip(
                      icon: Icons.verified_user_outlined,
                      text: 'Garantie',
                      highlightColor: AppTheme.statusWarranty,
                    ),
                  if (evaluated.dynamicReason != null)
                    const _MetaChip(
                      icon: Icons.auto_awesome_rounded,
                      text: 'Aangepast',
                      highlightColor: AppTheme.forestPrimary,
                    ),
                ],
              ),
              if (usageProgress != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(99),
                        child: LinearProgressIndicator(
                          value: usageProgress,
                          minHeight: 7,
                          backgroundColor: AppTheme.warmCanvas,
                          color: usageProgress >= 0.85
                              ? AppTheme.statusSoon
                              : AppTheme.forestPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      '${evaluated.currentUsage.round()} / ${task.usageThreshold!.round()} ${task.usageUnit}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                  ],
                ),
              ],
              if (!compact && onQuickComplete != null) ...[
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      evaluated.effectiveIntervalLabel,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: onQuickComplete,
                      style: TextButton.styleFrom(
                        foregroundColor: AppTheme.forestPrimary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      icon: const Icon(Icons.check_circle_outline, size: 18),
                      label: const Text('Afvinken'),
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

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.icon,
    required this.text,
    this.highlightColor,
  });

  final IconData icon;
  final String text;
  final Color? highlightColor;

  @override
  Widget build(BuildContext context) {
    final fg = highlightColor ?? AppTheme.inkMuted;
    final bg = highlightColor != null
        ? highlightColor!.withValues(alpha: 0.10)
        : AppTheme.warmCanvas;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
