import 'package:material_ui/material_ui.dart';

import '../models/weather_alert.dart';
import '../theme/app_theme.dart';

class WeatherAlertCard extends StatelessWidget {
  const WeatherAlertCard({
    super.key,
    required this.alert,
    required this.onTap,
    required this.onDismiss,
  });

  final WeatherAlert alert;
  final VoidCallback onTap;
  final VoidCallback onDismiss;

  Color get _accentColor => switch (alert.kind) {
        WeatherAlertKind.stormOrSnow => AppTheme.terracottaAccent,
        WeatherAlertKind.nightFrost => AppTheme.terracottaAccent,
        WeatherAlertKind.sedumDrought => AppTheme.statusSoon,
      };

  @override
  Widget build(BuildContext context) {
    final accent = _accentColor;
    return Material(
      key: ValueKey('weather_alert_${alert.eventKey}'),
      color: accent.withValues(alpha: 0.11),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: accent.withValues(alpha: 0.34)),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                margin: const EdgeInsets.only(top: 2),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(alert.kind.icon, color: accent, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          alert.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: AppTheme.inkDark,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            alert.metricBadge,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      alert.summary,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppTheme.inkDark.withValues(alpha: 0.82),
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            alert.actionLabel,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: accent,
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 16,
                          color: accent,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey('dismiss_weather_alert_${alert.eventKey}'),
                tooltip: 'Melding negeren',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.close_rounded,
                  size: 18,
                  color: AppTheme.inkDark.withValues(alpha: 0.65),
                ),
                onPressed: onDismiss,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
