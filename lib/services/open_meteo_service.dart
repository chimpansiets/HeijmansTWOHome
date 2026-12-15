import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/home_profile.dart';
import '../models/maintenance_task.dart';
import '../models/weather_alert.dart';

class OpenMeteoException implements Exception {
  const OpenMeteoException(this.message);

  final String message;

  @override
  String toString() => 'OpenMeteoException: $message';
}

class OpenMeteoService {
  OpenMeteoService({
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final Duration timeout;

  static final RegExp _dutchPostcodePattern = RegExp(
    r'^(\d{4})\s*[a-zA-Z]{0,2}$',
  );

  /// Normalizes a Dutch postcode query like `3511 AB` or `3511ab` to `3511`,
  /// while keeping city/place queries trimmed as-is.
  static String normalizeQuery(String rawQuery) {
    final trimmed = rawQuery.trim();
    if (trimmed.isEmpty) return '';
    final match = _dutchPostcodePattern.firstMatch(trimmed);
    if (match != null) {
      return match.group(1)!;
    }
    return trimmed;
  }

  /// Resolves a Dutch postcode or city name via Open-Meteo Geocoding API.
  Future<List<WeatherLocationCandidate>> searchLocations(
    String rawQuery,
  ) async {
    final normalized = normalizeQuery(rawQuery);
    if (normalized.length < 2) {
      return const [];
    }

    final uri = Uri.https('geocoding-api.open-meteo.com', '/v1/search', {
      'name': normalized,
      'count': '5',
      'language': 'nl',
      'countryCode': 'NL',
    });

    final decoded = await _getJson(
      uri,
      errorContext: 'locatie opzoeken',
    );
    final results = decoded['results'] as List<dynamic>?;
    if (results == null || results.isEmpty) {
      return const [];
    }

    final candidates = <WeatherLocationCandidate>[];
    for (final item in results) {
      if (item is! Map<String, dynamic>) continue;
      final name = item['name'] as String?;
      final lat = (item['latitude'] as num?)?.toDouble();
      final lon = (item['longitude'] as num?)?.toDouble();
      if (name == null || lat == null || lon == null) continue;

      final postcodes = (item['postcodes'] as List<dynamic>?)
          ?.whereType<String>()
          .toList();
      String? matchedPostcode;
      if (postcodes != null && postcodes.isNotEmpty) {
        matchedPostcode = postcodes.firstWhere(
          (code) => code.startsWith(normalized),
          orElse: () => postcodes.first,
        );
      }

      candidates.add(
        WeatherLocationCandidate(
          name: name,
          admin1: item['admin1'] as String?,
          postcode: matchedPostcode,
          latitude: lat,
          longitude: lon,
        ),
      );
    }

    return candidates;
  }

  /// Fetches 28 past days + 4 forecast days of daily weather in a single call.
  Future<WeatherSnapshot> fetchWeatherSnapshot({
    required double latitude,
    required double longitude,
    String? locationName,
    DateTime? now,
  }) async {
    final uri = Uri.https('api.open-meteo.com', '/v1/forecast', {
      'latitude': latitude.toStringAsFixed(4),
      'longitude': longitude.toStringAsFixed(4),
      'timezone': 'Europe/Amsterdam',
      'past_days': '28',
      'forecast_days': '4',
      'daily':
          'temperature_2m_min,precipitation_sum,snowfall_sum,wind_gusts_10m_max',
    });

    final decoded = await _getJson(
      uri,
      errorContext: 'weergegevens ophalen',
    );
    final dailyRaw = decoded['daily'];
    if (dailyRaw is! Map<String, dynamic>) {
      throw const OpenMeteoException(
        'Onverwacht antwoord van Open-Meteo (geen daggegevens).',
      );
    }

    final times = (dailyRaw['time'] as List<dynamic>?) ?? const [];
    final minTemps =
        (dailyRaw['temperature_2m_min'] as List<dynamic>?) ?? const [];
    final precipSums =
        (dailyRaw['precipitation_sum'] as List<dynamic>?) ?? const [];
    final snowSums = (dailyRaw['snowfall_sum'] as List<dynamic>?) ?? const [];
    final windGusts =
        (dailyRaw['wind_gusts_10m_max'] as List<dynamic>?) ?? const [];

    final points = <DailyWeatherPoint>[];
    for (var i = 0; i < times.length; i++) {
      final rawDate = times[i];
      if (rawDate is! String) continue;
      final parsed = DateTime.tryParse(rawDate);
      if (parsed == null) continue;
      points.add(
        DailyWeatherPoint(
          date: DateTime(parsed.year, parsed.month, parsed.day),
          temperature2mMin: _doubleAt(minTemps, i),
          precipitationSum: _doubleAt(precipSums, i),
          snowfallSum: _doubleAt(snowSums, i),
          windGusts10mMax: _doubleAt(windGusts, i),
        ),
      );
    }

    points.sort((a, b) => a.date.compareTo(b.date));

    return WeatherSnapshot(
      fetchedAt: now ?? DateTime.now(),
      latitude: latitude,
      longitude: longitude,
      locationName: locationName,
      daily: points,
    );
  }

  Future<Map<String, dynamic>> _getJson(
    Uri uri, {
    required String errorContext,
  }) async {
    try {
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode != 200) {
        throw OpenMeteoException(
          'Fout bij $errorContext (HTTP ${response.statusCode}).',
        );
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! Map<String, dynamic>) {
        throw OpenMeteoException(
          'Ongeldig antwoord van Open-Meteo bij $errorContext.',
        );
      }
      return decoded;
    } on OpenMeteoException {
      rethrow;
    } on TimeoutException {
      throw OpenMeteoException(
        'Time-out bij $errorContext. Controleer je internetverbinding.',
      );
    } catch (_) {
      throw OpenMeteoException(
        'Kan geen verbinding maken met Open-Meteo bij $errorContext.',
      );
    }
  }

  static double? _doubleAt(List<dynamic> list, int index) {
    if (index < 0 || index >= list.length) return null;
    final value = list[index];
    return value is num ? value.toDouble() : null;
  }
}

/// Pure, deterministic weather trigger evaluator separated from HTTP transport.
class WeatherTriggerEvaluator {
  const WeatherTriggerEvaluator._();

