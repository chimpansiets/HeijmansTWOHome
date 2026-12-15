import 'package:material_ui/material_ui.dart';

import '../models/symptom_trigger.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';
import 'task_detail_sheet.dart';

Future<void> showSymptomSheet(
  BuildContext context, {
  required HomeController controller,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.warmCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) {
      final activeSymptoms = defaultSymptomTriggers
          .where((s) => controller.findTaskById(s.relatedTaskId) != null)
          .toList();

      return DraggableScrollableSheet(
        initialChildSize: 0.78,
        minChildSize: 0.5,
        maxChildSize: 0.92,
        expand: false,
        builder: (context, scrollController) {
          return ListView(
            controller: scrollController,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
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
                'Signaal of symptoom melden',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.inkDark,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Merk je iets op aan je woning of installaties? Kies het symptoom om direct de juiste onderhoudstaak en tips te openen.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppTheme.inkMuted,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 16),
              ...activeSymptoms.map((symptom) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        Navigator.of(context).pop();
                        showTaskDetailSheet(
                          context,
                          controller: controller,
                          taskId: symptom.relatedTaskId,
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: AppTheme.terracottaAccent.withValues(
                                  alpha: 0.13,
                                ),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                symptom.icon,
                                color: AppTheme.terracottaAccent,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    symptom.label,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.inkDark,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    symptom.description,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppTheme.inkMuted,
                                      height: 1.35,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 14,
                                        color: AppTheme.forestPrimary,
                                      ),
                                      const SizedBox(width: 4),
                                      Expanded(
                                        child: Text(
                                          symptom.actionSummary,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.forestPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ],
          );
        },
      );
    },
  );
}
