import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:heijmans_two_home/models/delivery_defect.dart';
import 'package:heijmans_two_home/models/dossier_item.dart';
import 'package:heijmans_two_home/models/home_profile.dart';
import 'package:heijmans_two_home/models/house_passport.dart';
import 'package:heijmans_two_home/models/maintenance_task.dart';
import 'package:heijmans_two_home/models/mjop_models.dart';
import 'package:heijmans_two_home/models/seasonal_walkthrough_session.dart';
import 'package:heijmans_two_home/models/warranty_timeline_item.dart';
import 'package:heijmans_two_home/models/weather_alert.dart';
import 'package:heijmans_two_home/screens/dossier_screen.dart';
import 'package:heijmans_two_home/screens/profile_screen.dart';
import 'package:heijmans_two_home/services/dossier_file_store.dart';
import 'package:heijmans_two_home/services/dossier_pdf_export_service.dart';
import 'package:heijmans_two_home/services/home_repository.dart';
import 'package:heijmans_two_home/services/notification_scheduler_service.dart';
import 'package:heijmans_two_home/state/home_controller.dart';
import 'package:heijmans_two_home/theme/app_theme.dart';
import 'package:heijmans_two_home/widgets/add_dossier_sheet.dart';
import 'package:heijmans_two_home/widgets/backup_restore_helper.dart';
import 'package:heijmans_two_home/widgets/task_detail_sheet.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('nl_NL');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('1.2 DossierAttachment, DossierDocument & WarrantyTimelineItem', () {
    test('legacy DossierDocument.fromJson without attachments defaults to empty list', () {
      final legacyJson = {
        'id': 'doc_legacy',
        'title': 'Oud rapport',
        'type': 'maintenanceReport',
        'categoryName': 'Verwarming & Warmtepomp',
        'date': '2026-06-01T00:00:00.000',
        'provider': 'Installateur X',
        'warrantyUntil': '2031-06-01T00:00:00.000',
      };

      final doc = DossierDocument.fromJson(legacyJson);
      expect(doc.id, 'doc_legacy');
      expect(doc.attachments, isEmpty);
      expect(doc.warrantyUntil, DateTime(2031, 6, 1));
    });

    test('DossierAttachment and DossierDocument round-trip JSON serialization', () {
      final att = DossierAttachment(
        id: 'att_1',
        fileName: 'warmtepomp-beurt-2027.pdf',
        mimeType: 'application/pdf',
        relativePath: 'dossier_attachments/doc_1/att_1_warmtepomp-beurt-2027.pdf',
        sizeBytes: 245760,
        addedAt: DateTime(2027, 3, 14, 10, 30),
      );
      final doc = DossierDocument(
        id: 'doc_1',
        title: 'Warmtepomp onderhoud 2027',
        type: DossierDocumentType.maintenanceReport,
        categoryName: 'Verwarming & Warmtepomp',
        date: DateTime(2027, 3, 14),
        provider: 'Heijmans Service',
        referenceNumber: 'INV-2027-01',
        warrantyUntil: DateTime(2029, 3, 14),
        attachments: [att],
      );

      final decoded = DossierDocument.fromJson(
        jsonDecode(jsonEncode(doc.toJson())) as Map<String, dynamic>,
      );

      expect(decoded.attachments.length, 1);
      final decodedAtt = decoded.attachments.first;
      expect(decodedAtt.id, 'att_1');
      expect(decodedAtt.fileName, 'warmtepomp-beurt-2027.pdf');
      expect(decodedAtt.mimeType, 'application/pdf');
      expect(decodedAtt.isPdf, isTrue);
      expect(decodedAtt.isImage, isFalse);
      expect(decodedAtt.sizeBytes, 245760);
      expect(decodedAtt.formattedSize, '240 KB');
      expect(decodedAtt.relativePath, att.relativePath);
      expect(decodedAtt.addedAt, att.addedAt);
    });

    test('WarrantyTimelineItem.compute classifies active, expiringSoon, expired', () {
      final ref = DateTime(2027, 6, 1);

      final active = WarrantyTimelineItem.compute(
        id: 'a',
        title: 'Zonnepanelen',
        subtitle: 'Installatie',
        sourceKind: WarrantySourceKind.installation,
        startDate: DateTime(2026, 6, 1),
        endDate: DateTime(2036, 6, 1),
        leadDays: 30,
        referenceDate: ref,
      );
      expect(active.status, WarrantyStatus.active);
      expect(active.progress, inInclusiveRange(0.09, 0.11));

      final soon = WarrantyTimelineItem.compute(
        id: 'b',
        title: 'WTW-unit',
        subtitle: 'Installatie',
        sourceKind: WarrantySourceKind.installation,
        startDate: DateTime(2025, 6, 19),
        endDate: DateTime(2027, 6, 19),
        leadDays: 30,
        referenceDate: ref,
      );
      expect(soon.status, WarrantyStatus.expiringSoon);
      expect(soon.daysRemaining, 18);
      expect(soon.remainingLabel, 'Nog 18 dagen');

      final expired = WarrantyTimelineItem.compute(
        id: 'c',
        title: 'Quooker',
        subtitle: 'Document',
        sourceKind: WarrantySourceKind.document,
        startDate: DateTime(2025, 1, 1),
        endDate: DateTime(2027, 5, 20),
        leadDays: 30,
        referenceDate: ref,
      );
      expect(expired.status, WarrantyStatus.expired);
      expect(expired.daysRemaining, -12);
      expect(expired.progress, 1.0);
      expect(expired.remainingLabel, '12 dagen verlopen');
    });
  });

  group('2.1 DossierFileStore', () {
    late Directory tempRoot;
    late DossierFileStore store;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('dossier_store_test_');
      store = DossierFileStore(
        baseDirectoryProvider: () async => tempRoot,
        clock: () => DateTime(2026, 12, 15, 12, 0),
      );
    });

    tearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('copies local file into dossier_attachments/<docId>/ and reads back', () async {
      final srcDir = await Directory.systemTemp.createTemp('dossier_src_');
      try {
        final srcFile = File('${srcDir.path}/factuur warmtepomp.pdf');
        final bytes = Uint8List.fromList(utf8.encode('%PDF-1.4 test content'));
        await srcFile.writeAsBytes(bytes);

        final attachment = await store.saveFile(
          docId: 'doc_42',
          sourceFile: srcFile,
        );

        expect(attachment.fileName, 'factuur warmtepomp.pdf');
        expect(attachment.mimeType, 'application/pdf');
        expect(attachment.sizeBytes, bytes.length);
        expect(
          attachment.relativePath,
          startsWith('dossier_attachments/doc_42/'),
        );
        expect(await store.exists(attachment.relativePath), isTrue);

        // Deleting original source file must not break our stored copy.
        await srcFile.delete();
        final readBack = await store.readBytes(attachment.relativePath);
        expect(readBack, bytes);
      } finally {
        if (await srcDir.exists()) await srcDir.delete(recursive: true);
      }
    });

    test('rejects files larger than 15 MB with DossierFileStoreException', () async {
      final oversized = Uint8List(DossierFileStore.maxFileSizeBytes + 1);
      await expectLater(
        () => store.saveBytes(
          docId: 'doc_big',
          bytes: oversized,
          fileName: 'te_groot.pdf',
        ),
        throwsA(
          isA<DossierFileStoreException>().having(
            (e) => e.message,
            'message',
            contains('15 MB'),
          ),
        ),
      );
    });

    test('handles missing files and blocks path traversal safely', () async {
      expect(await store.resolveFile('../secret.txt'), isNull);
      expect(await store.resolveFile('/etc/passwd'), isNull);
      expect(await store.resolveFile('other_folder/file.pdf'), isNull);
      expect(
        await store.exists('dossier_attachments/doc_x/nonexistent.pdf'),
        isFalse,
      );
      expect(
        await store.readBytes('dossier_attachments/doc_x/nonexistent.pdf'),
        isNull,
      );
    });

    test('deletes individual attachments and all files for a document', () async {
      final a1 = await store.saveBytes(
        docId: 'doc_del',
        bytes: Uint8List.fromList([1, 2, 3]),
        fileName: 'foto1.jpg',
      );
      final a2 = await store.saveBytes(
        docId: 'doc_del',
        bytes: Uint8List.fromList([4, 5, 6]),
        fileName: 'rapport.pdf',
      );

      await store.deleteAttachment(a1);
      expect(await store.exists(a1.relativePath), isFalse);
      expect(await store.exists(a2.relativePath), isTrue);

      await store.deleteAllForDocument('doc_del', attachments: [a2]);
      expect(await store.exists(a2.relativePath), isFalse);
      final docDir = Directory('${tempRoot.path}/dossier_attachments/doc_del');
      expect(await docDir.exists(), isFalse);
    });
  });

  group('2.2 HomeRepository JSON backup & restore', () {
    test('exports and parses complete PersistedHomeState across Waves 1-4', () {
      final repo = HomeRepository();
      final state = PersistedHomeState(
        profile: HomeProfile.initial().copyWith(
          homeName: 'Kavel 14 Bosrijk',
          address: 'Beukenlaan 14, Eindhoven',
          deliveryDate: DateTime(2026, 4, 15),
          hasQuooker: true,
          hasWaterSoftener: true,
          hasCompletedOnboarding: true,
          warrantyLeadDays: 60,
        ),
        logsByTaskId: {
          'heat_pump_tech_service': [
            MaintenanceLogEntry(
              id: 'log_1',
              completedAt: DateTime(2026, 11, 1),
              performedBy: 'Heijmans Service',
              notes: 'Druk gecontroleerd op 1.8 bar',
              costEuro: 149.50,
              dossierItemId: 'doc_wp_2026',
            ),
          ],
        },
        usageByTaskId: {'water_quooker_cube': 1250},
        customTasks: [
          const MaintenanceTask(
            id: 'custom_1',
            title: 'Buitenkraan aftappen',
            component: 'Tuin',
            category: MaintenanceCategory.exterior,
            description: 'Voor de winter aftappen.',
            baseIntervalDays: 365,
            intervalSummary: '1x per jaar',
            performer: PerformerType.resident,
            triggerType: TriggerType.calendar,
            seasonalBundle: SeasonalBundle.autumn,
            isCustom: true,
          ),
        ],
        dossierDocuments: [
          DossierDocument(
            id: 'doc_wp_2026',
            title: 'Servicebeurt Warmtepomp',
            type: DossierDocumentType.maintenanceReport,
            categoryName: 'Verwarming & Warmtepomp',
            date: DateTime(2026, 11, 1),
            warrantyUntil: DateTime(2028, 11, 1),
            attachments: [
              DossierAttachment(
                id: 'att_wp',
                fileName: 'rapport.pdf',
                mimeType: 'application/pdf',
                relativePath: 'dossier_attachments/doc_wp_2026/att_wp_rapport.pdf',
                sizeBytes: 4096,
                addedAt: DateTime(2026, 11, 1),
              ),
            ],
          ),
        ],
        installations: const [
          HomeInstallation(
            id: 'inst_heatpump',
            name: 'Warmtepomp',
            categoryName: 'Verwarming & Warmtepomp',
            brandModel: 'NIBE S1255',
            installerName: 'Heijmans',
            installerPhone: '088-1234567',
            serialNumber: 'SN-9988',
            warrantyYears: 5,
          ),
        ],
        passportRooms: const [
          HomeRoom(
            id: 'room_living',
            name: 'Woonkamer',
            iconName: 'weekend',
            paints: [
              PaintColorSpec(
                id: 'paint_1',
                surface: 'Hoofdwand',
                colorCode: 'RAL 9010',
                brand: 'Sikkens',
                swatchHex: 0xFFF1ECE1,
              ),
            ],
          ),
        ],
        taskCostOverrides: const {'vent_wtw_filter_replace': 42.5},
        customMjopItems: const [
          MjopCapitalItem(
            id: 'mjop_1',
            title: 'Buitenschilderwerk kozijnen',
            category: MaintenanceCategory.exterior,
            targetYear: 2033,
            recurrenceYears: 7,
            estimatedCostEuro: 3500,
            isCustom: true,
          ),
        ],
        disabledDefaultMjopItemIds: const {'mjop_pv_inverter'},
        currentReserveEuro: 2400,
        activeWalkthrough: SeasonalWalkthroughSession(
          season: SeasonalBundle.spring,
          taskIds: const ['vent_wtw_filter_replace', 'ext_gutters_roofs'],
          currentIndex: 1,
          completedTaskIds: const ['vent_wtw_filter_replace'],
          skippedTaskIds: const [],
          sessionTotalCostEuro: 35.0,
          startedAt: DateTime(2026, 12, 10),
        ),
        weatherSnapshot: WeatherSnapshot(
          fetchedAt: DateTime(2026, 12, 15, 8),
          latitude: 51.44,
          longitude: 5.47,
          locationName: 'Eindhoven',
          daily: [
            DailyWeatherPoint(
              date: DateTime(2026, 12, 15),
              temperature2mMin: -3.2,
              precipitationSum: 0,
              snowfallSum: 0,
              windGusts10mMax: 35,
            ),
          ],
        ),
        dismissedWeatherEventKeys: const ['frost_2026-12-15'],
        deliveryDefects: [
          DeliveryDefect(
            id: 'def_1',
            title: 'Kras op voordeurkozijn',
            room: 'Hal',
            description: 'Zichtbare kras bij scharnier',
            status: DefectStatus.reportedToHeijmans,
            createdAt: DateTime(2026, 4, 20),
            updatedAt: DateTime(2026, 4, 21),
            heijmansReference: 'HZ-1234',
          ),
        ],
      );

      final rawJson = repo.exportBackupJson(
        state,
        exportedAt: DateTime.utc(2026, 12, 15, 12),
      );
      final envelope = jsonDecode(rawJson) as Map<String, dynamic>;
      expect(envelope['schemaVersion'], HomeRepository.backupSchemaVersion);
      expect(envelope['app'], HomeRepository.backupAppId);
      expect(envelope['exportedAt'], '2026-12-15T12:00:00.000Z');

      final restored = repo.parseBackupJson(rawJson);
      expect(restored.profile.homeName, 'Kavel 14 Bosrijk');
      expect(restored.profile.warrantyLeadDays, 60);
      expect(restored.logsByTaskId['heat_pump_tech_service']?.length, 1);
      expect(restored.usageByTaskId['water_quooker_cube'], 1250);
      expect(restored.customTasks.single.id, 'custom_1');
      expect(restored.dossierDocuments.single.attachments.single.fileName, 'rapport.pdf');
      expect(restored.installations.single.serialNumber, 'SN-9988');
      expect(restored.passportRooms?.single.paints.single.colorCode, 'RAL 9010');
      expect(restored.taskCostOverrides['vent_wtw_filter_replace'], 42.5);
      expect(restored.customMjopItems.single.id, 'mjop_1');
      expect(restored.disabledDefaultMjopItemIds, {'mjop_pv_inverter'});
      expect(restored.currentReserveEuro, 2400);
      expect(restored.activeWalkthrough?.season, SeasonalBundle.spring);
      expect(restored.activeWalkthrough?.currentIndex, 1);
      expect(restored.weatherSnapshot?.locationName, 'Eindhoven');
      expect(restored.dismissedWeatherEventKeys, ['frost_2026-12-15']);
      expect(restored.deliveryDefects.single.heijmansReference, 'HZ-1234');
    });

    test('rejects invalid, wrong-app, unsupported-version, and incomplete backups', () {
      final repo = HomeRepository();

      for (final badPayload in [
        '',
        '{not valid json',
        '[]',
        jsonEncode({'app': 'other_app', 'schemaVersion': 1, 'state': {}}),
        jsonEncode({'app': 'heijmans_two_home', 'schemaVersion': 99, 'state': {}}),
        jsonEncode({'app': 'heijmans_two_home', 'schemaVersion': 1}),
        jsonEncode({
          'app': 'heijmans_two_home',
          'schemaVersion': 1,
          'state': {'profile': {'homeName': 'Missing delivery date'}},
        }),
      ]) {
        expect(
          () => repo.parseBackupJson(badPayload),
          throwsA(
            isA<BackupValidationException>().having(
              (e) => e.message,
              'message',
              contains('Ongeldig back-upbestand'),
            ),
          ),
        );
      }
    });
  });

  group('2.3 HomeController warranty timeline, cleanup & backup', () {
    late Directory tempRoot;
    late DossierFileStore store;

    setUp(() async {
      tempRoot = await Directory.systemTemp.createTemp('controller_test_');
      store = DossierFileStore(baseDirectoryProvider: () async => tempRoot);
    });

    tearDown(() async {
      if (await tempRoot.exists()) {
        await tempRoot.delete(recursive: true);
      }
    });

    test('classifies WTW expiring in 18 days as expiringSoon and recalculates on deliveryDate change', () async {
      // Delivery 2025-01-18 -> 2-year WTW warranty expires 2027-01-18 -> 18 days from 2026-12-31.
      final refDate = DateTime(2026, 12, 31);
      final controller = HomeController(
        dossierFileStore: store,
        clock: () => refDate,
      );
      await controller.updateProfile(
        controller.profile.copyWith(
          deliveryDate: DateTime(2025, 1, 18),
          warrantyLeadDays: 30,
        ),
      );

      final explicitDocExpiry = DateTime(2028, 8, 1);
      await controller.addDossierDocument(
        DossierDocument(
          id: 'doc_explicit_w',
          title: 'Extra garantie keuken',
          type: DossierDocumentType.warranty,
          categoryName: 'Algemeen',
          date: DateTime(2025, 2, 1),
          warrantyUntil: explicitDocExpiry,
        ),
      );

      final items = controller.warrantyTimelineItems;
      expect(items, isNotEmpty);
      // Sorted ascending by endDate.
      for (var i = 1; i < items.length; i++) {
        expect(
          items[i].endDate.isBefore(items[i - 1].endDate),
          isFalse,
        );
      }

      final wtw = items.firstWhere((e) => e.sourceId == 'inst_wtw');
      expect(wtw.status, WarrantyStatus.expiringSoon);
      expect(wtw.daysRemaining, 18);
      expect(wtw.endDate, DateTime(2027, 1, 18));

      // Changing deliveryDate shifts installation warranties while keeping doc warrantyUntil.
      await controller.updateProfile(
        controller.profile.copyWith(deliveryDate: DateTime(2026, 6, 1)),
      );
      final updatedItems = controller.warrantyTimelineItems;
      final updatedWtw = updatedItems.firstWhere((e) => e.sourceId == 'inst_wtw');
      expect(updatedWtw.endDate, DateTime(2028, 6, 1));
      expect(updatedWtw.status, WarrantyStatus.active);

      final docItem = updatedItems.firstWhere((e) => e.sourceId == 'doc_explicit_w');
      expect(docItem.endDate, explicitDocExpiry);
    });

    test('deleting a dossier document cleans up all stored attachment files', () async {
      final controller = HomeController(dossierFileStore: store);
      const docId = 'doc_with_files';
      final a1 = await store.saveBytes(
        docId: docId,
        bytes: Uint8List.fromList([10, 20]),
        fileName: 'a.pdf',
      );
      final a2 = await store.saveBytes(
        docId: docId,
        bytes: Uint8List.fromList([30, 40]),
        fileName: 'b.jpg',
      );

      await controller.addDossierDocument(
        DossierDocument(
          id: docId,
          title: 'Factuur + foto',
          type: DossierDocumentType.invoice,
          categoryName: 'Algemeen',
          date: DateTime(2026, 12, 1),
          attachments: [a1, a2],
        ),
      );

      expect(await store.exists(a1.relativePath), isTrue);
      expect(await store.exists(a2.relativePath), isTrue);

      await controller.deleteDossierDocument(docId);
      expect(controller.dossierDocuments.any((d) => d.id == docId), isFalse);
      expect(await store.exists(a1.relativePath), isFalse);
      expect(await store.exists(a2.relativePath), isFalse);
    });

    test('completeTask saves attachments and warrantyUntil on linked dossier document', () async {
      final controller = HomeController(dossierFileStore: store);
      const docId = 'doc_service_hp';
      final photo = await store.saveBytes(
        docId: docId,
        bytes: Uint8List.fromList([1, 2, 3, 4]),
        fileName: 'monteur-bon.jpg',
      );

      await controller.completeTask(
        taskId: 'heat_pump_tech_service',
        performedBy: 'Heijmans Service',
        saveToDossier: true,
        documentId: docId,
        documentTitle: 'Servicebeurt Warmtepomp 2026',
        documentWarrantyUntil: DateTime(2028, 12, 15),
        documentAttachments: [photo],
      );

      final linked = controller.documentsForTask('heat_pump_tech_service');
      expect(linked.any((d) => d.id == docId), isTrue);
      final savedDoc = linked.firstWhere((d) => d.id == docId);
      expect(savedDoc.attachments.single.fileName, 'monteur-bon.jpg');
      expect(savedDoc.warrantyUntil, DateTime(2028, 12, 15));
    });

    test('exportBackupJson and restoreBackupJson round-trip controller state and resync notifications', () async {
      final source = HomeController(
        dossierFileStore: store,
        notificationClient: _StubNotificationClient(),
      );
      await source.completeOnboarding(
        source.profile.copyWith(
          homeName: 'Woning Backup Test',
          hasWaterSoftener: true,
        ),
      );
      await source.completeTask(
        taskId: 'vent_wtw_filter_replace',
        performedBy: 'Bewoner',
        costEuro: 39.95,
        notes: 'F7 filters geplaatst',
      );

      final backupJson = source.exportBackupJson();

      // Create a fresh controller with granted notification permission and restore.
      SharedPreferences.setMockInitialValues({});
      final notifClient = _StubNotificationClient();
      final target = HomeController(
        dossierFileStore: store,
        notificationClient: notifClient,
      );
      await target.init();
      final syncsBeforeRestore = notifClient.syncCalls;
      expect(target.profile.homeName, isNot('Woning Backup Test'));

      await target.restoreBackupJson(backupJson);
      expect(target.profile.homeName, 'Woning Backup Test');
      expect(target.profile.hasWaterSoftener, isTrue);
      expect(
        target.logsByTaskId['vent_wtw_filter_replace']?.single.costEuro,
        39.95,
      );
      expect(notifClient.syncCalls, greaterThan(syncsBeforeRestore));
    });
  });

  group('3.1 DossierPdfExportService', () {
    test('generates valid non-empty PDF bytes for empty-history and populated-history states', () async {
      final pdfService = DossierPdfExportService();

      // Empty history state
      final emptyController = HomeController();
      final emptyBytes = await pdfService.buildFromController(
        emptyController,
        generatedAt: DateTime(2026, 12, 15),
      );
      expect(emptyBytes.length, greaterThan(1000));
      expect(utf8.decode(emptyBytes.sublist(0, 5)), '%PDF-');

      // Populated history + attachments + warranties state
      final populatedController = HomeController();
      await populatedController.completeOnboarding(
        populatedController.profile.copyWith(
          homeName: 'Kavel 7 Parkwijk',
          address: 'Lindenhof 7, Utrecht',
          hasQuooker: true,
        ),
      );
      await populatedController.completeTask(
        taskId: 'heat_pump_tech_service',
        performedBy: 'Heijmans Klimaat',
        costEuro: 175.0,
        notes: 'Jaarlijkse garantiebeurt uitgevoerd',
        saveToDossier: true,
        documentTitle: 'Onderhoudsrapport Warmtepomp',
        documentReference: 'WP-2026-09',
        documentWarrantyUntil: DateTime(2028, 12, 15),
        documentAttachments: [
          DossierAttachment(
            id: 'att_pdf',
            fileName: 'warmtepomp-2026.pdf',
            mimeType: 'application/pdf',
            relativePath: 'dossier_attachments/doc_1/att_pdf_warmtepomp-2026.pdf',
            sizeBytes: 120000,
            addedAt: DateTime(2026, 12, 15),
          ),
        ],
      );

      final populatedBytes = await pdfService.buildFromController(
        populatedController,
        generatedAt: DateTime(2026, 12, 15),
      );
      expect(populatedBytes.length, greaterThan(emptyBytes.length));
      expect(utf8.decode(populatedBytes.sublist(0, 5)), '%PDF-');
    });
  });

  Widget wrapApp(Widget child) {
    return MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('nl', 'NL'),
      supportedLocales: const [Locale('nl', 'NL')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: child,
    );
  }

  group('4.1 DossierScreen timeline, attachment chips & PDF/JSON menu', () {
    testWidgets('renders Garantie-tijdlijn badges, local & missing attachment chips, and PDF menu action', (
      WidgetTester tester,
    ) async {
      final memoryStore = _InMemoryDossierFileStore();
      final refDate = DateTime(2026, 12, 31);
      final controller = HomeController(
        dossierFileStore: memoryStore,
        clock: () => refDate,
      );
      await controller.updateProfile(
        controller.profile.copyWith(
          deliveryDate: DateTime(2025, 1, 18),
          warrantyLeadDays: 30,
        ),
      );

      final presentPdf = await memoryStore.saveBytes(
        docId: 'doc_pdf',
        bytes: Uint8List.fromList(utf8.encode('%PDF-1.4 sample')),
        fileName: 'warmtepomp-beurt-2027.pdf',
      );
      final missingAtt = DossierAttachment(
        id: 'att_missing',
        fileName: 'oude-factuur.pdf',
        mimeType: 'application/pdf',
        relativePath: 'dossier_attachments/doc_pdf/att_missing_oude-factuur.pdf',
        sizeBytes: 12000,
        addedAt: DateTime(2026, 1, 1),
      );

      await controller.addDossierDocument(
        DossierDocument(
          id: 'doc_pdf',
          title: 'Warmtepomp Factuur 2027',
          type: DossierDocumentType.invoice,
          categoryName: 'Verwarming & Warmtepomp',
          date: DateTime(2026, 12, 1),
          warrantyUntil: DateTime(2026, 12, 20), // expired
          attachments: [presentPdf, missingAtt],
        ),
      );

      var pdfExportCalled = false;
      final fakePdfService = DossierPdfExportService(
        layoutHandler: ({required onLayout, required name}) async {
          pdfExportCalled = true;
          return true;
        },
      );

      await tester.pumpWidget(
        wrapApp(
          DossierScreen(
            controller: controller,
            pdfExportService: fakePdfService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Warranty timeline header & status badges
      expect(find.text('Garantie-tijdlijn'), findsOneWidget);
      expect(find.text('Verloopt binnenkort'), findsWidgets);
      expect(find.text('Verlopen'), findsWidgets);
      expect(find.text('Actief'), findsWidgets);
      expect(find.text('Nog 18 dagen'), findsOneWidget);

      // Scroll down inside the Documents ListView to verify attachment chips
      final verticalList = find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(
        find.text('Bestand niet lokaal op dit apparaat'),
        250,
        scrollable: verticalList,
      );
      await tester.pumpAndSettle();

      expect(find.text('Warmtepomp Factuur 2027'), findsOneWidget);
      expect(
        find.textContaining('warmtepomp-beurt-2027.pdf'),
        findsOneWidget,
      );
      expect(
        find.text('Bestand niet lokaal op dit apparaat'),
        findsOneWidget,
      );

      // Trigger PDF export via overflow menu
      await tester.tap(find.byTooltip('Exporteren & back-up'));
      await tester.pumpAndSettle();
      expect(find.text('Exporteer als PDF'), findsOneWidget);
      expect(find.text('Back-up exporteren (JSON)'), findsOneWidget);
      expect(find.text('Back-up herstellen'), findsOneWidget);

      await tester.tap(find.text('Exporteer als PDF'));
      await tester.pumpAndSettle();
      expect(pdfExportCalled, isTrue);
    });
  });

  group('4.2 Sheets warranty/attachment pickers & ProfileScreen backup/restore', () {
    testWidgets('AddDossierSheet allows setting Garantie t/m date and saves document', (
      WidgetTester tester,
    ) async {
      final controller = HomeController();

      await tester.pumpWidget(
        wrapApp(
          Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () =>
                    showAddDossierSheet(context, controller: controller),
                child: const Text('Open sheet'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open sheet'));
      await tester.pumpAndSettle();

      expect(find.text('Document toevoegen aan dossier'), findsOneWidget);
      expect(find.text('Garantie t/m (optioneel)'), findsOneWidget);
      expect(find.text('Bijlagen (foto of PDF)'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Titel (bijv. Onderhoudsrapport Warmtepomp 2027)',
        ),
        'Garantie Keukenapparatuur',
      );

      // Open date picker and accept default date (+2 years)
      await tester.ensureVisible(find.text('Garantie t/m (optioneel)'));
      await tester.tap(find.text('Garantie t/m (optioneel)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('OK'));
      await tester.pumpAndSettle();

      expect(find.text('Geen einddatum ingesteld'), findsNothing);

      await tester.ensureVisible(find.text('Opslaan in dossier'));
      await tester.tap(find.text('Opslaan in dossier'));
      await tester.pumpAndSettle();

      final saved = controller.dossierDocuments.firstWhere(
        (d) => d.title == 'Garantie Keukenapparatuur',
      );
      expect(saved.warrantyUntil, isNotNull);
    });

    testWidgets('TaskDetailSheet displays attachment and warranty date controls when saving to Dossier', (
      WidgetTester tester,
    ) async {
      final controller = HomeController();

      await tester.pumpWidget(
        wrapApp(
          Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () => showTaskDetailSheet(
                  context,
                  controller: controller,
                  taskId: 'heat_pump_tech_service',
                ),
                child: const Text('Open taak'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open taak'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Markeer als uitgevoerd'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text('Markeer als uitgevoerd'));
      await tester.pumpAndSettle();

      // Warranty task enables saveToDossier by default
      await tester.scrollUntilVisible(
        find.text('Bijlagen (foto of PDF)'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text('Garantie t/m (optioneel)'), findsOneWidget);
      expect(find.text('Bijlagen (foto of PDF)'), findsOneWidget);
      expect(find.text('Camera'), findsOneWidget);
      expect(find.text('PDF / bestand'), findsOneWidget);
    });

    testWidgets('ProfileScreen Back-up & Herstel confirms before replacing state and rejects corrupt JSON', (
      WidgetTester tester,
    ) async {
      // Prepare valid backup payload from another home
      final backupSource = HomeController();
      await backupSource.completeOnboarding(
        backupSource.profile.copyWith(
          homeName: 'Herstelde Woning 99',
          address: 'Parklaan 99, Breda',
          hasWaterSoftener: true,
        ),
      );
      final validJson = backupSource.exportBackupJson();

      // Target controller with initial state
      SharedPreferences.setMockInitialValues({});
      final target = HomeController();
      await target.completeOnboarding(
        target.profile.copyWith(homeName: 'Huidige Woning'),
      );

      String? nextPickedJson = '{corrupt json';

      await tester.pumpWidget(
        wrapApp(
          ProfileScreen(
            controller: target,
            backupHelper: BackupRestoreHelper(
              jsonPicker: () async => nextPickedJson,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Back-up & Herstel'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.scrollUntilVisible(
        find.text('Back-up herstellen'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // 1. Corrupt JSON is rejected without touching existing state
      await tester.tap(find.text('Back-up herstellen'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ongeldig back-upbestand'), findsOneWidget);
      expect(target.profile.homeName, 'Huidige Woning');

      // 2. Valid JSON shows confirmation dialog; cancelling keeps state intact
      nextPickedJson = validJson;
      await tester.tap(find.text('Back-up herstellen'));
      await tester.pumpAndSettle();
      expect(find.text('Back-up herstellen?'), findsOneWidget);
      expect(find.text('Herstelde Woning 99'), findsOneWidget);

      await tester.tap(find.text('Annuleren'));
      await tester.pumpAndSettle();
      expect(target.profile.homeName, 'Huidige Woning');

      // 3. Confirming replaces local state
      await tester.tap(find.text('Back-up herstellen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Herstellen'));
      await tester.pumpAndSettle();

      expect(target.profile.homeName, 'Herstelde Woning 99');
      expect(target.profile.hasWaterSoftener, isTrue);
    });
  });
}

class _InMemoryDossierFileStore extends DossierFileStore {
  final Map<String, Uint8List> _files = {};
  int _seq = 0;

  @override
  Future<DossierAttachment> saveBytes({
    required String docId,
    required Uint8List bytes,
    required String fileName,
    String? mimeType,
  }) async {
    _seq += 1;
    final id = 'mem_$_seq';
    final rel = 'dossier_attachments/$docId/${id}_$fileName';
    _files[rel] = Uint8List.fromList(bytes);
    return DossierAttachment(
      id: id,
      fileName: fileName,
      mimeType: mimeType ?? inferMimeType(fileName),
      relativePath: rel,
      sizeBytes: bytes.length,
      addedAt: DateTime(2026, 12, 15),
    );
  }

  @override
  Future<bool> exists(String relativePath) async =>
      _files.containsKey(relativePath);

  @override
  Future<Uint8List?> readBytes(String relativePath) async =>
      _files[relativePath];

  @override
  Future<void> deleteByRelativePath(String relativePath) async {
    _files.remove(relativePath);
  }

  @override
  Future<void> deleteAllForDocument(
    String docId, {
    Iterable<DossierAttachment> attachments = const [],
  }) async {
    for (final a in attachments) {
      _files.remove(a.relativePath);
    }
  }
}

class _StubNotificationClient implements LocalNotificationClient {
  int syncCalls = 0;

  @override
  Future<void> initialize({
    required ValueChanged<String> onNotificationTap,
  }) async {}

  @override
  Future<String?> getInitialNotificationPayload() async => null;

  @override
  Future<NotificationPermissionStatus> getPermissionStatus() async =>
      NotificationPermissionStatus.granted;

  @override
  Future<NotificationPermissionStatus> requestPermission() async =>
      NotificationPermissionStatus.granted;

  @override
  Future<void> syncPlan(List<ScheduledNotificationItem> plan) async {
    syncCalls += 1;
  }

  @override
  Future<void> cancelAll() async {}

  @override
  Future<void> showTestNotification() async {}

  @override
  Future<bool> openSystemSettings() async => true;
}
