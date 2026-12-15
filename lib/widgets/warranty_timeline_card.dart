import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/warranty_timeline_item.dart';
import '../theme/app_theme.dart';

class WarrantyTimelineCard extends StatefulWidget {
  const WarrantyTimelineCard({
    super.key,
    required this.items,
    this.initiallyExpanded = true,
  });

  final List<WarrantyTimelineItem> items;
  final bool initiallyExpanded;

  @override
  State<WarrantyTimelineCard> createState() => _WarrantyTimelineCardState();
}

class _WarrantyTimelineCardState extends State<WarrantyTimelineCard> {
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM yyyy', 'nl_NL');
    final expiringCount = widget.items
        .where((i) => i.status == WarrantyStatus.expiringSoon)
        .length;
    final expiredCount = widget.items
        .where((i) => i.status == WarrantyStatus.expired)
        .length;

    final String summaryText;
    if (widget.items.isEmpty) {
      summaryText = 'Nog geen garantietermijnen vastgelegd';
    } else if (expiringCount > 0) {
      summaryText =
          '$expiringCount verloopt binnenkort • ${widget.items.length} totaal';
    } else if (expiredCount > 0) {
      summaryText = '$expiredCount verlopen • ${widget.items.length} totaal';
    } else {
      summaryText = '${widget.items.length} garanties actief';
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: AppTheme.statusWarranty.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.verified_user_outlined,
                      size: 20,
                      color: AppTheme.statusWarranty,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Garantie-tijdlijn',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AppTheme.inkDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          summaryText,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: expiringCount > 0
                                ? FontWeight.w600
                                : FontWeight.w400,
                            color: expiringCount > 0
                                ? AppTheme.statusSoon
                                : AppTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _expanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: AppTheme.inkMuted,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded) ...[
            const Divider(height: 1),
            if (widget.items.isEmpty)
              const Padding(
                padding: EdgeInsets.all(14),
                child: Text(
                  'Voeg een garantie-einddatum toe aan een document of stel je opleverdatum in om garanties te volgen.',
                  style: TextStyle(fontSize: 12.5, color: AppTheme.inkMuted),
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                child: Column(
                  children: [
                    for (var i = 0; i < widget.items.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      _WarrantyTimelineRow(
                        item: widget.items[i],
                        dateFmt: dateFmt,
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _WarrantyTimelineRow extends StatelessWidget {
  const _WarrantyTimelineRow({required this.item, required this.dateFmt});

  final WarrantyTimelineItem item;
  final DateFormat dateFmt;

  @override
  Widget build(BuildContext context) {
    final statusColor = item.status.color;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                item.title,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.inkDark,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                item.status.label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: statusColor,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Row(
          children: [
            Expanded(
              child: Text(
                '${item.subtitle} • t/m ${dateFmt.format(item.endDate)}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppTheme.inkMuted,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              item.remainingLabel,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: statusColor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: item.progress,
            minHeight: 7,
            color: statusColor,
            backgroundColor: statusColor.withValues(alpha: 0.14),
          ),
        ),
      ],
    );
  }
}
