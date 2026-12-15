import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:heijmans_two_home/models/delivery_defect.dart';
import 'package:heijmans_two_home/models/home_profile.dart';
import 'package:heijmans_two_home/screens/aftercare_screen.dart';
import 'package:heijmans_two_home/screens/dossier_screen.dart';
import 'package:heijmans_two_home/screens/home_screen.dart';
import 'package:heijmans_two_home/services/home_repository.dart';
import 'package:heijmans_two_home/services/local_photo_store.dart';
import 'package:heijmans_two_home/services/nazorg_export_service.dart';
import 'package:heijmans_two_home/state/home_controller.dart';
import 'package:heijmans_two_home/theme/app_theme.dart';
import 'package:heijmans_two_home/widgets/add_defect_sheet.dart';
import 'package:share_plus/share_plus.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('nl_NL');
  });

  group('DeliveryDefect model & serialization', () {
    test('round-trips full DeliveryDefect through JSON', () {
      final created = DateTime(2026, 4, 1, 10, 30);
      final updated = DateTime(2026, 4, 5, 14, 15);
      final scheduled = DateTime(2026, 4, 12);
      final resolved = DateTime(2026, 4, 13, 16, 0);

      final defect = DeliveryDefect(
        id: 'defect_1',
        title: 'Kras op keukenkast',
        room: 'Keuken',
        description: 'Kras van 4 cm op bovenkastje links.',
        status: DefectStatus.resolved,
        createdAt: created,
        updatedAt: updated,
        resolvedAt: resolved,
        heijmansReference: 'HM-2026-0412',
        scheduledDate: scheduled,
        photoRelativePaths: const [
          'defect_photos/defect_1/img1.jpg',
          'defect_photos/defect_1/img2.jpg',
        ],
      );

      final restored = DeliveryDefect.fromJson(defect.toJson());
      expect(restored.id, 'defect_1');
      expect(restored.title, 'Kras op keukenkast');
      expect(restored.room, 'Keuken');
      expect(restored.description, 'Kras van 4 cm op bovenkastje links.');
      expect(restored.status, DefectStatus.resolved);
      expect(restored.createdAt, created);
      expect(restored.updatedAt, updated);
      expect(restored.resolvedAt, resolved);
      expect(restored.heijmansReference, 'HM-2026-0412');
      expect(restored.scheduledDate, scheduled);
      expect(restored.photoRelativePaths, [
        'defect_photos/defect_1/img1.jpg',
        'defect_photos/defect_1/img2.jpg',
      ]);
      expect(restored.isOpen, isFalse);
      expect(restored.isResolved, isTrue);
    });

    test('applies safe defaults for missing/unknown JSON fields', () {
      final restored = DeliveryDefect.fromJson({
        'id': 'defect_minimal',
        'title': 'Kier bij plint',
        'status': 'unknown_legacy_value',
      });

      expect(restored.id, 'defect_minimal');
      expect(restored.title, 'Kier bij plint');
      expect(restored.room, 'Algemeen');
      expect(restored.description, '');
      expect(restored.status, DefectStatus.open);
      expect(restored.isOpen, isTrue);
      expect(restored.resolvedAt, isNull);
      expect(restored.heijmansReference, isNull);
      expect(restored.scheduledDate, isNull);
      expect(restored.photoRelativePaths, isEmpty);
      expect(restored.updatedAt, restored.createdAt);
    });

    test('copyWith clears nullable fields when clear flags are set', () {
      final defect = DeliveryDefect(
        id: 'defect_2',
        title: 'Kitnaad badkamer',
        room: 'Badkamer',
        status: DefectStatus.resolved,
        createdAt: DateTime(2026, 3, 1),
        updatedAt: DateTime(2026, 3, 5),
        resolvedAt: DateTime(2026, 3, 5),
        heijmansReference: 'HM-99',
        scheduledDate: DateTime(2026, 3, 4),
      );

      final reopened = defect.copyWith(
        status: DefectStatus.open,
        clearResolvedAt: true,
        clearHeijmansReference: true,
        clearScheduledDate: true,
      );

      expect(reopened.status, DefectStatus.open);
      expect(reopened.resolvedAt, isNull);
      expect(reopened.heijmansReference, isNull);
      expect(reopened.scheduledDate, isNull);
    });

    test('default Dutch room presets include common Heijmans TWO rooms', () {
      expect(
        defaultDefectRoomPresets,
        containsAll(['Woonkamer', 'Keuken', 'Badkamer', 'Slaapkamer']),
      );
    });
  });

  group('AftercareMilestone computation', () {
    test('computes exact calendar offsets including month-end clamping', () {
      final delivery = DateTime(2026, 1, 31);
      final milestones = computeAftercareMilestones(
        delivery,
        referenceDate: DateTime(2026, 2, 10),
      );

      expect(milestones.length, 4);
      expect(milestones[0].targetDate, DateTime(2026, 4, 30));
      expect(milestones[1].targetDate, DateTime(2026, 7, 31));
      expect(milestones[2].targetDate, DateTime(2032, 1, 31));
      expect(milestones[3].targetDate, DateTime(2036, 1, 31));
    });

    test('marks 3-month milestone approaching within 21-day window', () {
      final delivery = DateTime(2026, 1, 1);
      // 3-month target is 2026-04-01; 75 days after Jan 1 is 2026-03-17 (15 days left)
      final reference = delivery.add(const Duration(days: 75));
      final milestones = computeAftercareMilestones(
        delivery,
        referenceDate: reference,
      );

      expect(milestones[0].status, AftercareMilestoneStatus.approaching);
      expect(milestones[0].daysRemaining, 15);
      expect(milestones[1].status, AftercareMilestoneStatus.upcoming);
      expect(milestones[2].status, AftercareMilestoneStatus.upcoming);
      expect(milestones[3].status, AftercareMilestoneStatus.upcoming);
    });

    test('marks 3m and 6m milestones passed after 6 months', () {
      final delivery = DateTime(2025, 1, 1);
      final milestones = computeAftercareMilestones(
        delivery,
        referenceDate: DateTime(2025, 8, 1),
      );

      expect(milestones[0].status, AftercareMilestoneStatus.passed);
      expect(milestones[1].status, AftercareMilestoneStatus.passed);
      expect(milestones[2].status, AftercareMilestoneStatus.upcoming);
      expect(milestones[3].status, AftercareMilestoneStatus.upcoming);
    });
  });

  group('LocalPhotoStore', () {
    late Directory tempDir;
    late LocalPhotoStore store;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('heijmans_photo_test_');
      store = LocalPhotoStore(baseDirectoryProvider: () async => tempDir);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('saves, resolves, reads, and deletes individual photo files', () async {
      final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
      final relativePath = await store.savePhotoBytes(
        defectId: 'defect_abc',
        bytes: bytes,
      );

      expect(relativePath, startsWith('defect_photos/defect_abc/'));
      expect(relativePath, endsWith('.jpg'));

      final resolvedFile = await store.resolveFile(relativePath);
      expect(resolvedFile, isNotNull);
      expect(await resolvedFile!.exists(), isTrue);

      final readBack = await store.readPhotoBytes(relativePath);
      expect(readBack, equals(bytes));

      await store.deletePhoto(relativePath);
      expect(await resolvedFile.exists(), isFalse);
      expect(await resolvedFile.parent.exists(), isFalse);
    });

    test('deletes all photos scoped to a defect', () async {
      final sourceFile = File('${tempDir.path}/incoming.png');
      await sourceFile.writeAsBytes([137, 80, 78, 71]);

      final p1 = await store.savePhotoFile(
        defectId: 'defect_99',
        sourceFile: sourceFile,
      );
      final p2 = await store.savePhotoBytes(
        defectId: 'defect_99',
        bytes: Uint8List.fromList([1, 2, 3]),
      );

      final f1 = (await store.resolveFile(p1))!;
      final f2 = (await store.resolveFile(p2))!;
      expect(await f1.exists(), isTrue);
      expect(await f2.exists(), isTrue);

      await store.deletePhotosForDefect('defect_99', relativePaths: [p1, p2]);
      expect(await f1.exists(), isFalse);
      expect(await f2.exists(), isFalse);
      expect(await f1.parent.exists(), isFalse);
    });

    test('rejects invalid path traversal attempts', () async {
      expect(await store.resolveFile('../outside.jpg'), isNull);
      expect(await store.resolveFile('/etc/passwd'), isNull);
      expect(await store.resolveFile(''), isNull);
    });
  });

  group('HomeRepository deliveryDefects persistence', () {
    test('defaults deliveryDefects to empty list on legacy JSON payload', () async {
      final legacyPayload = {
        'profile': HomeProfile.initial().toJson(),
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
      expect(loaded!.deliveryDefects, isEmpty);
    });

    test('saves and loads deliveryDefects cleanly', () async {
      SharedPreferences.setMockInitialValues({});
      final repo = HomeRepository();
      final defect = DeliveryDefect(
        id: 'defect_persist_1',
        title: 'Deur klemt',
        room: 'Hal & Trap',
        description: 'Voordeur schuurt tegen dorpel.',
        status: DefectStatus.reportedToHeijmans,
        createdAt: DateTime(2026, 4, 2, 9, 0),
        updatedAt: DateTime(2026, 4, 3, 11, 0),
        heijmansReference: 'HM-1001',
        photoRelativePaths: const ['defect_photos/defect_persist_1/a.jpg'],
      );

      await repo.save(
        PersistedHomeState(
          profile: HomeProfile.initial(),
          logsByTaskId: const {},
          usageByTaskId: const {},
          customTasks: const [],
          dossierDocuments: const [],
          installations: const [],
          deliveryDefects: [defect],
        ),
      );

      final loaded = await repo.load();
      expect(loaded, isNotNull);
      expect(loaded!.deliveryDefects.length, 1);
      final item = loaded.deliveryDefects.first;
      expect(item.id, 'defect_persist_1');
      expect(item.title, 'Deur klemt');
      expect(item.room, 'Hal & Trap');
      expect(item.status, DefectStatus.reportedToHeijmans);
      expect(item.heijmansReference, 'HM-1001');
      expect(item.photoRelativePaths, ['defect_photos/defect_persist_1/a.jpg']);
    });
  });

  group('HomeController defect CRUD & aftercare milestones', () {
    late Directory tempDir;
    late LocalPhotoStore photoStore;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      tempDir = await Directory.systemTemp.createTemp('heijmans_ctrl_test_');
      photoStore = LocalPhotoStore(baseDirectoryProvider: () async => tempDir);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('supports full status workflow, resolvedAt timestamps, and persistence', () async {
      var now = DateTime(2026, 4, 10, 9, 0);
      final controller = HomeController(
        photoStore: photoStore,
        clock: () => now,
      );
      await controller.init();

      final photoPath = await photoStore.savePhotoBytes(
        defectId: 'defect_wf',
        bytes: Uint8List.fromList([1, 2, 3, 4]),
      );
      final defect = DeliveryDefect(
        id: 'defect_wf',
        title: 'Kras op keukenkast',
        room: 'Keuken',
        description: 'Kleine kras op deur',
        createdAt: now,
        updatedAt: now,
        photoRelativePaths: [photoPath],
      );

      await controller.addDeliveryDefect(defect);
      expect(controller.deliveryDefects.length, 1);
      expect(controller.openDeliveryDefects.length, 1);

      // Transition to Gemeld bij Heijmans
      now = DateTime(2026, 4, 12, 10, 0);
      await controller.updateDefectStatus(
        'defect_wf',
        DefectStatus.reportedToHeijmans,
        heijmansReference: 'HM-2026-88',
      );
      var current = controller.findDeliveryDefectById('defect_wf')!;
      expect(current.status, DefectStatus.reportedToHeijmans);
      expect(current.heijmansReference, 'HM-2026-88');
      expect(current.resolvedAt, isNull);
      expect(controller.openDeliveryDefects.length, 1);

      // Transition to Ingepland
      now = DateTime(2026, 4, 15, 11, 0);
      final appt = DateTime(2026, 4, 22);
      await controller.updateDefectStatus(
        'defect_wf',
        DefectStatus.scheduled,
        scheduledDate: appt,
      );
      current = controller.findDeliveryDefectById('defect_wf')!;
      expect(current.status, DefectStatus.scheduled);
      expect(current.scheduledDate, appt);
      expect(current.resolvedAt, isNull);

      // Transition to Opgelost -> sets resolvedAt and decrements open count
      now = DateTime(2026, 4, 22, 15, 30);
      await controller.updateDefectStatus('defect_wf', DefectStatus.resolved);
      current = controller.findDeliveryDefectById('defect_wf')!;
      expect(current.status, DefectStatus.resolved);
      expect(current.resolvedAt, now);
      expect(controller.openDeliveryDefects, isEmpty);

      // Reload from persistence
      final reloaded = HomeController(
        photoStore: photoStore,
        clock: () => now,
      );
      await reloaded.init();
      expect(reloaded.deliveryDefects.length, 1);
      expect(reloaded.deliveryDefects.first.resolvedAt, now);

      // Reopening clears resolvedAt
      now = DateTime(2026, 4, 25, 12, 0);
      await reloaded.updateDefectStatus('defect_wf', DefectStatus.open);
      expect(reloaded.findDeliveryDefectById('defect_wf')!.resolvedAt, isNull);
      expect(reloaded.openDeliveryDefects.length, 1);

      // Deleting cleans up local photo files
      final photoFile = (await photoStore.resolveFile(photoPath))!;
      expect(await photoFile.exists(), isTrue);
      await reloaded.deleteDeliveryDefect('defect_wf');
      expect(reloaded.deliveryDefects, isEmpty);
      expect(await photoFile.exists(), isFalse);
    });

    test('recalculates aftercare milestones when deliveryDate changes without altering defects', () async {
      final now = DateTime(2026, 6, 15);
      final controller = HomeController(
        photoStore: photoStore,
        clock: () => now,
      );
      await controller.init();

      // Delivery 75 days ago -> 3-month milestone is in 16 days (approaching)
      await controller.updateProfile(
        controller.profile.copyWith(deliveryDate: DateTime(2026, 4, 1)),
      );
      await controller.addDeliveryDefect(
        DeliveryDefect(
          id: 'defect_keep',
          title: 'Scheurtje plafond',
          room: 'Woonkamer',
          createdAt: now,
          updatedAt: now,
        ),
      );

      expect(controller.hasApproachingAftercareMilestone, isTrue);
      expect(
        controller.aftercareMilestones.first.targetDate,
        DateTime(2026, 7, 1),
      );

      // Move deliveryDate to > 6 months ago -> early milestones passed
      await controller.updateProfile(
        controller.profile.copyWith(deliveryDate: DateTime(2025, 10, 1)),
      );
      expect(controller.hasApproachingAftercareMilestone, isFalse);
      expect(
        controller.aftercareMilestones[0].status,
        AftercareMilestoneStatus.passed,
      );
      expect(
        controller.aftercareMilestones[1].status,
        AftercareMilestoneStatus.passed,
      );
      // Recorded defect remains untouched
      expect(controller.deliveryDefects.length, 1);
      expect(controller.deliveryDefects.first.id, 'defect_keep');
    });
  });

  group('NazorgExportService', () {
    // Minimal valid 1x1 PNG image bytes for PDF thumbnail embedding test.
    final tinyPng = Uint8List.fromList([
      0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
      0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
      0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
      0x08, 0x02, 0x00, 0x00, 0x00, 0x90, 0x77, 0x53,
      0xDE, 0x00, 0x00, 0x00, 0x0C, 0x49, 0x44, 0x41,
      0x54, 0x08, 0xD7, 0x63, 0xF8, 0xCF, 0xC0, 0x00,
      0x00, 0x03, 0x01, 0x01, 0x00, 0x18, 0xDD, 0x8D,
      0xB0, 0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E,
      0x44, 0xAE, 0x42, 0x60, 0x82,
    ]);

    late Directory tempDir;
    late LocalPhotoStore photoStore;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('heijmans_export_test_');
      photoStore = LocalPhotoStore(baseDirectoryProvider: () async => tempDir);
    });

    tearDown(() async {
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('formats Dutch plain-text summary grouped by room with scope filtering', () {
      final profile = HomeProfile.initial().copyWith(
        homeName: 'Kavel 14',
        address: 'Zonnebloemlaan 14, Utrecht',
        deliveryDate: DateTime(2026, 3, 1),
      );
      final defects = [
        DeliveryDefect(
          id: 'd1',
          title: 'Kras op keukenkast',
          room: 'Keuken',
          description: 'Zichtbare kras op linker deurtje.',
          status: DefectStatus.open,
          createdAt: DateTime(2026, 3, 5),
          updatedAt: DateTime(2026, 3, 5),
        ),
        DeliveryDefect(
          id: 'd2',
          title: 'Kitnaad douchehoek',
          room: 'Badkamer',
          status: DefectStatus.reportedToHeijmans,
          heijmansReference: 'HM-42',
          createdAt: DateTime(2026, 3, 6),
          updatedAt: DateTime(2026, 3, 7),
        ),
        DeliveryDefect(
          id: 'd3',
          title: 'Losse deurklink',
          room: 'Woonkamer',
          status: DefectStatus.resolved,
          createdAt: DateTime(2026, 3, 2),
          updatedAt: DateTime(2026, 3, 4),
          resolvedAt: DateTime(2026, 3, 4),
        ),
      ];

      final service = NazorgExportService(photoStore: photoStore);

      final openOnlyText = service.buildPlainTextSummary(
        profile: profile,
        defects: defects,
        scope: NazorgExportScope.openOnly,
        generatedAt: DateTime(2026, 3, 10),
      );
      expect(openOnlyText, contains('Kavel 14'));
      expect(openOnlyText, contains('Zonnebloemlaan 14, Utrecht'));
      expect(openOnlyText, contains('Keuken (1)'));
      expect(openOnlyText, contains('Kras op keukenkast'));
      expect(openOnlyText, contains('Badkamer (1)'));
      expect(openOnlyText, contains('Ref: HM-42'));
      expect(openOnlyText, isNot(contains('Losse deurklink')));

      final allText = service.buildPlainTextSummary(
        profile: profile,
        defects: defects,
        scope: NazorgExportScope.all,
        generatedAt: DateTime(2026, 3, 10),
      );
      expect(allText, contains('Woonkamer (1)'));
      expect(allText, contains('Losse deurklink'));
      expect(allText, contains('[Opgelost]'));
    });

    test('builds non-empty PDF report with embedded photo thumbnails and invokes share handler', () async {
      final relPath = await photoStore.savePhotoBytes(
        defectId: 'd_pdf',
        bytes: tinyPng,
        extension: 'png',
      );
      final profile = HomeProfile.initial().copyWith(
        homeName: 'Kavel 14',
        address: 'Zonnebloemlaan 14',
        deliveryDate: DateTime(2026, 3, 1),
      );
      final defects = [
        DeliveryDefect(
          id: 'd_pdf',
          title: 'Kras op raamkozijn',
          room: 'Woonkamer',
          description: 'Kras aan binnenzijde kozijn.',
          status: DefectStatus.open,
          createdAt: DateTime(2026, 3, 8),
          updatedAt: DateTime(2026, 3, 8),
          photoRelativePaths: [relPath],
        ),
      ];
      final milestones = computeAftercareMilestones(
        profile.deliveryDate,
        referenceDate: DateTime(2026, 5, 15),
      );

      ShareParams? captured;
      final service = NazorgExportService(
        photoStore: photoStore,
        shareHandler: (params) async {
          captured = params;
          return const ShareResult('mock', ShareResultStatus.success);
        },
      );

      final pdfBytes = await service.buildPdfReport(
        profile: profile,
        defects: defects,
        milestones: milestones,
        generatedAt: DateTime(2026, 5, 15),
      );
      expect(pdfBytes.length, greaterThan(500));
      // Valid PDF magic header "%PDF-"
      expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');

      final result = await service.sharePdfReport(
        profile: profile,
        defects: defects,
        milestones: milestones,
        generatedAt: DateTime(2026, 5, 15),
      );
      expect(result.status, ShareResultStatus.success);
      expect(captured, isNotNull);
      expect(captured!.files, hasLength(1));
      expect(captured!.fileNameOverrides, ['opleverpunten_nazorg_20260515.pdf']);
    });
  });

  group('Add/Edit and Detail Defect Sheets (widget tests)', () {
    Widget wrapApp(Widget home) => MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('nl', 'NL'),
      supportedLocales: const [Locale('nl', 'NL'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

    testWidgets('creates a new defect and edits it via detail sheet', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final controller = HomeController(clock: () => DateTime(2026, 4, 15));
      await controller.init();

      await tester.pumpWidget(
        wrapApp(
          Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  ElevatedButton(
                    onPressed: () =>
                        showAddDefectSheet(context, controller: controller),
                    child: const Text('Nieuw punt'),
                  ),
                  ElevatedButton(
                    onPressed: () => showDefectDetailSheet(
                      context,
                      controller: controller,
                      defectId: controller.deliveryDefects.first.id,
                    ),
                    child: const Text('Open detail'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

      // Open create sheet
      await tester.tap(find.text('Nieuw punt'));
      await tester.pumpAndSettle();
      expect(find.text('Opleverpunt toevoegen'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Titel'),
        'Kras op keukenkast',
      );
      await tester.tap(find.text('Woonkamer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keuken').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Omschrijving (optioneel)'),
        'Kras van 4 cm bij greep',
      );

      final saveBtn = find.text('Opslaan');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(controller.deliveryDefects.length, 1);
      final created = controller.deliveryDefects.first;
      expect(created.title, 'Kras op keukenkast');
      expect(created.room, 'Keuken');
      expect(created.status, DefectStatus.open);

      // Open detail sheet, update status, then edit reference
      await tester.tap(find.text('Open detail'));
      await tester.pumpAndSettle();
      expect(find.text('Kras op keukenkast'), findsOneWidget);

      await tester.tap(find.widgetWithText(ChoiceChip, 'Gemeld bij Heijmans'));
      await tester.pumpAndSettle();
      expect(
        controller.deliveryDefects.first.status,
        DefectStatus.reportedToHeijmans,
      );

      await tester.tap(find.text('Bewerken'));
      await tester.pumpAndSettle();
      expect(find.text('Opleverpunt bewerken'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Heijmans referentienummer (optioneel)',
        ),
        'HM-2026-77',
      );
      final saveEditBtn = find.text('Wijzigingen opslaan');
      await tester.ensureVisible(saveEditBtn);
      await tester.tap(saveEditBtn);
      await tester.pumpAndSettle();

      expect(controller.deliveryDefects.first.heijmansReference, 'HM-2026-77');
    });
  });

  group('AftercareScreen (widget tests)', () {
    Widget wrapApp(Widget home) => MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('nl', 'NL'),
      supportedLocales: const [Locale('nl', 'NL'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

    testWidgets('filters defects by status and room, renders approaching 5%-regeling warning, and exports', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      // Delivery 75 days before reference -> 3-month 5%-regeling is in 16 days
      final now = DateTime(2026, 6, 15);
      final controller = HomeController(clock: () => now);
      await controller.init();
      await controller.updateProfile(
        controller.profile.copyWith(deliveryDate: DateTime(2026, 4, 1)),
      );
      await controller.addDeliveryDefect(
        DeliveryDefect(
          id: 'd_keuken',
          title: 'Kras op keukenkast',
          room: 'Keuken',
          status: DefectStatus.open,
          createdAt: now,
          updatedAt: now,
        ),
      );
      await controller.addDeliveryDefect(
        DeliveryDefect(
          id: 'd_badkamer',
          title: 'Kitnaad badkamer',
          room: 'Badkamer',
          status: DefectStatus.reportedToHeijmans,
          heijmansReference: 'HM-55',
          createdAt: now,
          updatedAt: now,
        ),
      );
      await controller.addDeliveryDefect(
        DeliveryDefect(
          id: 'd_woonkamer',
          title: 'Deurklink vastgezet',
          room: 'Woonkamer',
          status: DefectStatus.resolved,
          createdAt: now,
          updatedAt: now,
          resolvedAt: now,
        ),
      );

      ShareParams? capturedShare;
      final mockExportService = NazorgExportService(
        photoStore: controller.photoStore,
        shareHandler: (params) async {
          capturedShare = params;
          return const ShareResult('mock', ShareResultStatus.success);
        },
      );

      await tester.pumpWidget(
        wrapApp(
          AftercareScreen(
            controller: controller,
            exportService: mockExportService,
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Status counts are accurate
      expect(find.text('Alles (3)'), findsOneWidget);
      expect(find.text('Open (1)'), findsOneWidget);
      expect(find.text('Gemeld bij Heijmans (1)'), findsOneWidget);
      expect(find.text('Opgelost (1)'), findsOneWidget);

      // Filter by status: Gemeld bij Heijmans
      await tester.tap(find.text('Gemeld bij Heijmans (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Kitnaad badkamer'), findsOneWidget);
      expect(find.text('Kras op keukenkast'), findsNothing);

      // Reset status filter, filter by room: Keuken
      await tester.tap(find.text('Alles (3)'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilterChip, 'Keuken'));
      await tester.pumpAndSettle();
      expect(find.text('Kras op keukenkast'), findsOneWidget);
      expect(find.text('Kitnaad badkamer'), findsNothing);

      // Switch to Mijlpalen tab -> shows urgent 5%-regeling warning and all 4 milestones
      await tester.tap(find.text('Mijlpalen'));
      await tester.pumpAndSettle();
      expect(find.textContaining('5%-regeling nadert'), findsOneWidget);
      expect(find.textContaining('opschortingsrecht'), findsWidgets);
      expect(
        find.text('3 maanden: Onderhoudstermijn & 5%-regeling'),
        findsOneWidget,
      );
      expect(
        find.text('6 maanden: Zettingscontrole (krimpscheuren & kitnaden)'),
        findsOneWidget,
      );

      // Open Export sheet & share plain text (open-only default)
      await tester.tap(find.text('Exporteren'));
      await tester.pumpAndSettle();
      expect(find.text('Exporteer voor Heijmans Nazorg'), findsOneWidget);
      await tester.tap(find.text('Tekst / e-mail delen'));
      await tester.pumpAndSettle();

      expect(capturedShare, isNotNull);
      expect(capturedShare!.text, contains('Kras op keukenkast'));
      expect(capturedShare!.text, contains('Kitnaad badkamer'));
      expect(capturedShare!.text, isNot(contains('Deurklink vastgezet')));
    });
  });

  group('HomeScreen & DossierScreen integration (widget tests)', () {
    Widget wrapApp(Widget home) => MaterialApp(
      theme: AppTheme.lightTheme,
      locale: const Locale('nl', 'NL'),
      supportedLocales: const [Locale('nl', 'NL'), Locale('en', 'US')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: home,
    );

    testWidgets('HomeScreen shows banner on approaching milestone or open defects and navigates to AftercareScreen', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final now = DateTime(2026, 6, 15);
      final controller = HomeController(clock: () => now);
      await controller.init();
      // 75 days after delivery -> 3-month milestone approaching
      await controller.updateProfile(
        controller.profile.copyWith(deliveryDate: DateTime(2026, 4, 1)),
      );
      await controller.addDeliveryDefect(
        DeliveryDefect(
          id: 'd_home',
          title: 'Kras raamkozijn',
          room: 'Woonkamer',
          createdAt: now,
          updatedAt: now,
        ),
      );

      await tester.pumpWidget(
        wrapApp(HomeScreen(controller: controller, onNavigateToTab: (_) {})),
      );
      await tester.pumpAndSettle();

      expect(find.text('Opleverpunten & Nazorg'), findsOneWidget);
      expect(find.textContaining('1 openstaand opleverpunt'), findsOneWidget);

      await tester.tap(find.text('Opleverpunten & Nazorg'));
      await tester.pumpAndSettle();

      expect(find.byType(AftercareScreen), findsOneWidget);
      expect(find.text('Kras raamkozijn'), findsOneWidget);
    });

    testWidgets('HomeScreen omits urgent banner when >6 months past delivery and 0 open defects, while DossierScreen keeps permanent access', (
      WidgetTester tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final now = DateTime(2026, 12, 15);
      final controller = HomeController(clock: () => now);
      await controller.init();
      await controller.updateProfile(
        controller.profile.copyWith(deliveryDate: DateTime(2025, 10, 1)),
      );

      await tester.pumpWidget(
        wrapApp(HomeScreen(controller: controller, onNavigateToTab: (_) {})),
      );
      await tester.pumpAndSettle();
      expect(find.text('Opleverpunten & Nazorg'), findsNothing);

      // DossierScreen still keeps all 3 tabs and permanent Opleverpunten & Nazorg entry
      await tester.pumpWidget(wrapApp(DossierScreen(controller: controller)));
      await tester.pumpAndSettle();

      expect(find.text('Documenten'), findsOneWidget);
      expect(find.text('Installaties'), findsOneWidget);
      expect(find.text('Huispaspoort'), findsOneWidget);
      expect(find.text('Opleverpunten & Nazorg'), findsOneWidget);

      await tester.tap(find.text('Opleverpunten & Nazorg'));
      await tester.pumpAndSettle();
      expect(find.byType(AftercareScreen), findsOneWidget);
    });
  });
}
