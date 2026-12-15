import 'dart:convert';

import 'package:share_plus/share_plus.dart';

import '../models/dossier_item.dart';
import '../models/home_profile.dart';
import '../models/maintenance_task.dart';

typedef IcsShareCallback =
    Future<void> Function({
      required String icsContent,
      required String fileName,
      required String subject,
    });

/// Generates strictly RFC 5545-compliant `.ics` iCalendar files for single
/// maintenance tasks, seasonal rounds, and full maintenance + warranty
/// schedules, and shares them via the native OS share sheet.
class IcsExportService {
  const IcsExportService({this.shareHandler});

  static const String _crlf = '\r\n';
  static const int maxLineOctets = 75;
  static const String _prodId = '-//Heijmans TWO Home//Onderhoudsagenda//NL';
  static const String _uidDomain = 'heijmanstwohome.nl';

  final IcsShareCallback? shareHandler;

  /// Builds an RFC 5545 `.ics` document for a single scheduled maintenance task.
  ///
  /// Throws an [ArgumentError] if [evaluated.nextDueDate] is null (`Op signaal`).
  String buildTaskIcs(
    EvaluatedMaintenanceTask evaluated,
    HomeProfile profile, {
    DateTime? now,
  }) {
    if (evaluated.nextDueDate == null) {
      throw ArgumentError(
        'Cannot export task "${evaluated.task.id}" without a nextDueDate.',
      );
    }
    final dtStamp = _formatUtcTimestamp((now ?? DateTime.now()).toUtc());
    final event = _buildTaskVEvent(
      evaluated: evaluated,
      profile: profile,
      dtStamp: dtStamp,
    );
    return _wrapCalendar(
      calendarName: '${profile.homeName} - ${evaluated.task.component}',
      events: [event],
    );
  }

  /// Builds an RFC 5545 `.ics` document for a seasonal round (`Voorjaarsronde`
  /// or `Najaarsronde`).
  String buildSeasonalRoundIcs({
    required SeasonalBundle season,
    required List<EvaluatedMaintenanceTask> tasks,
    required HomeProfile profile,
    DateTime? now,
  }) {
    if (season != SeasonalBundle.spring && season != SeasonalBundle.autumn) {
      throw ArgumentError('season must be spring or autumn.');
    }

    final referenceNow = now ?? DateTime.now();
    final dtStamp = _formatUtcTimestamp(referenceNow.toUtc());
    final roundDate = _nextSeasonalDate(season: season, after: referenceNow);
    final seasonTitle = season == SeasonalBundle.spring
        ? 'Voorjaarsronde'
        : 'Najaarsronde';

    final events = <List<String>>[];

    final descriptionBuffer = StringBuffer()
      ..writeln('$seasonTitle voor ${profile.homeName} (${profile.address}).')
      ..writeln('');
    if (tasks.isEmpty) {
      descriptionBuffer.write('Geen actieve taken in deze seizoensronde.');
    } else {
      descriptionBuffer.writeln('Checklist (${tasks.length} taken):');
      for (final item in tasks) {
        descriptionBuffer.writeln(
          '- ${item.task.component}: ${item.task.title} (${item.task.performer.label})',
        );
      }
    }

    final dateCode = _formatDateValue(roundDate);
    final endCode = _formatDateValue(
      DateTime(roundDate.year, roundDate.month, roundDate.day + 1),
    );
    final countLabel = tasks.length == 1 ? '1 taak' : '${tasks.length} taken';
    final summary = '[Heijmans TWO] $seasonTitle ($countLabel)';

    events.add([
      'BEGIN:VEVENT',
      'UID:season-${season.name}-$dateCode@$_uidDomain',
      'DTSTAMP:$dtStamp',
      'DTSTART;VALUE=DATE:$dateCode',
      'DTEND;VALUE=DATE:$endCode',
      'SUMMARY:${escapeText(summary)}',
      'DESCRIPTION:${escapeText(descriptionBuffer.toString().trimRight())}',
      'CATEGORIES:${escapeText(seasonTitle)}',
      ..._buildVAlarm(
        leadDays: 7,
        description: 'Herinnering: $seasonTitle staat klaar in Heijmans TWO Home',
      ),
      'END:VEVENT',
    ]);

    if (!profile.bundleSeasonalReminders) {
      for (final evaluated in tasks) {
        if (evaluated.nextDueDate == null) continue;
        events.add(
          _buildTaskVEvent(
            evaluated: evaluated,
            profile: profile,
            dtStamp: dtStamp,
          ),
        );
      }
    }

    return _wrapCalendar(
      calendarName: '${profile.homeName} - $seasonTitle',
      events: events,
    );
  }

