import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/dossier_item.dart';
import '../models/home_profile.dart';
import '../models/maintenance_task.dart';
import '../models/warranty_timeline_item.dart';
import '../state/home_controller.dart';

typedef PdfLayoutHandler =
    Future<bool> Function({
      required LayoutCallback onLayout,
      required String name,
    });

typedef PdfShareHandler =
    Future<bool> Function({required Uint8List bytes, required String filename});

/// Generates a structured, printable multi-section Dutch Woningdossier PDF.
class DossierPdfExportService {
  DossierPdfExportService({
    PdfLayoutHandler? layoutHandler,
    PdfShareHandler? shareHandler,
  }) : _layoutHandler = layoutHandler ?? _defaultLayoutHandler,
       _shareHandler = shareHandler ?? _defaultShareHandler;

  final PdfLayoutHandler _layoutHandler;
  final PdfShareHandler _shareHandler;

  static Future<bool> _defaultLayoutHandler({
    required LayoutCallback onLayout,
    required String name,
  }) {
    return Printing.layoutPdf(onLayout: onLayout, name: name);
  }

  static Future<bool> _defaultShareHandler({
    required Uint8List bytes,
    required String filename,
  }) {
    return Printing.sharePdf(bytes: bytes, filename: filename);
  }

  /// Generates valid PDF bytes directly from a [HomeController].
  Future<Uint8List> buildFromController(
    HomeController controller, {
    DateTime? generatedAt,
  }) {
    return buildWoningdossierPdf(
      profile: controller.profile,
      healthScore: controller.healthScore,
      installations: controller.installations,
      warrantyItems: controller.warrantyTimelineItems,
      logsByTaskId: controller.logsByTaskId,
      allTasks: controller.allKnownTasks,
      documents: controller.dossierDocuments,
      generatedAt: generatedAt,
    );
  }

  /// Opens the native OS print/preview sheet for the generated Woningdossier PDF.
  Future<bool> layoutWoningdossierPdf(
    HomeController controller, {
    DateTime? generatedAt,
  }) {
    final now = generatedAt ?? DateTime.now();
    final stamp = DateFormat('yyyyMMdd').format(now);
    final fileName = 'woningdossier_$stamp.pdf';
    return _layoutHandler(
      name: fileName,
      onLayout: (_) => buildFromController(controller, generatedAt: now),
    );
  }

  /// Shares the generated Woningdossier PDF via the OS share sheet.
  Future<bool> shareWoningdossierPdf(
    HomeController controller, {
    DateTime? generatedAt,
  }) async {
    final now = generatedAt ?? DateTime.now();
    final stamp = DateFormat('yyyyMMdd').format(now);
    final fileName = 'woningdossier_$stamp.pdf';
    final bytes = await buildFromController(controller, generatedAt: now);
    return _shareHandler(bytes: bytes, filename: fileName);
  }

