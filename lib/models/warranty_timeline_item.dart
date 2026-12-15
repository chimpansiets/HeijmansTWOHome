import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum WarrantyStatus {
  expired('Verlopen', AppTheme.statusOverdue),
  expiringSoon('Verloopt binnenkort', AppTheme.statusSoon),
  active('Actief', AppTheme.statusOk);

  const WarrantyStatus(this.label, this.color);

  final String label;
  final Color color;
}

enum WarrantySourceKind {
  installation('Installatie'),
  document('Document');

  const WarrantySourceKind(this.label);

  final String label;
}

class WarrantyTimelineItem {
  const WarrantyTimelineItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.sourceKind,
    required this.startDate,
    required this.endDate,
    required this.status,
    required this.daysRemaining,
    required this.progress,
    this.sourceId,
  });

  final String id;
  final String title;
  final String subtitle;
  final WarrantySourceKind sourceKind;
  final DateTime startDate;
  final DateTime endDate;
  final WarrantyStatus status;
  final int daysRemaining;
  final double progress;
  final String? sourceId;

  String get remainingLabel {
    if (daysRemaining < 0) {
      final overdue = daysRemaining.abs();
      return '$overdue ${overdue == 1 ? 'dag' : 'dagen'} verlopen';
    }
    if (daysRemaining == 0) {
      return 'Verloopt vandaag';
    }
    if (daysRemaining == 1) {
      return 'Nog 1 dag';
    }
    return 'Nog $daysRemaining dagen';
  }

  static WarrantyTimelineItem compute({
    required String id,
    required String title,
    required String subtitle,
    required WarrantySourceKind sourceKind,
    required DateTime startDate,
    required DateTime endDate,
    required int leadDays,
    required DateTime referenceDate,
    String? sourceId,
  }) {
    final today = DateTime(
      referenceDate.year,
      referenceDate.month,
      referenceDate.day,
    );
    final startDay = DateTime(startDate.year, startDate.month, startDate.day);
    final endDay = DateTime(endDate.year, endDate.month, endDate.day);

    final daysRemaining = endDay.difference(today).inDays;
    final WarrantyStatus status;
    if (daysRemaining < 0) {
      status = WarrantyStatus.expired;
    } else if (daysRemaining <= leadDays) {
      status = WarrantyStatus.expiringSoon;
    } else {
      status = WarrantyStatus.active;
    }

    final totalDays = endDay.difference(startDay).inDays;
    final elapsedDays = today.difference(startDay).inDays;
    final double progress;
    if (totalDays <= 0) {
      progress = daysRemaining < 0 ? 1.0 : 0.0;
    } else {
      progress = (elapsedDays / totalDays).clamp(0.0, 1.0);
    }

    return WarrantyTimelineItem(
      id: id,
      title: title,
      subtitle: subtitle,
      sourceKind: sourceKind,
      startDate: startDay,
      endDate: endDay,
      status: status,
      daysRemaining: daysRemaining,
      progress: progress,
      sourceId: sourceId,
    );
  }
}