  static const double stormWindGustThresholdKmh = 75.0;
  static const double snowfallThresholdCm = 2.0;
  static const double nightFrostThresholdCelsius = 0.0;
  static const double dryDayPrecipitationMaxMm = 2.0;
  static const int droughtConsecutiveDaysThreshold = 21;
  static const int droughtWateringSuppressionDays = 7;

  static const Set<int> frostSeasonMonths = {9, 10, 11, 12, 1, 2, 3};

  static List<WeatherAlert> evaluate({
    required WeatherSnapshot snapshot,
    required HomeProfile profile,
    required Map<String, List<MaintenanceLogEntry>> logsByTaskId,
    required Set<String> dismissedEventKeys,
    required DateTime now,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final alerts = <WeatherAlert>[];

    final stormAlert = _evaluateStormOrSnow(
      snapshot: snapshot,
      logs: logsByTaskId['heat_outdoor_clear'] ?? const [],
      dismissedEventKeys: dismissedEventKeys,
      today: today,
    );
    if (stormAlert != null) {
      alerts.add(stormAlert);
    }

    final frostAlert = _evaluateNightFrost(
      snapshot: snapshot,
      logs: logsByTaskId['ext_outdoor_tap'] ?? const [],
      dismissedEventKeys: dismissedEventKeys,
      today: today,
    );
    if (frostAlert != null) {
      alerts.add(frostAlert);
    }

    if (profile.hasSedumRoof) {
      final droughtAlert = _evaluateSedumDrought(
        snapshot: snapshot,
        logs: logsByTaskId['roof_sedum_watering'] ?? const [],
        dismissedEventKeys: dismissedEventKeys,
        today: today,
      );
      if (droughtAlert != null) {
        alerts.add(droughtAlert);
      }
    }

    return alerts;
  }

  static WeatherAlert? _evaluateStormOrSnow({
    required WeatherSnapshot snapshot,
    required List<MaintenanceLogEntry> logs,
    required Set<String> dismissedEventKeys,
    required DateTime today,
  }) {
    final windowStart = DateTime(today.year, today.month, today.day - 2);
    final matching = snapshot.daily.where((point) {
      final d = _dateOnly(point.date);
      if (d.isBefore(windowStart) || d.isAfter(today)) return false;
      final hasStorm =
          (point.windGusts10mMax ?? 0) >= stormWindGustThresholdKmh;
      final hasSnow = (point.snowfallSum ?? 0) >= snowfallThresholdCm;
      return hasStorm || hasSnow;
    }).toList();

    if (matching.isEmpty) return null;

    matching.sort((a, b) => a.date.compareTo(b.date));
    final anchorDate = _dateOnly(matching.last.date);
    final eventKey = 'storm_${_isoDate(anchorDate)}';

    if (dismissedEventKeys.contains(eventKey)) return null;

    final completedAfterEvent = logs.any(
      (entry) => !_dateOnly(entry.completedAt).isBefore(anchorDate),
    );
    if (completedAfterEvent) return null;

    double maxGust = 0;
    double maxSnow = 0;
    for (final point in matching) {
      final gust = point.windGusts10mMax ?? 0;
      if (gust > maxGust) maxGust = gust;
      final snow = point.snowfallSum ?? 0;
      if (snow > maxSnow) maxSnow = snow;
    }

    final triggeredByWind = maxGust >= stormWindGustThresholdKmh;
    final triggeredBySnow = maxSnow >= snowfallThresholdCm;

    late final String metricBadge;
    late final String summary;
    if (triggeredByWind && triggeredBySnow) {
      metricBadge = '${maxGust.round()} km/u';
      summary =
          'Windstoten tot ${maxGust.round()} km/u en ${_formatDutchDecimal(maxSnow)} cm sneeuw in de afgelopen 48 uur. Controleer of de buitenunit vrij is van blad en sneeuw.';
    } else if (triggeredByWind) {
      metricBadge = '${maxGust.round()} km/u';
      summary =
          'Windstoten tot ${maxGust.round()} km/u gemeten in de afgelopen 48 uur. Controleer of de buitenunit rondom 30–50 cm vrij is.';
    } else {
      metricBadge = '${_formatDutchDecimal(maxSnow)} cm sneeuw';
      summary =
          'Er viel ${_formatDutchDecimal(maxSnow)} cm sneeuw in de afgelopen 48 uur. Controleer of de luchtstroom van de buitenunit vrij blijft.';
    }

    return WeatherAlert(
      eventKey: eventKey,
      kind: WeatherAlertKind.stormOrSnow,
      title: WeatherAlertKind.stormOrSnow.label,
      summary: summary,
      metricBadge: metricBadge,
      actionLabel: 'Controleer buitenunit warmtepomp',
      relatedTaskId: 'heat_outdoor_clear',
      relatedSymptomId: 'sym_storm_snow',
      eventDate: anchorDate,
    );
  }

  static WeatherAlert? _evaluateNightFrost({
    required WeatherSnapshot snapshot,
    required List<MaintenanceLogEntry> logs,
    required Set<String> dismissedEventKeys,
    required DateTime today,
  }) {
    if (!frostSeasonMonths.contains(today.month)) return null;

    final windowEnd = DateTime(today.year, today.month, today.day + 3);
    final frostDays = snapshot.daily.where((point) {
      final d = _dateOnly(point.date);
      if (d.isBefore(today) || d.isAfter(windowEnd)) return false;
      final minTemp = point.temperature2mMin;
      return minTemp != null && minTemp <= nightFrostThresholdCelsius;
    }).toList();

    if (frostDays.isEmpty) return null;

    frostDays.sort((a, b) => a.date.compareTo(b.date));
    final anchorDate = _dateOnly(frostDays.first.date);
    final eventKey = 'frost_${_isoDate(anchorDate)}';

    if (dismissedEventKeys.contains(eventKey)) return null;

    final seasonStart = today.month >= 9
        ? DateTime(today.year, 9, 1)
        : DateTime(today.year - 1, 9, 1);
    final winterizedThisSeason = logs.any(
      (entry) => !_dateOnly(entry.completedAt).isBefore(seasonStart),
    );
    if (winterizedThisSeason) return null;

    var coldest = frostDays.first.temperature2mMin!;
    for (final point in frostDays) {
      final temp = point.temperature2mMin!;
      if (temp < coldest) coldest = temp;
    }

    final formattedTemp = '${_formatDutchDecimal(coldest)} °C';

    return WeatherAlert(
      eventKey: eventKey,
      kind: WeatherAlertKind.nightFrost,
      title: WeatherAlertKind.nightFrost.label,
      summary:
          'Binnen 72 uur wordt nachtvorst tot $formattedTemp verwacht. Sluit de buitenkraan af en tap deze af tegen kapotvriezen.',
      metricBadge: formattedTemp,
      actionLabel: 'Buitenkraan afsluiten vóór de vorst',
      relatedTaskId: 'ext_outdoor_tap',
      eventDate: anchorDate,
    );
  }

  static WeatherAlert? _evaluateSedumDrought({
    required WeatherSnapshot snapshot,
    required List<MaintenanceLogEntry> logs,
    required Set<String> dismissedEventKeys,
    required DateTime today,
  }) {
    final byDate = <DateTime, DailyWeatherPoint>{
      for (final point in snapshot.daily) _dateOnly(point.date): point,
    };

    var dryDays = 0;
    var cursor = DateTime(today.year, today.month, today.day - 1);
    while (true) {
      final point = byDate[cursor];
      if (point == null || point.precipitationSum == null) break;
      if (point.precipitationSum! >= dryDayPrecipitationMaxMm) break;
      dryDays++;
      cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
    }

    if (dryDays < droughtConsecutiveDaysThreshold) return null;

    // Anchor to the date the dry spell crossed the 21-day threshold so
    // dismissing once silences the same drought episode without silencing a future one.
    final drySpellStart = DateTime(
      today.year,
      today.month,
      today.day - dryDays,
    );
    final thresholdDate = DateTime(
      drySpellStart.year,
      drySpellStart.month,
      drySpellStart.day + droughtConsecutiveDaysThreshold - 1,
    );
    final eventKey = 'drought_${_isoDate(thresholdDate)}';

    if (dismissedEventKeys.contains(eventKey)) return null;

    final wateredRecently = logs.any((entry) {
      final logDay = _dateOnly(entry.completedAt);
      final diffDays = today.difference(logDay).inDays;
      return diffDays < droughtWateringSuppressionDays;
    });
    if (wateredRecently) return null;

    return WeatherAlert(
      eventKey: eventKey,
      kind: WeatherAlertKind.sedumDrought,
      title: WeatherAlertKind.sedumDrought.label,
      summary:
          'Al $dryDays aaneengesloten dagen minder dan 2 mm regen. Geef het sedumdak in de vroege ochtend of avond water.',
      metricBadge: '$dryDays dagen droog',
      actionLabel: 'Sedumdak gericht bewateren',
      relatedTaskId: 'roof_sedum_watering',
      relatedSymptomId: 'sym_sedum_drought',
      eventDate: thresholdDate,
    );
  }

  static DateTime _dateOnly(DateTime dt) =>
      DateTime(dt.year, dt.month, dt.day);

  static String _isoDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String _formatDutchDecimal(double value) {
    // Normalize -0.0 to 0.0 for clean Dutch formatting
    final normalized = value.abs() < 0.05 ? 0.0 : value;
    return normalized.toStringAsFixed(1).replaceAll('.', ',');
  }
}

/// Top-level pure convenience entry point matching the OpenSpec design signature.
List<WeatherAlert> evaluateWeatherTriggers({
  required WeatherSnapshot snapshot,
  required HomeProfile profile,
  required Map<String, List<MaintenanceLogEntry>> logsByTaskId,
  required Set<String> dismissedEventKeys,
  required DateTime now,
}) {
  return WeatherTriggerEvaluator.evaluate(
    snapshot: snapshot,
    profile: profile,
    logsByTaskId: logsByTaskId,
    dismissedEventKeys: dismissedEventKeys,
    now: now,
  );
}
