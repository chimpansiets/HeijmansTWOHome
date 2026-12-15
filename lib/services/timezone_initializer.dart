import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

const String appTimeZoneName = 'Europe/Amsterdam';
const List<String> _fallbackTimeZoneNames = ['Europe/Brussels'];

/// Initializes the full IANA timezone database (`latest_all`) and sets
/// [tz.local] to [timeZoneName] (defaults to `Europe/Amsterdam`).
///
/// `timezone` 0.11+ omits IANA link zones such as `Europe/Amsterdam` from
/// `latest.dart`, so `latest_all.dart` is required. Safe to invoke repeatedly
/// across cold starts, hot restarts, and tests.
tz.Location initializeAppTimeZone({
  String timeZoneName = appTimeZoneName,
  void Function()? initializeDatabase,
}) {
  final initDb = initializeDatabase ?? tz_data.initializeTimeZones;

  if (!tz.timeZoneDatabase.isInitialized ||
      !tz.timeZoneDatabase.locations.containsKey(timeZoneName)) {
    try {
      initDb();
    } catch (_) {
      // Fall through to lookup/fallback so startup never crashes.
    }
  }

  for (final candidate in [timeZoneName, ..._fallbackTimeZoneNames]) {
    if (tz.timeZoneDatabase.locations.containsKey(candidate)) {
      final location = tz.getLocation(candidate);
      tz.setLocalLocation(location);
      return location;
    }
  }

  tz.setLocalLocation(tz.UTC);
  return tz.UTC;
}