  /// Builds the multi-section Dutch Woningdossier PDF bytes.
  Future<Uint8List> buildWoningdossierPdf({
    required HomeProfile profile,
    required int healthScore,
    required List<HomeInstallation> installations,
    required List<WarrantyTimelineItem> warrantyItems,
    required Map<String, List<MaintenanceLogEntry>> logsByTaskId,
    required List<MaintenanceTask> allTasks,
    required List<DossierDocument> documents,
    DateTime? generatedAt,
  }) async {
    final now = generatedAt ?? DateTime.now();
    final dateFmt = DateFormat('d MMM yyyy', 'nl_NL');

    final forestColor = PdfColor.fromInt(0xFF1F4E46);
    final warmTint = PdfColor.fromInt(0xFFF6F5F0);
    final borderGrey = PdfColor.fromInt(0xFFD6DBD8);
    final mutedText = PdfColor.fromInt(0xFF5D6B66);

    final tasksById = {for (final t in allTasks) t.id: t};

    // Flatten and sort all maintenance log entries chronologically (newest first).
    final flattenedLogs =
        <({String componentAndTask, MaintenanceLogEntry entry})>[];
    for (final mapEntry in logsByTaskId.entries) {
      final task = tasksById[mapEntry.key];
      final label = task != null
          ? '${task.component} - ${task.title}'
          : mapEntry.key;
      for (final log in mapEntry.value) {
        flattenedLogs.add((componentAndTask: label, entry: log));
      }
    }
    flattenedLogs.sort(
      (a, b) => b.entry.completedAt.compareTo(a.entry.completedAt),
    );

    final activeSystems = <String>[
      profile.heatingType.label,
      if (profile.hasWtw) 'WTW-ventilatie',
      if (profile.hasSolarPanels) 'Zonnepanelen & omvormer',
      if (profile.hasQuooker)
        profile.hasQuookerCube ? 'Quooker + CUBE' : 'Quooker',
      if (profile.hasWaterSoftener) 'Waterontharder',
      if (profile.hasSedumRoof) 'Sedumdak / groendak',
      if (profile.hasGarageDoor) 'Garagedeur',
      if (profile.hasVve) 'VvE (MJOP)',
    ];

    final doc = pw.Document(
      title: 'Woningdossier - ${profile.homeName}',
      author: 'Heijmans TWO Home',
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        header: (context) {
          if (context.pageNumber == 1) return pw.SizedBox.shrink();
          return pw.Container(
            margin: const pw.EdgeInsets.only(bottom: 10),
            padding: const pw.EdgeInsets.only(bottom: 6),
            decoration: pw.BoxDecoration(
              border: pw.Border(
                bottom: pw.BorderSide(color: borderGrey, width: 0.6),
              ),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'Woningdossier - ${profile.homeName}',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                    color: forestColor,
                  ),
                ),
                pw.Text(
                  profile.address,
                  style: pw.TextStyle(fontSize: 8.5, color: mutedText),
                ),
              ],
            ),
          );
        },
        footer: (context) => pw.Container(
          margin: const pw.EdgeInsets.only(top: 12),
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: pw.BoxDecoration(
            border: pw.Border(
              top: pw.BorderSide(color: borderGrey, width: 0.5),
            ),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Heijmans TWO Home - Overdrachtsdossier (${dateFmt.format(now)})',
                style: pw.TextStyle(fontSize: 8.5, color: mutedText),
              ),
              pw.Text(
                'Pagina ${context.pageNumber} van ${context.pagesCount}',
                style: pw.TextStyle(fontSize: 8.5, color: mutedText),
              ),
            ],
          ),
        ),
        build: (context) => [
          // Cover header
          pw.Container(
            padding: const pw.EdgeInsets.all(16),
            decoration: pw.BoxDecoration(
              color: forestColor,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Expanded(
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'WONINGDOSSIER',
                        style: pw.TextStyle(
                          color: PdfColor.fromInt(0xFFC8E0D8),
                          fontSize: 9,
                          fontWeight: pw.FontWeight.bold,
                          letterSpacing: 1.2,
                        ),
                      ),
                      pw.SizedBox(height: 4),
                      pw.Text(
                        profile.homeName,
                        style: pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 2),
                      pw.Text(
                        profile.address,
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 11,
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text(
                        'Opleverdatum: ${dateFmt.format(profile.deliveryDate)}  |  Exportdatum: ${dateFmt.format(now)}',
                        style: const pw.TextStyle(
                          color: PdfColors.white,
                          fontSize: 9.5,
                        ),
                      ),
                    ],
                  ),
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: pw.BoxDecoration(
                    color: warmTint,
                    borderRadius: pw.BorderRadius.circular(6),
                  ),
                  child: pw.Column(
                    children: [
                      pw.Text(
                        '$healthScore/100',
                        style: pw.TextStyle(
                          color: forestColor,
                          fontSize: 16,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.Text(
                        'Conditiescore',
                        style: pw.TextStyle(color: mutedText, fontSize: 8.5),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Section 1: Home profile & installed systems
          _sectionHeading(
            '1. Woningprofiel & geïnstalleerde systemen',
            forestColor,
          ),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: warmTint,
              borderRadius: pw.BorderRadius.circular(6),
              border: pw.Border.all(color: borderGrey, width: 0.6),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                _keyValueLine(
                  'Woning:',
                  '${profile.homeName} (${profile.address})',
                ),
                pw.SizedBox(height: 3),
                _keyValueLine(
                  'Opleverdatum:',
                  dateFmt.format(profile.deliveryDate),
                ),
                pw.SizedBox(height: 3),
                _keyValueLine(
                  'Waterhardheid:',
                  '${profile.waterHardnessDh.toStringAsFixed(1)} °dH (${profile.waterHardnessLabel})',
                ),
                pw.SizedBox(height: 3),
                _keyValueLine('Actieve systemen:', activeSystems.join(', ')),
              ],
            ),
          ),
          pw.SizedBox(height: 16),

          // Section 2: Installations & service contacts
          _sectionHeading(
            '2. Installaties & servicecontacten (${installations.length})',
            forestColor,
          ),
          if (installations.isEmpty)
            _emptyBox('Geen actieve installaties geregistreerd.', warmTint, borderGrey, mutedText)
          else
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: borderGrey, width: 0.6),
              headerDecoration: pw.BoxDecoration(color: warmTint),
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.2),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              headers: const [
                'Installatie',
                'Merk & model',
                'Serienummer',
                'Installateur',
                'Telefoon',
                'Garantie',
              ],
              data: installations
                  .map(
                    (inst) => [
                      inst.name,
                      inst.brandModel,
                      inst.serialNumber ?? '-',
                      inst.installerName,
                      inst.hasInstallerPhone ? inst.installerPhone : '-',
                      inst.warrantyYears != null
                          ? '${inst.warrantyYears} jr'
                          : '-',
                    ],
                  )
                  .toList(),
            ),
          pw.SizedBox(height: 16),

          // Section 3: Warranty overview
          _sectionHeading(
            '3. Garantie-overzicht (${warrantyItems.length})',
            forestColor,
          ),
          if (warrantyItems.isEmpty)
            _emptyBox('Geen garantietermijnen vastgelegd.', warmTint, borderGrey, mutedText)
          else
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: borderGrey, width: 0.6),
              headerDecoration: pw.BoxDecoration(color: warmTint),
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.2),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              headers: const [
                'Onderdeel / Document',
                'Bron',
                'Vervalt op',
                'Resterend',
                'Status',
              ],
              data: warrantyItems
                  .map(
                    (item) => [
                      item.title,
                      item.sourceKind.label,
                      dateFmt.format(item.endDate),
                      item.remainingLabel,
                      item.status.label,
                    ],
                  )
                  .toList(),
            ),
          pw.SizedBox(height: 16),

          // Section 4: Maintenance execution history
          _sectionHeading(
            '4. Onderhoudshistorie (${flattenedLogs.length})',
            forestColor,
          ),
          if (flattenedLogs.isEmpty)
            _emptyBox(
              'Nog geen onderhoudsuitvoeringen geregistreerd sinds oplevering.',
              warmTint,
              borderGrey,
              mutedText,
            )
          else
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: borderGrey, width: 0.6),
              headerDecoration: pw.BoxDecoration(color: warmTint),
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.2),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              headers: const [
                'Datum',
                'Onderdeel / Taak',
                'Uitgevoerd door',
                'Kosten',
                'Notities',
              ],
              data: flattenedLogs
                  .map(
                    (row) => [
                      dateFmt.format(row.entry.completedAt),
                      row.componentAndTask,
                      row.entry.performedBy,
                      row.entry.costEuro != null
                          ? 'EUR ${row.entry.costEuro!.toStringAsFixed(2).replaceAll('.', ',')}'
                          : '-',
                      row.entry.notes ?? '-',
                    ],
                  )
                  .toList(),
            ),
          pw.SizedBox(height: 16),

          // Section 5: Document register
          _sectionHeading(
            '5. Documentenregister (${documents.length})',
            forestColor,
          ),
          if (documents.isEmpty)
            _emptyBox(
              'Geen documenten in het woningdossier.',
              warmTint,
              borderGrey,
              mutedText,
            )
          else
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: borderGrey, width: 0.6),
              headerDecoration: pw.BoxDecoration(color: warmTint),
              headerStyle: pw.TextStyle(
                fontSize: 8.5,
                fontWeight: pw.FontWeight.bold,
              ),
              cellStyle: const pw.TextStyle(fontSize: 8.2),
              cellPadding: const pw.EdgeInsets.symmetric(
                horizontal: 6,
                vertical: 5,
              ),
              headers: const [
                'Titel',
                'Type',
                'Datum',
                'Referentie',
                'Garantie t/m',
                'Bijlagen',
              ],
              data: documents
                  .map(
                    (d) => [
                      d.title,
                      d.type.label,
                      dateFmt.format(d.date),
                      d.referenceNumber ?? '-',
                      d.warrantyUntil != null
                          ? dateFmt.format(d.warrantyUntil!)
                          : '-',
                      d.attachments.isEmpty
                          ? '-'
                          : d.attachments.map((a) => a.fileName).join(', '),
                    ],
                  )
                  .toList(),
            ),
        ],
      ),
    );

    return doc.save();
  }

  pw.Widget _sectionHeading(String text, PdfColor color) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Text(
        text,
        style: pw.TextStyle(
          fontSize: 12,
          fontWeight: pw.FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  pw.Widget _keyValueLine(String label, String value) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.SizedBox(
          width: 105,
          child: pw.Text(
            label,
            style: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
          ),
        ),
        pw.Expanded(
          child: pw.Text(value, style: const pw.TextStyle(fontSize: 9)),
        ),
      ],
    );
  }

  pw.Widget _emptyBox(
    String message,
    PdfColor fill,
    PdfColor border,
    PdfColor textColor,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: fill,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: border, width: 0.6),
      ),
      child: pw.Text(
        message,
        style: pw.TextStyle(fontSize: 9, color: textColor),
      ),
    );
  }
}