  /// Builds an RFC 5545 `.ics` document containing all active scheduled
  /// maintenance tasks (excluding pure `Op signaal` tasks without a due date)
  /// and all upcoming `DossierDocument.warrantyUntil` warranty expirations.
  String buildFullScheduleIcs({
    required List<EvaluatedMaintenanceTask> tasks,
    required List<DossierDocument> documents,
    required HomeProfile profile,
    DateTime? now,
  }) {
    final referenceNow = now ?? DateTime.now();
    final startOfToday = DateTime(
      referenceNow.year,
      referenceNow.month,
      referenceNow.day,
    );
    final dtStamp = _formatUtcTimestamp(referenceNow.toUtc());
    final events = <List<String>>[];

    for (final evaluated in tasks) {
      if (evaluated.nextDueDate == null) continue;
      events.add(
        _buildTaskVEvent(
          evaluated: evaluated,
          profile: profile,
          dtStamp: dtStamp,
        ),
      );
    }

    for (final doc in documents) {
      final expiry = doc.warrantyUntil;
      if (expiry == null) continue;
      final expiryDay = DateTime(expiry.year, expiry.month, expiry.day);
      if (expiryDay.isBefore(startOfToday)) continue;

      events.add(
        _buildWarrantyVEvent(
          document: doc,
          profile: profile,
          dtStamp: dtStamp,
        ),
      );
    }

    return _wrapCalendar(
      calendarName: '${profile.homeName} - Onderhoudsagenda',
      events: events,
    );
  }

  /// Shares an `.ics` payload via the native OS share sheet (or an injected
  /// test handler).
  Future<void> shareIcs({
    required String icsContent,
    required String fileName,
    required String subject,
  }) async {
    final safeFileName = fileName.endsWith('.ics') ? fileName : '$fileName.ics';
    final handler = shareHandler;
    if (handler != null) {
      await handler(
        icsContent: icsContent,
        fileName: safeFileName,
        subject: subject,
      );
      return;
    }

    final bytes = utf8.encode(icsContent);
    final file = XFile.fromData(
      bytes,
      mimeType: 'text/calendar',
      name: safeFileName,
    );
    await SharePlus.instance.share(
      ShareParams(
        files: [file],
        fileNameOverrides: [safeFileName],
        subject: subject,
      ),
    );
  }

  List<String> _buildTaskVEvent({
    required EvaluatedMaintenanceTask evaluated,
    required HomeProfile profile,
    required String dtStamp,
  }) {
    final task = evaluated.task;
    final dueDate = evaluated.nextDueDate!;
    final dateCode = _formatDateValue(dueDate);
    final endCode = _formatDateValue(
      DateTime(dueDate.year, dueDate.month, dueDate.day + 1),
    );
    final leadDays = task.warrantyRequired
        ? profile.warrantyLeadDays.clamp(1, 365)
        : (evaluated.effectiveIntervalDays > 0 &&
                  evaluated.effectiveIntervalDays <= 45
              ? 3
              : 7);

    final descLines = <String>[
      task.description,
      '',
      'Interval: ${evaluated.effectiveIntervalLabel}',
      'Uitvoerder: ${task.performer.label}',
    ];
    if (task.warrantyRequired) {
      descLines.add(
        'Garantie: Verplicht onderhoud voor behoud van fabrieksgarantie.',
      );
    }
    if (task.warningTip != null && task.warningTip!.trim().isNotEmpty) {
      descLines.add('Let op: ${task.warningTip!.trim()}');
    }

    final summary = '[Heijmans TWO] ${task.component}: ${task.title}';
    final uid = 'task-${_sanitizeUid(task.id)}-$dateCode@$_uidDomain';

    return [
      'BEGIN:VEVENT',
      'UID:$uid',
      'DTSTAMP:$dtStamp',
      'DTSTART;VALUE=DATE:$dateCode',
      'DTEND;VALUE=DATE:$endCode',
      'SUMMARY:${escapeText(summary)}',
      'DESCRIPTION:${escapeText(descLines.join('\n'))}',
      'CATEGORIES:${escapeText(task.category.label)}',
      ..._buildVAlarm(
        leadDays: leadDays,
        description: 'Herinnering: ${task.component} - ${task.title}',
      ),
      'END:VEVENT',
    ];
  }

