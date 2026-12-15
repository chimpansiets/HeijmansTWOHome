import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/delivery_defect.dart';
import '../models/home_profile.dart';
import 'local_photo_store.dart';

enum NazorgExportScope {
  openOnly('Alleen openstaande punten'),
  all('Alle opleverpunten (incl. opgelost)');

  const NazorgExportScope(this.label);

  final String label;
}

typedef ShareParamsHandler = Future<ShareResult> Function(ShareParams params);

/// Builds and shares Dutch plain-text summaries and PDF reports for Heijmans Nazorg.
class NazorgExportService {
  NazorgExportService({
    LocalPhotoStore? photoStore,
    ShareParamsHandler? shareHandler,
  }) : _photoStore = photoStore ?? LocalPhotoStore(),
       _shareHandler = shareHandler ?? SharePlus.instance.share;

  final LocalPhotoStore _photoStore;
  final ShareParamsHandler _shareHandler;

  List<DeliveryDefect> filterDefects(
    List<DeliveryDefect> defects, {
    NazorgExportScope scope = NazorgExportScope.openOnly,
  }) {
    if (scope == NazorgExportScope.all) {
      return List<DeliveryDefect>.from(defects);
    }
    return defects.where((d) => d.isOpen).toList();
  }

  Map<String, List<DeliveryDefect>> groupDefectsByRoom(
    List<DeliveryDefect> defects,
  ) {
    final grouped = <String, List<DeliveryDefect>>{};
    for (final defect in defects) {
      final room = defect.room.trim().isEmpty ? 'Algemeen' : defect.room.trim();
      grouped.putIfAbsent(room, () => <DeliveryDefect>[]).add(defect);
    }

    for (final list in grouped.values) {
      list.sort((a, b) {
        final openOrder = (a.isOpen ? 0 : 1).compareTo(b.isOpen ? 0 : 1);
        if (openOrder != 0) return openOrder;
        return b.createdAt.compareTo(a.createdAt);
      });
    }

    final sortedRooms = grouped.keys.toList()
      ..sort((a, b) {
        final aIdx = defaultDefectRoomPresets.indexOf(a);
        final bIdx = defaultDefectRoomPresets.indexOf(b);
        if (aIdx >= 0 && bIdx >= 0) return aIdx.compareTo(bIdx);
        if (aIdx >= 0) return -1;
        if (bIdx >= 0) return 1;
        return a.toLowerCase().compareTo(b.toLowerCase());
      });

    return {for (final room in sortedRooms) room: grouped[room]!};
  }

  String buildPlainTextSummary({
    required HomeProfile profile,
    required List<DeliveryDefect> defects,
    NazorgExportScope scope = NazorgExportScope.openOnly,
    DateTime? generatedAt,
  }) {
    final dateFmt = DateFormat('d MMM yyyy', 'nl_NL');
    final now = generatedAt ?? DateTime.now();
    final filtered = filterDefects(defects, scope: scope);
    final grouped = groupDefectsByRoom(filtered);

    final buf = StringBuffer()
      ..writeln('Opleverpunten & Nazorg - Overzicht voor Heijmans Nazorg')
      ..writeln('Woning: ${profile.homeName}')
      ..writeln('Adres: ${profile.address}')
      ..writeln('Opleverdatum: ${dateFmt.format(profile.deliveryDate)}')
      ..writeln('Datum overzicht: ${dateFmt.format(now)}')
      ..writeln(
        'Selectie: ${scope.label} (${filtered.length} ${filtered.length == 1 ? 'punt' : 'punten'})',
      )
      ..writeln();

    if (filtered.isEmpty) {
      buf.writeln('Geen opleverpunten gevonden voor deze selectie.');
      return buf.toString().trimRight();
    }

    for (final entry in grouped.entries) {
      buf.writeln('${entry.key} (${entry.value.length})');
      buf.writeln('-' * (entry.key.length + 6));
      for (final defect in entry.value) {
        buf.writeln('• [${defect.status.label}] ${defect.title}');
        final meta = <String>['Gemeld: ${dateFmt.format(defect.createdAt)}'];
        if (defect.heijmansReference != null &&
            defect.heijmansReference!.isNotEmpty) {
          meta.add('Ref: ${defect.heijmansReference}');
        }
        if (defect.scheduledDate != null) {
          meta.add('Afspraak: ${dateFmt.format(defect.scheduledDate!)}');
        }
        if (defect.resolvedAt != null) {
          meta.add('Opgelost: ${dateFmt.format(defect.resolvedAt!)}');
        }
        buf.writeln('  ${meta.join(' | ')}');
        if (defect.description.trim().isNotEmpty) {
          buf.writeln('  Omschrijving: ${defect.description.trim()}');
        }
        if (defect.photoRelativePaths.isNotEmpty) {
          final count = defect.photoRelativePaths.length;
          buf.writeln('  Foto\'s bijgevoegd: $count');
        }
      }
      buf.writeln();
    }

    return buf.toString().trimRight();
  }

