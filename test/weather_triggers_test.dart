import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:heijmans_two_home/main.dart';
import 'package:heijmans_two_home/models/home_profile.dart';
import 'package:heijmans_two_home/models/maintenance_task.dart';
import 'package:heijmans_two_home/models/weather_alert.dart';
import 'package:heijmans_two_home/services/home_repository.dart';
import 'package:heijmans_two_home/services/open_meteo_service.dart';
import 'package:heijmans_two_home/state/home_controller.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('nl_NL');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('HomeProfile weather location serialization', () {
    test('loads legacy profile JSON without weather fields safely', () {
      final legacyJson = {
        'hasCompletedOnboarding': true,
        'homeName': 'Kavel 12',
        'address': 'Eikenlaan 4',
        'deliveryDate': DateTime(2025, 6, 1).toIso8601String(),
        'waterHardnessDh': 7.5,
        'nearBusyRoad': false,
        'manyTreesNearby': true,
        'heatingType': 'allElectricHeatPump',
        'hasWtw': true,
        'hasSolarPanels': true,
        'hasQuooker': false,
        'hasQuookerCube': false,
        'hasWaterSoftener': false,
        'hasSedumRoof': true,
        'hasGarageDoor': false,
        'hasVve': false,
        'hasLargeFgasSystem': false,
        'bundleSeasonalReminders': true,
        'warrantyLeadDays': 30,
        'monthlySmokeAlarmReminder': true,
      };

      final profile = HomeProfile.fromJson(legacyJson);
      expect(profile.postcode, isNull);
      expect(profile.locationName, isNull);
      expect(profile.latitude, isNull);
      expect(profile.longitude, isNull);
      expect(profile.weatherAlertsEnabled, isFalse);
      expect(profile.hasWeatherLocation, isFalse);
    });

    test('round-trips weather location fields via toJson / fromJson', () {
      final profile = HomeProfile.initial().copyWith(
        postcode: '3511 AB',
        locationName: 'Utrecht',
        latitude: 52.0907,
        longitude: 5.1214,
        weatherAlertsEnabled: true,
      );

      final roundTripped = HomeProfile.fromJson(profile.toJson());
      expect(roundTripped.postcode, '3511 AB');
      expect(roundTripped.locationName, 'Utrecht');
      expect(roundTripped.latitude, closeTo(52.0907, 0.0001));
      expect(roundTripped.longitude, closeTo(5.1214, 0.0001));
      expect(roundTripped.weatherAlertsEnabled, isTrue);
      expect(roundTripped.hasWeatherLocation, isTrue);

      final cleared = roundTripped.copyWith(clearWeatherLocation: true);
      expect(cleared.postcode, isNull);
      expect(cleared.locationName, isNull);
      expect(cleared.latitude, isNull);
      expect(cleared.longitude, isNull);
      expect(cleared.hasWeatherLocation, isFalse);
    });
  });

  group('WeatherAlert & WeatherSnapshot serialization', () {
    test('round-trips WeatherAlert, DailyWeatherPoint, and WeatherSnapshot', () {
      final alert = WeatherAlert(
        eventKey: 'storm_2026-11-12',
        kind: WeatherAlertKind.stormOrSnow,
        title: 'Storm / sneeuwval',
        summary: 'Windstoten tot 82 km/u gemeten.',
        metricBadge: '82 km/u',
        actionLabel: 'Controleer buitenunit warmtepomp',
        relatedTaskId: 'heat_outdoor_clear',
        relatedSymptomId: 'sym_storm_snow',
        eventDate: DateTime(2026, 11, 12),
      );

      final alertRoundTrip = WeatherAlert.fromJson(alert.toJson());
      expect(alertRoundTrip.eventKey, 'storm_2026-11-12');
      expect(alertRoundTrip.kind, WeatherAlertKind.stormOrSnow);
      expect(alertRoundTrip.title, alert.title);
      expect(alertRoundTrip.summary, alert.summary);
      expect(alertRoundTrip.metricBadge, '82 km/u');
      expect(alertRoundTrip.actionLabel, alert.actionLabel);
      expect(alertRoundTrip.relatedTaskId, 'heat_outdoor_clear');
      expect(alertRoundTrip.relatedSymptomId, 'sym_storm_snow');
      expect(alertRoundTrip.eventDate, DateTime(2026, 11, 12));

      final snapshot = WeatherSnapshot(
        fetchedAt: DateTime(2026, 11, 13, 8, 30),
        latitude: 52.0907,
        longitude: 5.1214,
        locationName: 'Utrecht',
        daily: [
          DailyWeatherPoint(
            date: DateTime(2026, 11, 12),
            temperature2mMin: 3.2,
            precipitationSum: 14.5,
            snowfallSum: 0.0,
            windGusts10mMax: 82.4,
          ),
          DailyWeatherPoint(
            date: DateTime(2026, 11, 13),
            temperature2mMin: -1.5,
            precipitationSum: 0.0,
            snowfallSum: 2.5,
            windGusts10mMax: 42.0,
          ),
        ],
      );

      final snapshotRoundTrip = WeatherSnapshot.fromJson(snapshot.toJson());
      expect(snapshotRoundTrip.fetchedAt, snapshot.fetchedAt);
      expect(snapshotRoundTrip.latitude, closeTo(52.0907, 0.0001));
      expect(snapshotRoundTrip.longitude, closeTo(5.1214, 0.0001));
      expect(snapshotRoundTrip.locationName, 'Utrecht');
      expect(snapshotRoundTrip.daily, hasLength(2));
      expect(snapshotRoundTrip.daily.first.isoDate, '2026-11-12');
      expect(snapshotRoundTrip.daily.first.windGusts10mMax, 82.4);
      expect(snapshotRoundTrip.daily.last.temperature2mMin, -1.5);
      expect(snapshotRoundTrip.daily.last.snowfallSum, 2.5);
      expect(
        snapshotRoundTrip.isStale(now: DateTime(2026, 11, 13, 14, 29)),
        isFalse,
      );
      expect(
        snapshotRoundTrip.isStale(now: DateTime(2026, 11, 13, 14, 30)),
        isTrue,
      );
    });
  });

  group('OpenMeteoService with mocked http.Client', () {
    test('normalizes Dutch postcode 3511 AB to 3511 and parses candidates', () async {
      Uri? capturedUri;
      final client = MockClient((request) async {
        capturedUri = request.url;
        return http.Response(
          jsonEncode({
            'results': [
              {
                'name': 'Utrecht',
                'admin1': 'Utrecht',
                'latitude': 52.0907,
                'longitude': 5.1214,
                'postcodes': ['3511', '3512'],
              },
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = OpenMeteoService(client: client);
      final candidates = await service.searchLocations('3511 AB');

      expect(capturedUri, isNotNull);
      expect(capturedUri!.host, 'geocoding-api.open-meteo.com');
      expect(capturedUri!.queryParameters['name'], '3511');
      expect(capturedUri!.queryParameters['countryCode'], 'NL');
      expect(capturedUri!.queryParameters['language'], 'nl');
      expect(candidates, hasLength(1));
      expect(candidates.first.name, 'Utrecht');
      expect(candidates.first.postcode, '3511');
      expect(candidates.first.latitude, closeTo(52.0907, 0.0001));
    });

    test('returns empty list when geocoding has no matches', () async {
      final client = MockClient((_) async {
        return http.Response(jsonEncode({'generationtime_ms': 0.4}), 200);
      });

      final service = OpenMeteoService(client: client);
      final candidates = await service.searchLocations('Onbekenddorp');
      expect(candidates, isEmpty);
    });

    test('fetches daily weather with past_days=28 and forecast_days=4 in one call', () async {
      var requestCount = 0;
      Uri? capturedUri;
      final client = MockClient((request) async {
        requestCount++;
        capturedUri = request.url;
        return http.Response(
          jsonEncode({
            'daily': {
              'time': ['2026-11-11', '2026-11-12', '2026-11-13'],
              'temperature_2m_min': [4.1, 1.0, -2.5],
              'precipitation_sum': [0.2, 8.5, 0.0],
              'snowfall_sum': [0.0, 0.0, 2.4],
              'wind_gusts_10m_max': [35.0, 82.0, 41.0],
            },
          }),
          200,
        );
      });

      final service = OpenMeteoService(client: client);
      final now = DateTime(2026, 11, 12, 9, 0);
      final snapshot = await service.fetchWeatherSnapshot(
        latitude: 52.0907,
        longitude: 5.1214,
        locationName: 'Utrecht',
        now: now,
      );

      expect(requestCount, 1);
      expect(capturedUri!.host, 'api.open-meteo.com');
      expect(capturedUri!.queryParameters['past_days'], '28');
      expect(capturedUri!.queryParameters['forecast_days'], '4');
      expect(capturedUri!.queryParameters['timezone'], 'Europe/Amsterdam');
      expect(
        capturedUri!.queryParameters['daily'],
        'temperature_2m_min,precipitation_sum,snowfall_sum,wind_gusts_10m_max',
      );
      expect(snapshot.fetchedAt, now);
      expect(snapshot.locationName, 'Utrecht');
      expect(snapshot.daily, hasLength(3));
      expect(snapshot.daily[1].windGusts10mMax, 82.0);
      expect(snapshot.daily[2].temperature2mMin, -2.5);
      expect(snapshot.daily[2].snowfallSum, 2.4);
    });

    test('throws OpenMeteoException on HTTP error and timeout', () async {
      final errorClient = MockClient((_) async => http.Response('error', 503));
      final errorService = OpenMeteoService(client: errorClient);
      await expectLater(
        errorService.fetchWeatherSnapshot(latitude: 52.09, longitude: 5.12),
        throwsA(isA<OpenMeteoException>()),
      );

      final slowClient = MockClient((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return http.Response('{}', 200);
      });
      final timeoutService = OpenMeteoService(
        client: slowClient,
        timeout: const Duration(milliseconds: 15),
      );
      await expectLater(
        timeoutService.searchLocations('Utrecht'),
        throwsA(isA<OpenMeteoException>()),
      );
    });
  });

  group('WeatherTriggerEvaluator / evaluateWeatherTriggers', () {
    MaintenanceLogEntry logOn(DateTime date) => MaintenanceLogEntry(
          id: 'log_${date.millisecondsSinceEpoch}',
          completedAt: date,
          performedBy: 'Bewoner',
        );

    WeatherSnapshot snapshotWith(List<DailyWeatherPoint> daily, DateTime now) =>
        WeatherSnapshot(
          fetchedAt: now,
          latitude: 52.0907,
          longitude: 5.1214,
          locationName: 'Utrecht',
          daily: daily,
        );

    test('triggers storm alert for >= 75 km/h gust in past 48h and respects completion & dismissal', () {
      final now = DateTime(2026, 11, 13, 10, 0);
      final profile = HomeProfile.initial().copyWith(
        weatherAlertsEnabled: true,
      );
      final snapshot = snapshotWith([
        DailyWeatherPoint(
          date: DateTime(2026, 11, 10),
          windGusts10mMax: 90.0, // 3 days ago -> outside 48h window
        ),
        DailyWeatherPoint(
          date: DateTime(2026, 11, 12),
          windGusts10mMax: 82.0,
        ),
      ], now);

      // Completed 14 days ago -> still triggers
      final alerts = evaluateWeatherTriggers(
        snapshot: snapshot,
        profile: profile,
        logsByTaskId: {
          'heat_outdoor_clear': [logOn(DateTime(2026, 10, 30))],
        },
        dismissedEventKeys: const {},
        now: now,
      );

      expect(alerts, hasLength(1));
      expect(alerts.first.kind, WeatherAlertKind.stormOrSnow);
      expect(alerts.first.eventKey, 'storm_2026-11-12');
      expect(alerts.first.relatedTaskId, 'heat_outdoor_clear');
      expect(alerts.first.relatedSymptomId, 'sym_storm_snow');
      expect(alerts.first.metricBadge, '82 km/u');

      // Completed after event -> suppressed
      final afterCompletion = evaluateWeatherTriggers(
        snapshot: snapshot,
        profile: profile,
        logsByTaskId: {
          'heat_outdoor_clear': [logOn(DateTime(2026, 11, 13, 9, 0))],
        },
        dismissedEventKeys: const {},
        now: now,
      );
      expect(afterCompletion, isEmpty);

      // Dismissed by eventKey -> suppressed
      final afterDismiss = evaluateWeatherTriggers(
        snapshot: snapshot,
        profile: profile,
        logsByTaskId: const {},
        dismissedEventKeys: const {'storm_2026-11-12'},
        now: now,
      );
      expect(afterDismiss, isEmpty);

      // Below threshold (74.9 km/h and 1.9 cm snow) -> no alert
      final belowThreshold = evaluateWeatherTriggers(
        snapshot: snapshotWith([
          DailyWeatherPoint(
            date: DateTime(2026, 11, 12),
            windGusts10mMax: 74.9,
            snowfallSum: 1.9,
          ),
        ], now),
        profile: profile,
        logsByTaskId: const {},
        dismissedEventKeys: const {},
        now: now,
      );
      expect(belowThreshold, isEmpty);
    });

    test('triggers storm/snow alert for >= 2.0 cm snowfall in past 48h', () {
      final now = DateTime(2026, 1, 10, 9, 0);
      final profile = HomeProfile.initial();
      final alerts = WeatherTriggerEvaluator.evaluate(
        snapshot: snapshotWith([
          DailyWeatherPoint(
            date: DateTime(2026, 1, 9),
            snowfallSum: 2.5,
            windGusts10mMax: 30.0,
          ),
        ], now),
        profile: profile,
        logsByTaskId: const {},
        dismissedEventKeys: const {},
        now: now,
      );

      expect(alerts, hasLength(1));
      expect(alerts.first.kind, WeatherAlertKind.stormOrSnow);
      expect(alerts.first.eventKey, 'storm_2026-01-09');
      expect(alerts.first.metricBadge, '2,5 cm sneeuw');
    });

    test('triggers night frost <= 0 C in next 72h during Sep-Mar and suppresses when winterized', () {
      final novNow = DateTime(2026, 11, 18, 8, 0);
      final profile = HomeProfile.initial();
      final frostSnapshot = snapshotWith([
        DailyWeatherPoint(date: DateTime(2026, 11, 18), temperature2mMin: 2.0),
        DailyWeatherPoint(date: DateTime(2026, 11, 20), temperature2mMin: -2.5),
      ], novNow);

      final alerts = evaluateWeatherTriggers(
        snapshot: frostSnapshot,
        profile: profile,
        logsByTaskId: {
          // Previous season completion does NOT suppress this season
          'ext_outdoor_tap': [logOn(DateTime(2025, 11, 10))],
        },
        dismissedEventKeys: const {},
        now: novNow,
      );

      expect(alerts, hasLength(1));
      expect(alerts.first.kind, WeatherAlertKind.nightFrost);
      expect(alerts.first.eventKey, 'frost_2026-11-20');
      expect(alerts.first.relatedTaskId, 'ext_outdoor_tap');
      expect(alerts.first.metricBadge, '-2,5 °C');

      // Completed on 1 Nov of current season -> suppressed
      final winterized = evaluateWeatherTriggers(
        snapshot: frostSnapshot,
        profile: profile,
        logsByTaskId: {
          'ext_outdoor_tap': [logOn(DateTime(2026, 11, 1))],
        },
        dismissedEventKeys: const {},
        now: novNow,
      );
      expect(winterized, isEmpty);

      // Still suppressed in January for same autumn/winter season
      final janNow = DateTime(2027, 1, 15, 8, 0);
      final janWinterized = evaluateWeatherTriggers(
        snapshot: snapshotWith([
          DailyWeatherPoint(date: DateTime(2027, 1, 16), temperature2mMin: -4.0),
        ], janNow),
        profile: profile,
        logsByTaskId: {
          'ext_outdoor_tap': [logOn(DateTime(2026, 11, 1))],
        },
        dismissedEventKeys: const {},
        now: janNow,
      );
      expect(janWinterized, isEmpty);

      // Outside Sep-Mar (May) -> suppressed even if <= 0 C
      final mayNow = DateTime(2026, 5, 4, 8, 0);
      final mayAlerts = evaluateWeatherTriggers(
        snapshot: snapshotWith([
          DailyWeatherPoint(date: DateTime(2026, 5, 5), temperature2mMin: -0.5),
        ], mayNow),
        profile: profile,
        logsByTaskId: const {},
        dismissedEventKeys: const {},
        now: mayNow,
      );
      expect(mayAlerts, isEmpty);
    });

    test('triggers sedum drought >= 21 dry days only when hasSedumRoof and not watered within 7d', () {
      final now = DateTime(2026, 7, 28, 12, 0);
      final dry23Days = List.generate(
        23,
        (i) => DailyWeatherPoint(
          date: DateTime(2026, 7, 28 - 23 + i),
          precipitationSum: 0.4,
        ),
      );
      final snapshot = snapshotWith(dry23Days, now);
      final withSedum = HomeProfile.initial().copyWith(hasSedumRoof: true);
      final withoutSedum = HomeProfile.initial().copyWith(hasSedumRoof: false);

      final alerts = evaluateWeatherTriggers(
        snapshot: snapshot,
        profile: withSedum,
        logsByTaskId: const {},
        dismissedEventKeys: const {},
        now: now,
      );
      expect(alerts, hasLength(1));
      expect(alerts.first.kind, WeatherAlertKind.sedumDrought);
      expect(alerts.first.relatedTaskId, 'roof_sedum_watering');
      expect(alerts.first.relatedSymptomId, 'sym_sedum_drought');
      expect(alerts.first.metricBadge, '23 dagen droog');

      // Dismissing silences same dry spell even the next day
      final nextDay = DateTime(2026, 7, 29, 12, 0);
      final dry24Days = [
        ...dry23Days,
        DailyWeatherPoint(date: DateTime(2026, 7, 28), precipitationSum: 0.0),
      ];
      final dismissedNextDay = evaluateWeatherTriggers(
        snapshot: snapshotWith(dry24Days, nextDay),
        profile: withSedum,
        logsByTaskId: const {},
        dismissedEventKeys: {alerts.first.eventKey},
        now: nextDay,
      );
      expect(dismissedNextDay, isEmpty);

      // No sedum roof -> suppressed
      expect(
        evaluateWeatherTriggers(
          snapshot: snapshot,
          profile: withoutSedum,
          logsByTaskId: const {},
          dismissedEventKeys: const {},
          now: now,
        ),
        isEmpty,
      );

      // Watered 3 days ago -> suppressed; watered 7 days ago -> triggers again
      expect(
        evaluateWeatherTriggers(
          snapshot: snapshot,
          profile: withSedum,
          logsByTaskId: {
            'roof_sedum_watering': [logOn(DateTime(2026, 7, 25))],
          },
          dismissedEventKeys: const {},
          now: now,
        ),
        isEmpty,
      );
      expect(
        evaluateWeatherTriggers(
          snapshot: snapshot,
          profile: withSedum,
          logsByTaskId: {
            'roof_sedum_watering': [logOn(DateTime(2026, 7, 21))],
          },
          dismissedEventKeys: const {},
          now: now,
        ),
        hasLength(1),
      );

      // 20 dry days (or >= 2.0 mm rain breaking streak) -> no alert
      final dry20Days = dry23Days.sublist(3);
      expect(
        evaluateWeatherTriggers(
          snapshot: snapshotWith(dry20Days, now),
          profile: withSedum,
          logsByTaskId: const {},
          dismissedEventKeys: const {},
          now: now,
        ),
        isEmpty,
      );
    });
  });

  group('HomeRepository weather persistence', () {
    test('loads legacy persisted JSON without weatherSnapshot or dismissedWeatherEventKeys', () async {
      final legacyPayload = {
        'profile': HomeProfile.initial().toJson()
          ..remove('postcode')
          ..remove('locationName')
          ..remove('latitude')
          ..remove('longitude')
          ..remove('weatherAlertsEnabled'),
        'logsByTaskId': <String, dynamic>{},
        'usageByTaskId': <String, dynamic>{},
        'customTasks': <dynamic>[],
        'dossierDocuments': <dynamic>[],
        'installations': <dynamic>[],
      };
      SharedPreferences.setMockInitialValues({
        'heijmans_two_home_state_v1': jsonEncode(legacyPayload),
      });

      final repo = HomeRepository();
      final loaded = await repo.load();
      expect(loaded, isNotNull);
      expect(loaded!.weatherSnapshot, isNull);
      expect(loaded.dismissedWeatherEventKeys, isEmpty);
      expect(loaded.profile.weatherAlertsEnabled, isFalse);
    });

    test('saves and reloads weatherSnapshot and dismissedWeatherEventKeys', () async {
      final repo = HomeRepository();
      final snapshot = WeatherSnapshot(
        fetchedAt: DateTime(2026, 11, 13, 10, 0),
        latitude: 52.0907,
        longitude: 5.1214,
        locationName: 'Utrecht',
        daily: [
          DailyWeatherPoint(
            date: DateTime(2026, 11, 12),
            windGusts10mMax: 84.0,
          ),
        ],
      );

      await repo.save(
        PersistedHomeState(
          profile: HomeProfile.initial().copyWith(
            postcode: '3511 AB',
            locationName: 'Utrecht',
            latitude: 52.0907,
            longitude: 5.1214,
            weatherAlertsEnabled: true,
          ),
          logsByTaskId: const {},
          usageByTaskId: const {},
          customTasks: const [],
          dossierDocuments: const [],
          installations: const [],
          weatherSnapshot: snapshot,
          dismissedWeatherEventKeys: const ['storm_2026-11-12'],
        ),
      );

      final reloaded = await repo.load();
      expect(reloaded, isNotNull);
      expect(reloaded!.weatherSnapshot, isNotNull);
      expect(reloaded.weatherSnapshot!.locationName, 'Utrecht');
      expect(reloaded.weatherSnapshot!.daily.single.windGusts10mMax, 84.0);
      expect(reloaded.dismissedWeatherEventKeys, ['storm_2026-11-12']);
    });
  });

  group('HomeController weather alert lifecycle', () {
    test('respects 6h TTL, supports force refresh, and clears storm alert upon completeTask', () async {
      var now = DateTime(2026, 11, 13, 9, 0);
      var fetchCount = 0;

      final client = MockClient((request) async {
        fetchCount++;
        return http.Response(
          jsonEncode({
            'daily': {
              'time': ['2026-11-12', '2026-11-13'],
              'temperature_2m_min': [4.0, 3.0],
              'precipitation_sum': [12.0, 1.0],
              'snowfall_sum': [0.0, 0.0],
              'wind_gusts_10m_max': [82.0, 30.0],
            },
          }),
          200,
        );
      });

      final controller = HomeController(
        weatherService: OpenMeteoService(client: client),
        clock: () => now,
      );
      await controller.init();
      await controller.setWeatherLocation(
        postcode: '3511 AB',
        locationName: 'Utrecht',
        latitude: 52.0907,
        longitude: 5.1214,
        enableAlerts: true,
      );

      expect(fetchCount, 1);
      expect(controller.activeWeatherAlerts, hasLength(1));
      expect(
        controller.activeWeatherAlerts.first.relatedTaskId,
        'heat_outdoor_clear',
      );

      // 3 hours later -> within 6h TTL -> no extra network fetch
      now = now.add(const Duration(hours: 3));
      await controller.refreshWeatherAlerts(force: false);
      expect(fetchCount, 1);

      // force: true -> fetches immediately
      await controller.refreshWeatherAlerts(force: true);
      expect(fetchCount, 2);

      // 6 hours later -> stale -> fetches again
      now = now.add(const Duration(hours: 6));
      await controller.refreshWeatherAlerts(force: false);
      expect(fetchCount, 3);

      // Completing heat_outdoor_clear immediately clears the active storm alert
      await controller.completeTask(
        taskId: 'heat_outdoor_clear',
        performedBy: 'Bewoner',
        completedAt: now,
      );
      expect(controller.activeWeatherAlerts, isEmpty);
    });

    test('dismisses alerts persistently, hides when disabled, and preserves cache offline', () async {
      final now = DateTime(2026, 11, 18, 9, 0);
      var networkFails = false;
      var fetchCount = 0;

      final client = MockClient((request) async {
        fetchCount++;
        if (networkFails) {
          return http.Response('offline', 503);
        }
        return http.Response(
          jsonEncode({
            'daily': {
              'time': ['2026-11-18', '2026-11-19'],
              'temperature_2m_min': [1.0, -2.5],
              'precipitation_sum': [0.0, 0.0],
              'snowfall_sum': [0.0, 0.0],
              'wind_gusts_10m_max': [25.0, 20.0],
            },
          }),
          200,
        );
      });

      final controller = HomeController(
        weatherService: OpenMeteoService(client: client),
        clock: () => now,
      );
      await controller.init();
      await controller.setWeatherLocation(
        locationName: 'Utrecht',
        latitude: 52.0907,
        longitude: 5.1214,
      );
      expect(controller.activeWeatherAlerts, hasLength(1));
      expect(controller.activeWeatherAlerts.first.eventKey, 'frost_2026-11-19');

      // Offline silent refresh preserves cached alert with no surfaced error
      networkFails = true;
      await controller.refreshWeatherAlerts(force: true, silent: true);
      expect(controller.activeWeatherAlerts, hasLength(1));
      expect(controller.lastWeatherError, isNull);

      // Explicit manual refresh surfaces error while still retaining cached alert
      await controller.refreshWeatherAlerts(force: true, silent: false);
      expect(controller.activeWeatherAlerts, hasLength(1));
      expect(controller.lastWeatherError, isNotNull);

      // Disabling weather triggers hides alerts and stops network calls
      final fetchesBeforeDisable = fetchCount;
      await controller.setWeatherAlertsEnabled(false);
      expect(controller.activeWeatherAlerts, isEmpty);
      await controller.refreshWeatherAlerts(force: true);
      expect(fetchCount, fetchesBeforeDisable);

      // Re-enable (offline keeps cached snapshot) and dismiss alert persistently
      await controller.setWeatherAlertsEnabled(true);
      expect(controller.activeWeatherAlerts, hasLength(1));
      await controller.dismissWeatherAlert('frost_2026-11-19');
      expect(controller.activeWeatherAlerts, isEmpty);

      // Reloading from persistence keeps alert dismissed
      final reloaded = HomeController(
        weatherService: OpenMeteoService(client: client),
        clock: () => now,
      );
      await reloaded.init();
      expect(reloaded.activeWeatherAlerts, isEmpty);
      expect(reloaded.dismissedWeatherEventKeys, contains('frost_2026-11-19'));
    });
  });

  group('Weather alerts UI on Overzicht', () {
    testWidgets('tapping alert opens linked task detail sheet and dismiss removes card', (
      WidgetTester tester,
    ) async {
      final now = DateTime(2026, 11, 18, 9, 0);
      final client = MockClient((_) async {
        return http.Response(
          jsonEncode({
            'daily': {
              'time': ['2026-11-17', '2026-11-18', '2026-11-19'],
              'temperature_2m_min': [3.0, 1.0, -2.5],
              'precipitation_sum': [8.0, 0.0, 0.0],
              'snowfall_sum': [0.0, 0.0, 0.0],
              'wind_gusts_10m_max': [82.0, 25.0, 20.0],
            },
          }),
          200,
        );
      });

      final controller = HomeController(
        weatherService: OpenMeteoService(client: client),
        clock: () => now,
      );
      await controller.init();
      await controller.completeOnboarding(
        controller.profile.copyWith(
          postcode: '3511 AB',
          locationName: 'Utrecht',
          latitude: 52.0907,
          longitude: 5.1214,
          weatherAlertsEnabled: true,
        ),
      );
      await controller.refreshWeatherAlerts(force: true);

      await tester.pumpWidget(HeijmansTwoHomeApp(controller: controller));
      await tester.pumpAndSettle();

      // Both storm and frost alerts should render on Overzicht
      expect(find.text('Storm / sneeuwval'), findsOneWidget);
      expect(find.text('82 km/u'), findsOneWidget);
      expect(find.text('Nachtvorst op komst'), findsOneWidget);
      expect(find.text('-2,5 °C'), findsOneWidget);

      // Tapping frost alert opens the linked ext_outdoor_tap task detail sheet
      await tester.tap(find.text('Nachtvorst op komst'));
      await tester.pumpAndSettle();
      expect(
        find.text('Buitenkraan afsluiten en aftappen vóór de vorst'),
        findsOneWidget,
      );

      // Close the detail sheet
      Navigator.of(
        tester.element(
          find.text('Buitenkraan afsluiten en aftappen vóór de vorst'),
        ),
      ).pop();
      await tester.pumpAndSettle();

      // Dismissing frost alert removes only that card
      await tester.tap(
        find.byKey(const ValueKey('dismiss_weather_alert_frost_2026-11-19')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nachtvorst op komst'), findsNothing);
      expect(find.text('Storm / sneeuwval'), findsOneWidget);
    });

    testWidgets('ProfileScreen toggles Weer-triggers, resolves postcode, shows status, and refreshes', (
      WidgetTester tester,
    ) async {
      final now = DateTime(2026, 11, 18, 10, 15);
      var forecastCalls = 0;
      final client = MockClient((request) async {
        if (request.url.host == 'geocoding-api.open-meteo.com') {
          return http.Response(
            jsonEncode({
              'results': [
                {
                  'name': 'Utrecht',
                  'admin1': 'Utrecht',
                  'latitude': 52.0907,
                  'longitude': 5.1214,
                  'postcodes': ['3511'],
                },
              ],
            }),
            200,
          );
        }
        forecastCalls++;
        return http.Response(
          jsonEncode({
            'daily': {
              'time': ['2026-11-18', '2026-11-19'],
              'temperature_2m_min': [2.0, -1.5],
              'precipitation_sum': [0.0, 0.0],
              'snowfall_sum': [0.0, 0.0],
              'wind_gusts_10m_max': [20.0, 22.0],
            },
          }),
          200,
        );
      });

      final controller = HomeController(
        weatherService: OpenMeteoService(client: client),
        clock: () => now,
      );
      await controller.init();
      await controller.completeOnboarding(controller.profile);

      await tester.pumpWidget(HeijmansTwoHomeApp(controller: controller));
      await tester.pumpAndSettle();

      // Navigate to Mijn Woning
      await tester.tap(find.text('Woning'));
      await tester.pumpAndSettle();

      // Scroll to Weer-triggers (Open-Meteo) section
      await tester.scrollUntilVisible(
        find.text('Weer-triggers (Open-Meteo)'),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();

      expect(find.text('Weer-triggers (Open-Meteo)'), findsOneWidget);
      expect(find.byKey(const ValueKey('weather_location_input')), findsNothing);

      // Enable weather triggers
      await tester.tap(find.byKey(const ValueKey('weather_alerts_switch')));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('weather_location_search_btn')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();

      // Search Dutch postcode and select candidate
      await tester.enterText(
        find.byKey(const ValueKey('weather_location_input')),
        '3511 AB',
      );
      await tester.tap(
        find.byKey(const ValueKey('weather_location_search_btn')),
      );
      await tester.pumpAndSettle();

      expect(find.text('Utrecht (3511)'), findsOneWidget);
      await tester.tap(find.text('Utrecht (3511)'));
      await tester.pumpAndSettle();

      // Displays saved location, last-checked status, and Nu controleren
      expect(find.text('Utrecht (3511 AB)'), findsOneWidget);
      expect(find.textContaining('Laatst gecontroleerd:'), findsOneWidget);
      expect(forecastCalls, 1);

      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('weather_refresh_now_btn')),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weather_refresh_now_btn')));
      await tester.pumpAndSettle();
      expect(forecastCalls, 2);

      // Verify alert appears on Overzicht
      await tester.tap(find.text('Overzicht'));
      await tester.pumpAndSettle();
      expect(find.text('Nachtvorst op komst'), findsOneWidget);

      // Disable weather triggers in Mijn Woning -> immediately hides alert on Overzicht
      await tester.tap(find.text('Woning'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const ValueKey('weather_alerts_switch')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('weather_alerts_switch')));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Overzicht'));
      await tester.pumpAndSettle();
      expect(find.text('Nachtvorst op komst'), findsNothing);
    });
  });
}