  List<String> _buildWarrantyVEvent({
    required DossierDocument document,
    required HomeProfile profile,
    required String dtStamp,
  }) {
    final expiry = document.warrantyUntil!;
    final dateCode = _formatDateValue(expiry);
    final endCode = _formatDateValue(
      DateTime(expiry.year, expiry.month, expiry.day + 1),
    );
    final leadDays = profile.warrantyLeadDays.clamp(1, 365);

    final descLines = <String>[
      'Einddatum garantie voor ${document.title}.',
      'Categorie: ${document.categoryName}',
    ];
    if (document.provider != null && document.provider!.trim().isNotEmpty) {
      descLines.add('Leverancier / installateur: ${document.provider!.trim()}');
    }
    if (document.notes != null && document.notes!.trim().isNotEmpty) {
      descLines.add('Notitie: ${document.notes!.trim()}');
    }

    final summary = '[Heijmans TWO] Garantie verloopt: ${document.title}';
    final uid = 'warranty-${_sanitizeUid(document.id)}-$dateCode@$_uidDomain';

    return [
      'BEGIN:VEVENT',
      'UID:$uid',
      'DTSTAMP:$dtStamp',
      'DTSTART;VALUE=DATE:$dateCode',
      'DTEND;VALUE=DATE:$endCode',
      'SUMMARY:${escapeText(summary)}',
      'DESCRIPTION:${escapeText(descLines.join('\n'))}',
      'CATEGORIES:Garantie',
      ..._buildVAlarm(
        leadDays: leadDays,
        description: 'Garantie verloopt over $leadDays dagen: ${document.title}',
      ),
      'END:VEVENT',
    ];
  }

  List<String> _buildVAlarm({
    required int leadDays,
    required String description,
  }) {
    return [
      'BEGIN:VALARM',
      'ACTION:DISPLAY',
      'TRIGGER:-P${leadDays}D',
      'DESCRIPTION:${escapeText(description)}',
      'END:VALARM',
    ];
  }

  String _wrapCalendar({
    required String calendarName,
    required List<List<String>> events,
  }) {
    final lines = <String>[
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:$_prodId',
      'CALSCALE:GREGORIAN',
      'METHOD:PUBLISH',
      'X-WR-CALNAME:${escapeText(calendarName)}',
      'X-WR-TIMEZONE:Europe/Amsterdam',
      for (final event in events) ...event,
      'END:VCALENDAR',
    ];

    final folded = lines.map(foldLine).join(_crlf);
    return '$folded$_crlf';
  }

  static DateTime _nextSeasonalDate({
    required SeasonalBundle season,
    required DateTime after,
  }) {
    final month = season == SeasonalBundle.spring ? 3 : 10;
    final candidate = DateTime(after.year, month, 15);
    final startOfToday = DateTime(after.year, after.month, after.day);
    if (!candidate.isBefore(startOfToday)) {
      return candidate;
    }
    return DateTime(after.year + 1, month, 15);
  }

  static String _formatDateValue(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y$m$d';
  }

  static String _formatUtcTimestamp(DateTime utc) {
    final y = utc.year.toString().padLeft(4, '0');
    final m = utc.month.toString().padLeft(2, '0');
    final d = utc.day.toString().padLeft(2, '0');
    final hh = utc.hour.toString().padLeft(2, '0');
    final mm = utc.minute.toString().padLeft(2, '0');
    final ss = utc.second.toString().padLeft(2, '0');
    return '$y$m${d}T$hh$mm${ss}Z';
  }

  static String _sanitizeUid(String raw) {
    final sanitized = raw.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '-');
    return sanitized.isEmpty ? 'item' : sanitized;
  }

  /// Escapes text values according to RFC 5545 §3.3.11.
  static String escapeText(String input) {
    return input
        .replaceAll('\\', r'\\')
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll('\n', r'\n')
        .replaceAll(',', r'\,')
        .replaceAll(';', r'\;');
  }

  /// Folds a single content line so no physical line exceeds 75 UTF-8 octets
  /// (RFC 5545 §3.1), inserting CRLF + SPACE without splitting multi-byte
  /// UTF-8 code points.
  static String foldLine(String line) {
    if (utf8.encode(line).length <= maxLineOctets) {
      return line;
    }

    final buffer = StringBuffer();
    var currentOctets = 0;

    for (final rune in line.runes) {
      final char = String.fromCharCode(rune);
      final charOctets = utf8.encode(char).length;

      if (currentOctets + charOctets > maxLineOctets) {
        buffer.write('$_crlf ');
        currentOctets = 1; // Leading space octet on continuation line.
      }
      buffer.write(char);
      currentOctets += charOctets;
    }

    return buffer.toString();
  }
}
