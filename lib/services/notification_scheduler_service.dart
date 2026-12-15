import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/dossier_item.dart';
import '../models/home_profile.dart';
import '../models/maintenance_task.dart';

enum NotificationChannelKind {
  warranty(
    channelId: 'warranty_reminders',
    channelName: 'Garantieherinneringen',
    channelDescription:
        'Herinneringen vóór vervaldata van verplichte onderhoudsbeurten en fabrieksgaranties',
    importance: Importance.high,
    priority: Priority.high,
  ),
  safety(
    channelId: 'safety_reminders',
    channelName: 'Veiligheid & Rookmelders',
    channelDescription:
        'Maandelijkse rookmelder-check en veiligheidscontroles in huis',
    importance: Importance.high,
    priority: Priority.high,
  ),
  seasonal(
    channelId: 'seasonal_reminders',
    channelName: 'Seizoensrondes & Onderhoud',
    channelDescription:
        'Voorjaars- en najaarsrondes en reguliere onderhoudsherinneringen',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
  );

  const NotificationChannelKind({
    required this.channelId,
    required this.channelName,
    required this.channelDescription,
    required this.importance,
    required this.priority,
  });

  final String channelId;
  final String channelName;
  final String channelDescription;
  final Importance importance;
  final Priority priority;
}

enum NotificationPermissionStatus {
  unknown,
  granted,
  denied,
  unsupported;

  String get label {
    switch (this) {
      case NotificationPermissionStatus.granted:
        return 'Actief';
      case NotificationPermissionStatus.denied:
        return 'Uitgeschakeld';
      case NotificationPermissionStatus.unknown:
        return 'Nog niet ingeschakeld';
      case NotificationPermissionStatus.unsupported:
        return 'Niet ondersteund op dit apparaat';
    }
  }
}

class ScheduledNotificationItem {
  const ScheduledNotificationItem({
    required this.id,
    required this.title,
    required this.body,
    required this.scheduledAt,
    required this.payload,
    required this.channel,
  });

  final int id;
  final String title;
  final String body;
  final DateTime scheduledAt;
  final String payload;
  final NotificationChannelKind channel;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ScheduledNotificationItem &&
        other.id == id &&
        other.title == title &&
        other.body == body &&
        other.scheduledAt == scheduledAt &&
        other.payload == payload &&
        other.channel == channel;
  }

  @override
  int get hashCode =>
      Object.hash(id, title, body, scheduledAt, payload, channel);

  @override
  String toString() =>
      'ScheduledNotificationItem(id: $id, title: $title, scheduledAt: $scheduledAt, payload: $payload, channel: ${channel.name})';
}