  Future<Uint8List> buildPdfReport({
    required HomeProfile profile,
    required List<DeliveryDefect> defects,
    required List<AftercareMilestone> milestones,
    NazorgExportScope scope = NazorgExportScope.openOnly,
    DateTime? generatedAt,
  }) async {
    final dateFmt = DateFormat('d MMM yyyy', 'nl_NL');
    final now = generatedAt ?? DateTime.now();
    final filtered = filterDefects(defects, scope: scope);
    final grouped = groupDefectsByRoom(filtered);

    // Preload valid photo bytes for embedded thumbnails.
    final photosByDefectId = <String, List<pw.MemoryImage>>{};
    for (final defect in filtered) {
      final images = <pw.MemoryImage>[];
      for (final relPath in defect.photoRelativePaths) {
        try {
          final bytes = await _photoStore.readPhotoBytes(relPath);
          if (bytes != null && bytes.isNotEmpty) {
            images.add(pw.MemoryImage(bytes));
          }
        } catch (_) {
          // Skip missing or unreadable local files gracefully.
        }
      }
      if (images.isNotEmpty) {
        photosByDefectId[defect.id] = images;
      }
    }

    final forestColor = PdfColor.fromInt(0xFF1F4E46);
    final warmTint = PdfColor.fromInt(0xFFF6F5F0);
    final borderGrey = PdfColor.fromInt(0xFFD6DBD8);
    final mutedText = PdfColor.fromInt(0xFF5D6B66);

    final doc = pw.Document(
      title: 'Opleverpunten & Nazorg - ${profile.homeName}',
      author: 'Heijmans TWO Home',
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        footer: (context) => pw.Container(
          alignment: pw.Alignment.centerRight,
          margin: const pw.EdgeInsets.only(top: 12),
          child: pw.Text(
            'Heijmans TWO Home - Pagina ${context.pageNumber} van ${context.pagesCount}',
            style: pw.TextStyle(fontSize: 9, color: mutedText),
          ),
        ),
        build: (context) {
          final widgets = <pw.Widget>[
            // Header banner
            pw.Container(
              padding: const pw.EdgeInsets.all(14),
              decoration: pw.BoxDecoration(
                color: forestColor,
                borderRadius: pw.BorderRadius.circular(8),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'Opleverpunten & Nazorg overzicht',
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 4),
                  pw.Text(
                    '${profile.homeName} | ${profile.address}',
                    style: const pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 11,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Opleverdatum: ${dateFmt.format(profile.deliveryDate)} | Overzicht: ${dateFmt.format(now)} | Selectie: ${scope.label} (${filtered.length})',
                    style: const pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 9.5,
                    ),
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),

            // Milestones table
            pw.Text(
              'Mijlpalen & garantietermijnen',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: forestColor,
              ),
            ),
            pw.SizedBox(height: 6),
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: borderGrey, width: 0.6),
              headerDecoration: pw.BoxDecoration(color: warmTint),
              headerStyle: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 8,
                vertical: 5,
              ),
              headers: const ['Mijlpaal', 'Datum', 'Status'],
              data: milestones
                  .map(
                    (m) => [
                      m.title,
                      dateFmt.format(m.targetDate),
                      _milestoneCountdownText(m),
                    ],
                  )
                  .toList(),
            ),
            pw.SizedBox(height: 16),

