import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:heijmans_two_home/data/default_rooms_and_ral.dart';
import 'package:heijmans_two_home/models/dossier_item.dart';
import 'package:heijmans_two_home/models/home_profile.dart';
import 'package:heijmans_two_home/models/house_passport.dart';
import 'package:heijmans_two_home/screens/dossier_screen.dart';
import 'package:heijmans_two_home/services/external_action_launcher.dart';
import 'package:heijmans_two_home/state/home_controller.dart';
import 'package:heijmans_two_home/theme/app_theme.dart';
import 'package:heijmans_two_home/widgets/huispaspoort_tab.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('nl_NL');
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Huispaspoort models & RAL presets', () {
    test('HomeRoom, PaintColorSpec, and MaterialSpec round-trip JSON cleanly', () {
      const paint = PaintColorSpec(
        id: 'paint_1',
        surface: 'Wanden',
        brand: 'Sikkens',
        productLine: 'Alphacryl Pure Mat SF',
        colorCode: 'RAL 9010',
        colorName: 'Zuiver wit',
        finish: 'Mat',
        swatchHex: 0xFFF4F2EA,
        notes: '2 lagen aangebracht in 2026',
      );
      const material = MaterialSpec(
        id: 'mat_1',
        kind: MaterialKind.groutSealant,
        title: 'Sanitairkit douchevloer',
        brandModel: 'Ottoseal S100',
        colorOrArticleCode: 'Jasmijn / C02',
        supplier: 'Bouwmaat',
        notes: 'Schimmelwerend',
      );
      const room = HomeRoom(
        id: 'room_badkamer',
        name: 'Badkamer',
        iconName: 'bathtub',
        paints: [paint],
        materials: [material],
      );

      final decoded = HomeRoom.fromJson(room.toJson());
      expect(decoded.id, 'room_badkamer');
      expect(decoded.name, 'Badkamer');
      expect(decoded.iconName, 'bathtub');
      expect(decoded.itemCount, 2);

      expect(decoded.paints, hasLength(1));
      final p = decoded.paints.first;
      expect(p.surface, 'Wanden');
      expect(p.brand, 'Sikkens');
      expect(p.productLine, 'Alphacryl Pure Mat SF');
      expect(p.colorCode, 'RAL 9010');
      expect(p.colorName, 'Zuiver wit');
      expect(p.finish, 'Mat');
      expect(p.swatchHex, 0xFFF4F2EA);
      expect(p.formattedHex, '#F4F2EA');
      expect(p.notes, '2 lagen aangebracht in 2026');

      expect(decoded.materials, hasLength(1));
      final m = decoded.materials.first;
      expect(m.kind, MaterialKind.groutSealant);
      expect(m.title, 'Sanitairkit douchevloer');
      expect(m.brandModel, 'Ottoseal S100');
      expect(m.colorOrArticleCode, 'Jasmijn / C02');
      expect(m.supplier, 'Bouwmaat');
      expect(m.notes, 'Schimmelwerend');
    });

    test('handles unknown MaterialKind and hex parsing edge cases', () {
      final fallbackMaterial = MaterialSpec.fromJson({
        'id': 'mat_unknown',
        'kind': 'non_existent_kind',
        'title': 'Maatwerk vensterbank',
      });
      expect(fallbackMaterial.kind, MaterialKind.other);

      expect(parseHexColor('#DFD6CB'), 0xFFDFD6CB);
      expect(parseHexColor('dfd6cb'), 0xFFDFD6CB);
      expect(parseHexColor('0xFF383E42'), 0xFF383E42);
      expect(parseHexColor('not-a-hex'), isNull);
      expect(parseHexColor('#12345'), isNull);
    });

    test('finds common Dutch RAL presets by code variants and seeds default rooms', () {
      expect(findRalPresetByCode('RAL 9010')?.name, 'Zuiver wit');
      expect(findRalPresetByCode('ral9010')?.hex, 0xFFF4F2EA);
      expect(findRalPresetByCode('7016')?.code, 'RAL 7016');
      expect(findRalPresetByCode('RAL 7016 (Antracietgrijs)')?.hex, 0xFF383E42);
      expect(findRalPresetByCode('RAL 9999'), isNull);

      final defaults = createDefaultPassportRooms();
      expect(
        defaults.map((r) => r.name).toList(),
        [
          'Woonkamer',
          'Keuken',
          'Hal & Trap',
          'Badkamer',
          'Slaapkamer',
          'Buitenzijde',
        ],
      );
    });
  });

  group('HomeInstallation extended fields & URL validation', () {
    test('round-trips installerEmail, consumableSpec, and reorderUrl and falls back on legacy JSON', () {
      const installation = HomeInstallation(
        id: 'inst_wtw',
        name: 'WTW-ventilatie-unit',
        categoryName: 'Ventilatie',
        brandModel: 'Zehnder Q350',
        installerName: 'Installateur Heijmans',
        installerPhone: '088-1234567',
        installerEmail: 'service@installateur.nl',
        consumableSpec: 'ISO Coarse + ePM1 (F7) 500x160mm',
        reorderUrl: 'https://example.nl/wtw-filters',
        serialNumber: 'SN-123',
        warrantyYears: 2,
      );

      final decoded = HomeInstallation.fromJson(installation.toJson());
      expect(decoded.installerEmail, 'service@installateur.nl');
      expect(decoded.consumableSpec, 'ISO Coarse + ePM1 (F7) 500x160mm');
      expect(decoded.reorderUrl, 'https://example.nl/wtw-filters');
      expect(decoded.hasInstallerPhone, isTrue);
      expect(decoded.hasInstallerEmail, isTrue);
      expect(decoded.hasValidReorderUrl, isTrue);

      final cleared = decoded.copyWith(
        installerEmail: null,
        consumableSpec: null,
        reorderUrl: null,
      );
      expect(cleared.installerEmail, isNull);
      expect(cleared.consumableSpec, isNull);
      expect(cleared.reorderUrl, isNull);

      final legacyJson = Map<String, dynamic>.from(installation.toJson())
        ..remove('installerEmail')
        ..remove('consumableSpec')
        ..remove('reorderUrl');
      final fromLegacy = HomeInstallation.fromJson(legacyJson);
      expect(fromLegacy.installerEmail, isNull);
      expect(fromLegacy.consumableSpec, isNull);
      expect(fromLegacy.reorderUrl, isNull);
      expect(fromLegacy.hasInstallerEmail, isFalse);
      expect(fromLegacy.hasValidReorderUrl, isFalse);
    });

    test('validates HTTP(S) reorder URLs and rejects unsafe schemes', () {
      expect(isValidReorderUrl('https://example.nl/wtw-filters'), isTrue);
      expect(isValidReorderUrl('http://example.nl/filters?id=1'), isTrue);
      expect(validateReorderUrlInput(''), isNull);
      expect(validateReorderUrlInput(null), isNull);
      expect(validateReorderUrlInput('https://example.nl/filters'), isNull);

      for (final invalid in [
        'javascript:alert(1)',
        'ftp://example.nl/file',
        'file:///etc/passwd',
        'tel:0881234567',
        'https://',
        'example.nl/filters',
      ]) {
        expect(isValidReorderUrl(invalid), isFalse, reason: invalid);
        expect(
          validateReorderUrlInput(invalid),
          'Voer een geldige https:// link in',
          reason: invalid,
        );
      }
    });
  });

  group('ExternalActionLauncher', () {
    test('launches valid tel, mailto, and https URIs', () async {
      final launched = <Uri>[];
      final launcher = ExternalActionLauncher(
        launchDelegate: (uri, {mode = LaunchMode.externalApplication}) async {
          launched.add(uri);
          return true;
        },
      );

      expect(await launcher.callPhone('088 - 123 4567'), isTrue);
      expect(
        await launcher.sendEmail(
          'service@installateur.nl',
          subject: 'Onderhoud WTW-unit',
        ),
        isTrue,
      );
      expect(await launcher.openUrl('https://example.nl/wtw-filters'), isTrue);

      expect(launched, hasLength(3));
      expect(launched[0], Uri(scheme: 'tel', path: '088-1234567'));
      expect(launched[1].scheme, 'mailto');
      expect(launched[1].path, 'service@installateur.nl');
      expect(launched[1].query, 'subject=Onderhoud%20WTW-unit');
      expect(launched[2], Uri.parse('https://example.nl/wtw-filters'));
    });

    test('blocks unsafe schemes and invalid targets without invoking delegate', () async {
      final launched = <Uri>[];
      final launcher = ExternalActionLauncher(
        launchDelegate: (uri, {mode = LaunchMode.externalApplication}) async {
          launched.add(uri);
          return true;
        },
      );

      expect(await launcher.openUrl('javascript:alert(1)'), isFalse);
      expect(await launcher.openUrl('ftp://example.nl/file'), isFalse);
      expect(await launcher.launchUri(Uri.parse('file:///etc/passwd')), isFalse);
      expect(await launcher.launchUri(Uri.parse('sms:+31612345678')), isFalse);
      expect(await launcher.callPhone('geen-cijfers'), isFalse);
      expect(await launcher.sendEmail('ongeldig-adres'), isFalse);

      expect(launched, isEmpty);
    });

    test('returns false when underlying delegate throws', () async {
      final launcher = ExternalActionLauncher(
        launchDelegate: (uri, {mode = LaunchMode.externalApplication}) async {
          throw Exception('Platform error');
        },
      );

      expect(await launcher.openUrl('https://example.nl'), isFalse);
    });
  });

  group('HomeController & HomeRepository Huispaspoort persistence', () {
    test('seeds default rooms for legacy saved JSON without passportRooms', () async {
      final legacyPayload = {
        'profile': HomeProfile.initial().copyWith(hasCompletedOnboarding: true).toJson(),
        'logsByTaskId': <String, dynamic>{},
        'usageByTaskId': <String, dynamic>{},
        'customTasks': <dynamic>[],
        'dossierDocuments': <dynamic>[],
        'installations': <dynamic>[],
      };
      SharedPreferences.setMockInitialValues({
        'heijmans_two_home_state_v1': jsonEncode(legacyPayload),
      });

      final controller = HomeController();
      await controller.init();
      expect(controller.passportRooms, hasLength(6));
      expect(controller.passportRooms.first.name, 'Woonkamer');
      expect(controller.passportRooms.last.name, 'Buitenzijde');
    });

    test('persists room, paint, and material CRUD operations across reload', () async {
      final controller = HomeController();
      await controller.init();

      final customRoom = await controller.addRoom(
        name: 'Zolder / Werkkamer',
        iconName: 'home_work',
      );
      expect(customRoom, isNotNull);
      expect(controller.passportRooms.any((r) => r.id == customRoom!.id), isTrue);

      await controller.renameRoom(customRoom!.id, 'Zolder & Kantoor');

      const paint = PaintColorSpec(
        id: 'paint_zolder_1',
        surface: 'Wanden',
        brand: 'Sikkens',
        productLine: 'Alphacryl Pure Mat SF',
        colorCode: 'RAL 9010',
        colorName: 'Zuiver wit',
        finish: 'Mat',
        swatchHex: 0xFFF4F2EA,
      );
      await controller.savePaintSpec(customRoom.id, paint);
      await controller.savePaintSpec(
        customRoom.id,
        paint.copyWith(finish: 'Zijdeglans'),
      );

      const mat = MaterialSpec(
        id: 'mat_zolder_1',
        kind: MaterialKind.flooring,
        title: 'PVC Visgraat',
        brandModel: 'Therdex 7041',
        colorOrArticleCode: 'Batch 2026-04',
        supplier: 'Woninginrichter',
      );
      await controller.saveMaterialSpec(customRoom.id, mat);
      await controller.saveMaterialSpec(
        customRoom.id,
        mat.copyWith(notes: 'Extra pak op zolder'),
      );

      final reloaded = HomeController();
      await reloaded.init();
      final persistedRoom = reloaded.passportRooms.firstWhere(
        (r) => r.id == customRoom.id,
      );
      expect(persistedRoom.name, 'Zolder & Kantoor');
      expect(persistedRoom.paints, hasLength(1));
      expect(persistedRoom.paints.first.finish, 'Zijdeglans');
      expect(persistedRoom.materials, hasLength(1));
      expect(persistedRoom.materials.first.notes, 'Extra pak op zolder');

      await reloaded.deletePaintSpec(customRoom.id, 'paint_zolder_1');
      await reloaded.deleteMaterialSpec(customRoom.id, 'mat_zolder_1');
      await reloaded.deleteRoom(customRoom.id);

      final reloadedAfterDelete = HomeController();
      await reloadedAfterDelete.init();
      expect(
        reloadedAfterDelete.passportRooms.any((r) => r.id == customRoom.id),
        isFalse,
      );
    });
  });

  group('HuispaspoortTab widget flows', () {
    Widget wrapWidget(Widget child) {
      return MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(body: child),
      );
    }

    testWidgets('adds a RAL paint entry with visual swatch and a material spec', (
      WidgetTester tester,
    ) async {
      final controller = HomeController();
      await controller.init();

      await tester.pumpWidget(
        wrapWidget(HuispaspoortTab(controller: controller)),
      );
      await tester.pumpAndSettle();

      // Woonkamer is expanded by default; tap Verfkleur button
      await tester.tap(find.text('Verfkleur').first);
      await tester.pumpAndSettle();

      // Pick RAL 9010 preset
      await tester.tap(find.text('RAL 9010 (Zuiver wit)'));
      await tester.pumpAndSettle();

      // Enter brand & product line
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Merk (bijv. Sikkens, Sigma, Flexa)'),
        'Sikkens',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Productlijn (optioneel, bijv. Alphacryl Pure Mat)',
        ),
        'Alphacryl Pure Mat SF',
      );

      final savePaintBtn = find.text('Verfkleur opslaan');
      await tester.ensureVisible(savePaintBtn);
      await tester.tap(savePaintBtn);
      await tester.pumpAndSettle();

      expect(find.text('RAL 9010 • Zuiver wit'), findsOneWidget);
      expect(
        find.text('Sikkens • Alphacryl Pure Mat SF • Mat'),
        findsOneWidget,
      );

      // Verify swatch circle uses RAL 9010 hex color
      final savedPaint = controller.passportRooms.first.paints.first;
      final swatchWidget = tester.widget<Container>(
        find.byKey(ValueKey('paint_swatch_${savedPaint.id}')),
      );
      final decoration = swatchWidget.decoration! as BoxDecoration;
      expect(decoration.color, const Color(0xFFF4F2EA));

      // Add a material spec to Woonkamer
      await tester.tap(find.text('Materiaal').first);
      await tester.pumpAndSettle();

      // Choose Kit & Voeg category
      await tester.tap(find.text('Vloer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kit & Voeg').last);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Omschrijving (bijv. PVC Visgraat of Sanitairkit)',
        ),
        'Sanitairkit douchevloer',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Merk & model (optioneel)'),
        'Ottoseal',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Kleur- of artikelcode (optioneel)',
        ),
        'Jasmijn / C02',
      );

      final saveMatBtn = find.text('Materiaal opslaan');
      await tester.ensureVisible(saveMatBtn);
      await tester.tap(saveMatBtn);
      await tester.pumpAndSettle();

      expect(find.text('Sanitairkit douchevloer'), findsOneWidget);
      expect(find.text('Kit & Voeg'), findsOneWidget);
      expect(find.text('Ottoseal • Jasmijn / C02'), findsOneWidget);
    });

    testWidgets('filters rooms and entries in real time when searching by RAL code', (
      WidgetTester tester,
    ) async {
      final controller = HomeController();
      await controller.init();

      await controller.savePaintSpec(
        'room_buitenzijde',
        const PaintColorSpec(
          id: 'paint_ext_7016',
          surface: 'Kozijnen',
          brand: 'Sigma',
          colorCode: 'RAL 7016',
          colorName: 'Antracietgrijs',
          finish: 'Zijdeglans',
          swatchHex: 0xFF383E42,
        ),
      );
      await controller.savePaintSpec(
        'room_keuken',
        const PaintColorSpec(
          id: 'paint_kitchen_9010',
          surface: 'Wanden',
          brand: 'Sikkens',
          colorCode: 'RAL 9010',
          colorName: 'Zuiver wit',
          finish: 'Mat',
          swatchHex: 0xFFF4F2EA,
        ),
      );

      await tester.pumpWidget(
        wrapWidget(HuispaspoortTab(controller: controller)),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('huispaspoort_search_field')),
        '7016',
      );
      await tester.pumpAndSettle();

      expect(find.text('Buitenzijde'), findsOneWidget);
      expect(find.text('RAL 7016 • Antracietgrijs'), findsOneWidget);
      expect(find.text('Keuken'), findsNothing);
      expect(find.text('RAL 9010 • Zuiver wit'), findsNothing);
    });

    testWidgets('supports custom hex swatch for non-RAL paint colors', (
      WidgetTester tester,
    ) async {
      final controller = HomeController();
      await controller.init();

      await tester.pumpWidget(
        wrapWidget(HuispaspoortTab(controller: controller)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Verfkleur').first);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Kleurcode (bijv. RAL 9010 of NCS)',
        ),
        'Farrow & Ball Skimming Stone',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Kleurstaal hex-code'),
        '#DFD6CB',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Merk (bijv. Sikkens, Sigma, Flexa)'),
        'Farrow & Ball',
      );

      final saveBtn = find.text('Verfkleur opslaan');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(find.text('Farrow & Ball Skimming Stone'), findsOneWidget);
      final saved = controller.passportRooms.first.paints.first;
      expect(saved.swatchHex, 0xFFDFD6CB);
      final swatch = tester.widget<Container>(
        find.byKey(ValueKey('paint_swatch_${saved.id}')),
      );
      expect((swatch.decoration! as BoxDecoration).color, const Color(0xFFDFD6CB));
    });
  });

  group('DossierScreen 3-tab layout & actionable installation cards', () {
    testWidgets('switches between Documenten, Installaties, and Huispaspoort with tab-aware FAB', (
      WidgetTester tester,
    ) async {
      final controller = HomeController();
      await controller.init();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: DossierScreen(controller: controller),
        ),
      );
      await tester.pumpAndSettle();

      // Tab 0: Documenten shows Document FAB
      expect(find.text('Documenten'), findsOneWidget);
      expect(find.text('Installaties'), findsOneWidget);
      expect(find.text('Huispaspoort'), findsOneWidget);
      expect(find.text('Document'), findsOneWidget);

      // Tab 1: Installaties hides FAB and omits action buttons when empty
      await tester.tap(find.text('Installaties'));
      await tester.pumpAndSettle();
      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.text('Bellen'), findsNothing);
      expect(find.text('Mailen'), findsNothing);
      expect(find.text('Nabestellen'), findsNothing);

      // Tab 2: Huispaspoort shows Toevoegen FAB and can add a custom room
      await tester.tap(find.text('Huispaspoort'));
      await tester.pumpAndSettle();
      expect(find.text('Toevoegen'), findsOneWidget);

      await tester.tap(find.text('Toevoegen'));
      await tester.pumpAndSettle();
      expect(find.text('Kamer toevoegen'), findsOneWidget);
      await tester.tap(find.text('Kamer toevoegen'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Kamernaam'),
        'Zolder / Werkkamer',
      );
      await tester.tap(find.widgetWithText(FilledButton, 'Kamer toevoegen'));
      await tester.pumpAndSettle();

      expect(
        controller.passportRooms.any((r) => r.name == 'Zolder / Werkkamer'),
        isTrue,
      );
    });

    testWidgets('rejects invalid reorder URL and launches Bellen, Mailen, Nabestellen via ExternalActionLauncher', (
      WidgetTester tester,
    ) async {
      final launched = <Uri>[];
      final mockLauncher = ExternalActionLauncher(
        launchDelegate: (uri, {mode = LaunchMode.externalApplication}) async {
          launched.add(uri);
          return true;
        },
      );

      final controller = HomeController();
      await controller.init();

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: DossierScreen(
            controller: controller,
            actionLauncher: mockLauncher,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Installaties'));
      await tester.pumpAndSettle();

      // Open editor for WTW-ventilatie-unit
      await tester.tap(find.text('WTW-ventilatie-unit'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Telefoonnummer / servicecontact'),
        '088-1234567',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'E-mailadres installateur (optioneel)',
        ),
        'service@installateur.nl',
      );
      await tester.enterText(
        find.widgetWithText(
          TextFormField,
          'Filter- / verbruiksartikel (optioneel)',
        ),
        'Zehnder Q350 ISO Coarse + ePM1 (F7)',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nabestellink (optioneel)'),
        'javascript:alert(1)',
      );

      final saveBtn = find.text('Gegevens opslaan');
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      // Invalid URL blocked with Dutch validation error
      expect(find.text('Voer een geldige https:// link in'), findsOneWidget);
      final wtwBefore = controller.installations.firstWhere(
        (i) => i.id == 'inst_wtw',
      );
      expect(wtwBefore.reorderUrl, isNull);

      // Fix URL to valid https:// link and save
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Nabestellink (optioneel)'),
        'https://example.nl/wtw-filters',
      );
      await tester.ensureVisible(saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();

      expect(
        find.text('Zehnder Q350 ISO Coarse + ePM1 (F7)'),
        findsOneWidget,
      );
      expect(find.text('Bellen'), findsOneWidget);
      expect(find.text('Mailen'), findsOneWidget);
      expect(find.text('Nabestellen'), findsOneWidget);

      await tester.tap(find.text('Bellen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mailen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nabestellen'));
      await tester.pumpAndSettle();

      expect(launched, hasLength(3));
      expect(launched[0], Uri(scheme: 'tel', path: '088-1234567'));
      expect(launched[1].scheme, 'mailto');
      expect(launched[1].path, 'service@installateur.nl');
      expect(launched[2], Uri.parse('https://example.nl/wtw-filters'));
    });
  });
}