/// Computes a deterministic positive 31-bit integer ID from a semantic key
/// using 32-bit FNV-1a hashing so notification IDs remain stable across syncs.
int stableNotificationId(String semanticKey) {
  var hash = 0x811c9dc5;
  for (final unit in semanticKey.codeUnits) {
    hash ^= unit;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  final masked = hash & 0x7fffffff;
  return masked == 0 ? 1 : masked;
}

/// Pure, deterministic planner converting [HomeProfile], active tasks, and
/// dossier warranties into an iOS-safe list of scheduled local notifications.
class NotificationPlanBuilder {
  const NotificationPlanBuilder();

  /// Keep generous headroom below iOS's hard limit of 64 pending notifications.
  static const int maxPendingNotifications = 50;
  static const int smokeAlarmOccurrences = 6;
  static const String smokeAlarmTaskId = 'safe_smoke_detectors';

  List<ScheduledNotificationItem> build({
    required HomeProfile profile,
    required List<EvaluatedMaintenanceTask> tasks,
    required List<DossierDocument> documents,
    DateTime? now,
  }) {
    final referenceNow = now ?? DateTime.now();
    final startOfToday = DateTime(
      referenceNow.year,
      referenceNow.month,
      referenceNow.day,
    );
    final tomorrowNine = DateTime(
      referenceNow.year,
      referenceNow.month,
      referenceNow.day + 1,
      9,
      0,
    );

    final itemsById = <int, ScheduledNotificationItem>{};

    void addItem(ScheduledNotificationItem item) {
      if (!item.scheduledAt.isAfter(referenceNow)) return;
      itemsById[item.id] = item;
    }

    // 1. Monthly smoke detector test: 1st Monday of upcoming months at 10:00.
    if (profile.monthlySmokeAlarmReminder) {
      final occurrences = _nextFirstMondays(
        after: referenceNow,
        count: smokeAlarmOccurrences,
      );
      for (final date in occurrences) {
        final key =
            'smoke_${date.year}_${date.month.toString().padLeft(2, '0')}';
        addItem(
          ScheduledNotificationItem(
            id: stableNotificationId(key),
            title: 'Rookmelders testen',
            body:
                '1e maandag van de maand: test kort alle rookmelders in huis (NL-Alert ritme).',
            scheduledAt: date,
            payload: 'task:$smokeAlarmTaskId',
            channel: NotificationChannelKind.safety,
          ),
        );
      }
    }

    // 2. Seasonal bundles (Voorjaarsronde 15 March 09:30 & Najaarsronde 15 October 09:30).
    if (profile.bundleSeasonalReminders) {
      final springTasks = tasks
          .where((t) => t.task.seasonalBundle.includesSpring)
          .toList();
      if (springTasks.isNotEmpty) {
        final springDate = _nextAnnualDate(
          after: referenceNow,
          month: 3,
          day: 15,
          hour: 9,
          minute: 30,
        );
        final countLabel = springTasks.length == 1
            ? '1 taak'
            : '${springTasks.length} taken';
        addItem(
          ScheduledNotificationItem(
            id: stableNotificationId('season_spring_${springDate.year}'),
            title: 'Voorjaarsronde klaar ($countLabel)',
            body:
                'Open je voorjaarscheck voor buitenschil, tuin en installaties in één overzicht.',
            scheduledAt: springDate,
            payload: 'season:spring',
            channel: NotificationChannelKind.seasonal,
          ),
        );
      }

      final autumnTasks = tasks
          .where((t) => t.task.seasonalBundle.includesAutumn)
          .toList();
      if (autumnTasks.isNotEmpty) {
        final autumnDate = _nextAnnualDate(
          after: referenceNow,
          month: 10,
          day: 15,
          hour: 9,
          minute: 30,
        );
        final countLabel = autumnTasks.length == 1
            ? '1 taak'
            : '${autumnTasks.length} taken';
        addItem(
          ScheduledNotificationItem(
            id: stableNotificationId('season_autumn_${autumnDate.year}'),
            title: 'Najaarsronde klaar ($countLabel)',
            body:
                'Maak je woning winterklaar: dakgoten, buitenkraan en installaties op een rij.',
            scheduledAt: autumnDate,
            payload: 'season:autumn',
            channel: NotificationChannelKind.seasonal,
          ),
        );
      }
    }

    // 3. Warranty-required maintenance tasks (advance notice by warrantyLeadDays).
    final leadDays = profile.warrantyLeadDays.clamp(1, 365);
    for (final evaluated in tasks) {
      final dueDate = evaluated.nextDueDate;
      if (!evaluated.task.warrantyRequired || dueDate == null) continue;

      final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
      if (dueDay.isBefore(startOfToday)) continue;

      final leadDate = DateTime(
        dueDay.year,
        dueDay.month,
        dueDay.day - leadDays,
        9,
        0,
      );
      final scheduledAt = leadDate.isAfter(referenceNow)
          ? leadDate
          : tomorrowNine;

      addItem(
        ScheduledNotificationItem(
          id: stableNotificationId('warranty_${evaluated.task.id}'),
          title: 'Garantie-onderhoud: ${evaluated.task.component}',
          body:
              'Plan "${evaluated.task.title}" tijdig in om fabrieksgarantie te behouden.',
          scheduledAt: scheduledAt,
          payload: 'task:${evaluated.task.id}',
          channel: NotificationChannelKind.warranty,
        ),
      );
    }

    // 4. Dossier document warranty expirations.
    for (final doc in documents) {
      final expiry = doc.warrantyUntil;
      if (expiry == null) continue;

      final expiryDay = DateTime(expiry.year, expiry.month, expiry.day);
      if (expiryDay.isBefore(startOfToday)) continue;

      final leadDate = DateTime(
        expiryDay.year,
        expiryDay.month,
        expiryDay.day - leadDays,
        9,
        0,
      );
      final scheduledAt = leadDate.isAfter(referenceNow)
          ? leadDate
          : tomorrowNine;

      addItem(
        ScheduledNotificationItem(
          id: stableNotificationId('dossier_warranty_${doc.id}'),
          title: 'Garantie verloopt binnenkort: ${doc.title}',
          body:
              'Controleer of eventuele aandachtspunten nog binnen de garantieperiode gemeld moeten worden.',
          scheduledAt: scheduledAt,
          payload: 'dossier:${doc.id}',
          channel: NotificationChannelKind.warranty,
        ),
      );
    }

    // 5. Individual non-warranty calendar tasks.
    for (final evaluated in tasks) {
      final task = evaluated.task;
      final dueDate = evaluated.nextDueDate;
      if (dueDate == null) continue;
      if (task.warrantyRequired) continue;
      if (task.id == smokeAlarmTaskId) {
        continue;
      }

      if (profile.bundleSeasonalReminders) {
        if (task.seasonalBundle != SeasonalBundle.none) continue;
        if (evaluated.effectiveIntervalDays < 30) continue;
      } else {
        if (task.triggerType != TriggerType.calendar &&
            evaluated.effectiveIntervalDays <= 0) {
          continue;
        }
      }

      final scheduledAt = DateTime(
        dueDate.year,
        dueDate.month,
        dueDate.day,
        9,
        0,
      );
      if (!scheduledAt.isAfter(referenceNow)) continue;

      final key =
          'task_${task.id}_${scheduledAt.year}_${scheduledAt.month.toString().padLeft(2, '0')}_${scheduledAt.day.toString().padLeft(2, '0')}';
      final channel = task.category == MaintenanceCategory.safety
          ? NotificationChannelKind.safety
          : NotificationChannelKind.seasonal;

      addItem(
        ScheduledNotificationItem(
          id: stableNotificationId(key),
          title: 'Onderhoud: ${task.component}',
          body: task.title,
          scheduledAt: scheduledAt,
          payload: 'task:${task.id}',
          channel: channel,
        ),
      );
    }

    final allItems = itemsById.values.toList();
    if (allItems.length <= maxPendingNotifications) {
      allItems.sort(_compareChronologically);
      return allItems;
    }

    // Prioritize warranty notifications first, then soonest dates across all
    // other channels, while staying strictly within maxPendingNotifications.
    final warrantyItems =
        allItems
            .where((i) => i.channel == NotificationChannelKind.warranty)
            .toList()
          ..sort(_compareChronologically);
    final otherItems =
        allItems
            .where((i) => i.channel != NotificationChannelKind.warranty)
            .toList()
          ..sort(_compareChronologically);

    final selected = <ScheduledNotificationItem>[];
    for (final item in warrantyItems) {
      if (selected.length >= maxPendingNotifications) break;
      selected.add(item);
    }
    for (final item in otherItems) {
      if (selected.length >= maxPendingNotifications) break;
      selected.add(item);
    }

    selected.sort(_compareChronologically);
    return selected;
  }

  static int _compareChronologically(
    ScheduledNotificationItem a,
    ScheduledNotificationItem b,
  ) {
    final dateOrder = a.scheduledAt.compareTo(b.scheduledAt);
    if (dateOrder != 0) return dateOrder;
    final channelOrder = a.channel.index.compareTo(b.channel.index);
    if (channelOrder != 0) return channelOrder;
    return a.id.compareTo(b.id);
  }

  static DateTime firstMondayOfMonth(int year, int month) {
    final firstDay = DateTime(year, month, 1, 10, 0);
    final offset = (DateTime.monday - firstDay.weekday + 7) % 7;
    return DateTime(year, month, 1 + offset, 10, 0);
  }

  static List<DateTime> _nextFirstMondays({
    required DateTime after,
    required int count,
  }) {
    final dates = <DateTime>[];
    var year = after.year;
    var month = after.month;
    while (dates.length < count) {
      final candidate = firstMondayOfMonth(year, month);
      if (candidate.isAfter(after)) {
        dates.add(candidate);
      }
      month++;
      if (month > 12) {
        month = 1;
        year++;
      }
    }
    return dates;
  }

  static DateTime _nextAnnualDate({
    required DateTime after,
    required int month,
    required int day,
    required int hour,
    required int minute,
  }) {
    final thisYear = DateTime(after.year, month, day, hour, minute);
    if (thisYear.isAfter(after)) {
      return thisYear;
    }
    return DateTime(after.year + 1, month, day, hour, minute);
  }
}

abstract class LocalNotificationClient {
  Future<void> initialize({required ValueChanged<String> onNotificationTap});
  Future<String?> getInitialNotificationPayload();
  Future<NotificationPermissionStatus> getPermissionStatus();
  Future<NotificationPermissionStatus> requestPermission();
  Future<void> syncPlan(List<ScheduledNotificationItem> plan);
  Future<void> cancelAll();
  Future<void> showTestNotification();
  Future<bool> openSystemSettings();
}

class NoopNotificationClient implements LocalNotificationClient {
  const NoopNotificationClient();

  @override
  Future<void> initialize({
    required ValueChanged<String> onNotificationTap,
  }) async {}

  @override
  Future<String?> getInitialNotificationPayload() async => null;

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async =>
      NotificationPermissionStatus.unsupported;

  @override
  Future<NotificationPermissionStatus> requestPermission() async =>
      NotificationPermissionStatus.unsupported;

  @override
  Future<void> syncPlan(List<ScheduledNotificationItem> plan) async {}

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> showTestNotification() async {}

  @override
  Future<bool> openSystemSettings() async => false;
}

class FlutterLocalNotificationClient implements LocalNotificationClient {
  FlutterLocalNotificationClient({FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String defaultTimeZoneName = 'Europe/Amsterdam';
  static final int _testNotificationId = stableNotificationId(
    'heijmans_two_home_test_notification',
  );

  final FlutterLocalNotificationsPlugin _plugin;
  bool _initialized = false;
  bool _platformUnavailable = false;
  bool _hasRequestedPermission = false;

  bool get _isSupportedPlatform {
    if (kIsWeb) return false;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  tz.Location _resolveLocation() {
    try {
      return tz.getLocation(defaultTimeZoneName);
    } catch (_) {
      tz_data.initializeTimeZones();
      final loc = tz.getLocation(defaultTimeZoneName);
      tz.setLocalLocation(loc);
      return loc;
    }
  }

  @override
  Future<void> initialize({
    required ValueChanged<String> onNotificationTap,
  }) async {
    if (_initialized || _platformUnavailable || !_isSupportedPlatform) {
      return;
    }
    try {
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      );

      await _plugin.initialize(
        settings: settings,
        onDidReceiveNotificationResponse: (response) {
          final payload = response.payload;
          if (payload != null && payload.isNotEmpty) {
            onNotificationTap(payload);
          }
        },
      );

      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidPlugin != null) {
        for (final kind in NotificationChannelKind.values) {
          await androidPlugin.createNotificationChannel(
            AndroidNotificationChannel(
              kind.channelId,
              kind.channelName,
              description: kind.channelDescription,
              importance: kind.importance,
            ),
          );
        }
      }
      _initialized = true;
    } on MissingPluginException {
      _platformUnavailable = true;
    } on PlatformException {
      _platformUnavailable = true;
    } catch (_) {
      _platformUnavailable = true;
    }
  }

  @override
  Future<String?> getInitialNotificationPayload() async {
    if (_platformUnavailable || !_isSupportedPlatform) return null;
    try {
      final details = await _plugin.getNotificationAppLaunchDetails();
      if (details?.didNotificationLaunchApp == true) {
        final payload = details?.notificationResponse?.payload;
        if (payload != null && payload.isNotEmpty) {
          return payload;
        }
      }
    } on MissingPluginException {
      _platformUnavailable = true;
    } on PlatformException {
      return null;
    } catch (_) {
      return null;
    }
    return null;
  }

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async {
    if (_platformUnavailable || !_isSupportedPlatform) {
      return NotificationPermissionStatus.unsupported;
    }
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final enabled = await androidPlugin?.areNotificationsEnabled();
        if (enabled == true) return NotificationPermissionStatus.granted;
        if (enabled == false) {
          return _hasRequestedPermission
              ? NotificationPermissionStatus.denied
              : NotificationPermissionStatus.unknown;
        }
        return NotificationPermissionStatus.unknown;
      }

      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        final options = await iosPlugin?.checkPermissions();
        if (options == null) return NotificationPermissionStatus.unknown;
        if (options.isEnabled) return NotificationPermissionStatus.granted;
        return _hasRequestedPermission
            ? NotificationPermissionStatus.denied
            : NotificationPermissionStatus.unknown;
      }

      if (defaultTargetPlatform == TargetPlatform.macOS) {
        final macosPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin
            >();
        final options = await macosPlugin?.checkPermissions();
        if (options == null) return NotificationPermissionStatus.unknown;
        if (options.isEnabled) return NotificationPermissionStatus.granted;
        return _hasRequestedPermission
            ? NotificationPermissionStatus.denied
            : NotificationPermissionStatus.unknown;
      }
    } on MissingPluginException {
      _platformUnavailable = true;
      return NotificationPermissionStatus.unsupported;
    } on PlatformException {
      return NotificationPermissionStatus.unknown;
    } catch (_) {
      return NotificationPermissionStatus.unknown;
    }
    return NotificationPermissionStatus.unsupported;
  }

  @override
  Future<NotificationPermissionStatus> requestPermission() async {
    if (_platformUnavailable || !_isSupportedPlatform) {
      return NotificationPermissionStatus.unsupported;
    }
    _hasRequestedPermission = true;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        final granted = await androidPlugin?.requestNotificationsPermission();
        return granted == true
            ? NotificationPermissionStatus.granted
            : NotificationPermissionStatus.denied;
      }

      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        final granted = await iosPlugin?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted == true
            ? NotificationPermissionStatus.granted
            : NotificationPermissionStatus.denied;
      }

      if (defaultTargetPlatform == TargetPlatform.macOS) {
        final macosPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin
            >();
        final granted = await macosPlugin?.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        return granted == true
            ? NotificationPermissionStatus.granted
            : NotificationPermissionStatus.denied;
      }
    } on MissingPluginException {
      _platformUnavailable = true;
      return NotificationPermissionStatus.unsupported;
    } on PlatformException {
      return NotificationPermissionStatus.denied;
    } catch (_) {
      return NotificationPermissionStatus.denied;
    }
    return NotificationPermissionStatus.unsupported;
  }

  NotificationDetails _detailsFor(NotificationChannelKind channel) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channel.channelId,
        channel.channelName,
        channelDescription: channel.channelDescription,
        importance: channel.importance,
        priority: channel.priority,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
      macOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );
  }

  @override
  Future<void> syncPlan(List<ScheduledNotificationItem> plan) async {
    if (_platformUnavailable || !_isSupportedPlatform) return;
    try {
      final location = _resolveLocation();
      final nowTz = tz.TZDateTime.now(location);
      await _plugin.cancelAll();

      for (final item in plan) {
        final scheduledTz = tz.TZDateTime(
          location,
          item.scheduledAt.year,
          item.scheduledAt.month,
          item.scheduledAt.day,
          item.scheduledAt.hour,
          item.scheduledAt.minute,
          item.scheduledAt.second,
        );
        if (!scheduledTz.isAfter(nowTz)) continue;

        await _plugin.zonedSchedule(
          id: item.id,
          title: item.title,
          body: item.body,
          scheduledDate: scheduledTz,
          notificationDetails: _detailsFor(item.channel),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: item.payload,
        );
      }
    } on MissingPluginException {
      _platformUnavailable = true;
    } on PlatformException {
      // Never crash the app when OS notification scheduling fails.
    } catch (_) {
      // Ignore unexpected scheduling errors gracefully.
    }
  }

  @override
  Future<void> cancelAll() async {
    if (_platformUnavailable || !_isSupportedPlatform) return;
    try {
      await _plugin.cancelAll();
    } on MissingPluginException {
      _platformUnavailable = true;
    } catch (_) {
      // Ignore gracefully.
    }
  }

  @override
  Future<void> showTestNotification() async {
    if (_platformUnavailable || !_isSupportedPlatform) return;
    try {
      await _plugin.show(
        id: _testNotificationId,
        title: 'Heijmans TWO Home meldingen actief',
        body:
            'Je ontvangt voortaan herinneringen voor rookmelders, seizoensrondes en garantie.',
        notificationDetails: _detailsFor(NotificationChannelKind.seasonal),
        payload: 'season:spring',
      );
    } on MissingPluginException {
      _platformUnavailable = true;
    } catch (_) {
      // Ignore gracefully.
    }
  }

  @override
  Future<bool> openSystemSettings() async {
    if (_platformUnavailable || !_isSupportedPlatform) return false;
    try {
      if (defaultTargetPlatform == TargetPlatform.android) {
        final androidPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >();
        return await androidPlugin?.openAppNotificationSettings() ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.iOS) {
        final iosPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >();
        return await iosPlugin?.openAppNotificationSettings() ?? false;
      }
      if (defaultTargetPlatform == TargetPlatform.macOS) {
        final macosPlugin = _plugin
            .resolvePlatformSpecificImplementation<
              MacOSFlutterLocalNotificationsPlugin
            >();
        return await macosPlugin?.openAppNotificationSettings() ?? false;
      }
    } on MissingPluginException {
      _platformUnavailable = true;
    } catch (_) {
      return false;
    }
    return false;
  }
}
