import 'package:material_ui/material_ui.dart';

enum WeatherAlertKind {
  stormOrSnow('Storm / sneeuwval', Icons.air_rounded),
  nightFrost('Nachtvorst op komst', Icons.ac_unit_rounded),
  sedumDrought('Langdurige droogte', Icons.wb_sunny_outlined);

  const WeatherAlertKind(this.label, this.icon);

  final String label;
  final IconData icon;
}

class WeatherAlert {
  const WeatherAlert({
    required this.eventKey,
    required this.kind,
    required this.title,
    required this.summary,
    required this.metricBadge,
    required this.actionLabel,
    required this.relatedTaskId,
    required this.eventDate,
    this.relatedSymptomId,
  });

  final String eventKey;
  final WeatherAlertKind kind;
  final String title;
  final String summary;
  final String metricBadge;
  final String actionLabel;
  final String relatedTaskId;
  final DateTime eventDate;
  final String? relatedSymptomId;

  Map<String, dynamic> toJson() => {
        'eventKey': eventKey,
        'kind': kind.name,
        'title': title,
        'summary': summary,
        'metricBadge': metricBadge,
        'actionLabel': actionLabel,
        'relatedTaskId': relatedTaskId,
        'eventDate': _formatIsoDate(eventDate),
        'relatedSymptomId': relatedSymptomId,
      };

  factory WeatherAlert.fromJson(Map<String, dynamic> json) {
    return WeatherAlert(
      eventKey: json['eventKey'] as String,
      kind: WeatherAlertKind.values.firstWhere(
        (e) => e.name == json['kind'],
        orElse: () => WeatherAlertKind.stormOrSnow,
      ),
      title: json['title'] as String,
      summary: json['summary'] as String,
      metricBadge: json['metricBadge'] as String,
      actionLabel: json['actionLabel'] as String,
      relatedTaskId: json['relatedTaskId'] as String,
      eventDate: _parseDateOnly(json['eventDate'] as String),
      relatedSymptomId: json['relatedSymptomId'] as String?,
    );
  }
}

class DailyWeatherPoint {
  const DailyWeatherPoint({
    required this.date,
    this.temperature2mMin,
    this.precipitationSum,
    this.snowfallSum,
    this.windGusts10mMax,
  });

  final DateTime date;
  final double? temperature2mMin;
  final double? precipitationSum;
  final double? snowfallSum;
  final double? windGusts10mMax;

  String get isoDate => _formatIsoDate(date);

  Map<String, dynamic> toJson() => {
        'date': isoDate,
        'temperature2mMin': temperature2mMin,
        'precipitationSum': precipitationSum,
        'snowfallSum': snowfallSum,
        'windGusts10mMax': windGusts10mMax,
      };

  factory DailyWeatherPoint.fromJson(Map<String, dynamic> json) {
    return DailyWeatherPoint(
      date: _parseDateOnly(json['date'] as String),
      temperature2mMin: (json['temperature2mMin'] as num?)?.toDouble(),
      precipitationSum: (json['precipitationSum'] as num?)?.toDouble(),
      snowfallSum: (json['snowfallSum'] as num?)?.toDouble(),
      windGusts10mMax: (json['windGusts10mMax'] as num?)?.toDouble(),
    );
  }
}

class WeatherSnapshot {
  const WeatherSnapshot({
    required this.fetchedAt,
    required this.latitude,
    required this.longitude,
    required this.daily,
    this.locationName,
  });

  final DateTime fetchedAt;
  final double latitude;
  final double longitude;
  final String? locationName;
  final List<DailyWeatherPoint> daily;

  bool isStale({
    DateTime? now,
    Duration ttl = const Duration(hours: 6),
  }) {
    final reference = now ?? DateTime.now();
    return reference.difference(fetchedAt) >= ttl;
  }

  Map<String, dynamic> toJson() => {
        'fetchedAt': fetchedAt.toIso8601String(),
        'latitude': latitude,
        'longitude': longitude,
        'locationName': locationName,
        'daily': daily.map((e) => e.toJson()).toList(),
      };

  factory WeatherSnapshot.fromJson(Map<String, dynamic> json) {
    return WeatherSnapshot(
      fetchedAt: DateTime.parse(json['fetchedAt'] as String),
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      locationName: json['locationName'] as String?,
      daily: ((json['daily'] as List<dynamic>?) ?? const [])
          .map(
            (item) => DailyWeatherPoint.fromJson(item as Map<String, dynamic>),
          )
          .toList(),
    );
  }
}

class WeatherLocationCandidate {
  const WeatherLocationCandidate({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.admin1,
    this.postcode,
  });

  final String name;
  final double latitude;
  final double longitude;
  final String? admin1;
  final String? postcode;

  String get displayLabel {
    final parts = <String>[name];
    if (admin1 != null &&
        admin1!.trim().isNotEmpty &&
        admin1!.trim().toLowerCase() != name.trim().toLowerCase()) {
      parts.add(admin1!.trim());
    }
    if (postcode != null && postcode!.trim().isNotEmpty) {
      return '${parts.join(', ')} (${postcode!.trim()})';
    }
    return parts.join(', ');
  }
}

String _formatIsoDate(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

DateTime _parseDateOnly(String raw) {
  final parsed = DateTime.parse(raw);
  return DateTime(parsed.year, parsed.month, parsed.day);
}