            // Defects section header
            pw.Text(
              'Opleverpunten per ruimte (${filtered.length})',
              style: pw.TextStyle(
                fontSize: 12,
                fontWeight: pw.FontWeight.bold,
                color: forestColor,
              ),
            ),
            pw.SizedBox(height: 6),
          ];

          if (filtered.isEmpty) {
            widgets.add(
              pw.Container(
                padding: const pw.EdgeInsets.all(12),
                decoration: pw.BoxDecoration(
                  color: warmTint,
                  borderRadius: pw.BorderRadius.circular(6),
                  border: pw.Border.all(color: borderGrey),
                ),
                child: pw.Text(
                  'Er zijn geen opleverpunten in deze selectie.',
                  style: pw.TextStyle(fontSize: 10, color: mutedText),
                ),
              ),
            );
            return widgets;
          }

          for (final entry in grouped.entries) {
            widgets.add(
              pw.Padding(
                padding: const pw.EdgeInsets.only(top: 8, bottom: 4),
                child: pw.Text(
                  '${entry.key} (${entry.value.length})',
                  style: pw.TextStyle(
                    fontSize: 11,
                    fontWeight: pw.FontWeight.bold,
                    color: forestColor,
                  ),
                ),
              ),
            );

            for (final defect in entry.value) {
              final metaParts = <String>[
                'Status: ${defect.status.label}',
                'Gemeld: ${dateFmt.format(defect.createdAt)}',
                if (defect.heijmansReference != null)
                  'Ref: ${defect.heijmansReference}',
                if (defect.scheduledDate != null)
                  'Afspraak: ${dateFmt.format(defect.scheduledDate!)}',
                if (defect.resolvedAt != null)
                  'Opgelost: ${dateFmt.format(defect.resolvedAt!)}',
              ];
              final images = photosByDefectId[defect.id] ?? const [];

              widgets.add(
                pw.Container(
                  margin: const pw.EdgeInsets.only(bottom: 8),
                  padding: const pw.EdgeInsets.all(10),
                  decoration: pw.BoxDecoration(
                    borderRadius: pw.BorderRadius.circular(6),
                    border: pw.Border.all(color: borderGrey, width: 0.7),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        defect.title,
                        style: pw.TextStyle(
                          fontSize: 10.5,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        metaParts.join(' | '),
                        style: pw.TextStyle(fontSize: 8.5, color: mutedText),
                      ),
                      if (defect.description.trim().isNotEmpty) ...[
                        pw.SizedBox(height: 5),
                        pw.Text(
                          defect.description.trim(),
                          style: const pw.TextStyle(fontSize: 9.5),
                        ),
                      ],
                      if (images.isNotEmpty) ...[
                        pw.SizedBox(height: 8),
                        pw.Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: images
                              .map(
                                (img) => pw.Container(
                                  width: 104,
                                  height: 78,
                                  decoration: pw.BoxDecoration(
                                    border: pw.Border.all(
                                      color: borderGrey,
                                      width: 0.5,
                                    ),
                                  ),
                                  child: pw.Image(img, fit: pw.BoxFit.cover),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }
          }

          return widgets;
        },
      ),
    );

    return doc.save();
  }

  String _milestoneCountdownText(AftercareMilestone milestone) {
    switch (milestone.status) {
      case AftercareMilestoneStatus.passed:
        return 'Verstreken';
      case AftercareMilestoneStatus.approaching:
        if (milestone.daysRemaining == 0) return 'Vandaag';
        if (milestone.daysRemaining == 1) return 'Nog 1 dag';
        return 'Nog ${milestone.daysRemaining} dagen';
      case AftercareMilestoneStatus.upcoming:
        return 'Gepland';
    }
  }

  Future<ShareResult> sharePlainText({
    required HomeProfile profile,
    required List<DeliveryDefect> defects,
    NazorgExportScope scope = NazorgExportScope.openOnly,
    DateTime? generatedAt,
  }) {
    final text = buildPlainTextSummary(
      profile: profile,
      defects: defects,
      scope: scope,
      generatedAt: generatedAt,
    );
    return _shareHandler(
      ShareParams(
        text: text,
        subject: 'Opleverpunten ${profile.homeName} (${profile.address})',
      ),
    );
  }

  Future<ShareResult> sharePdfReport({
    required HomeProfile profile,
    required List<DeliveryDefect> defects,
    required List<AftercareMilestone> milestones,
    NazorgExportScope scope = NazorgExportScope.openOnly,
    DateTime? generatedAt,
  }) async {
    final now = generatedAt ?? DateTime.now();
    final pdfBytes = await buildPdfReport(
      profile: profile,
      defects: defects,
      milestones: milestones,
      scope: scope,
      generatedAt: now,
    );
    final stamp = DateFormat('yyyyMMdd').format(now);
    final fileName = 'opleverpunten_nazorg_$stamp.pdf';
    final file = XFile.fromData(
      pdfBytes,
      mimeType: 'application/pdf',
      name: fileName,
    );
    return _shareHandler(
      ShareParams(
        files: [file],
        fileNameOverrides: [fileName],
        subject: 'PDF Opleverpunten ${profile.homeName} (${profile.address})',
        text:
            'Overzicht opleverpunten voor ${profile.homeName} (${profile.address}).',
      ),
    );
  }
}
