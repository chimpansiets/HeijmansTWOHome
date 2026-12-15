import 'package:material_ui/material_ui.dart';

import '../data/default_rooms_and_ral.dart';
import '../models/house_passport.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';

Future<void> showPassportAddChoiceSheet(
  BuildContext context, {
  required HomeController controller,
  String? defaultRoomId,
  ValueChanged<String>? onRoomInteracted,
}) {
  final hasRooms = controller.passportRooms.isNotEmpty;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.warmCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (sheetContext) {
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SheetHandle(),
            const SizedBox(height: 16),
            const Text(
              'Toevoegen aan Huispaspoort',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            Card(
              child: Column(
                children: [
                  ListTile(
                    enabled: hasRooms,
                    leading: const CircleAvatar(
                      backgroundColor: Color(0x1A1F4E46),
                      foregroundColor: AppTheme.forestPrimary,
                      child: Icon(Icons.palette_outlined),
                    ),
                    title: const Text(
                      'Verfkleur',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      hasRooms
                          ? 'RAL-code, merk, afwerking en kleurstaal'
                          : 'Voeg eerst een kamer toe',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: !hasRooms
                        ? null
                        : () {
                            Navigator.of(sheetContext).pop();
                            showAddPaintSpecSheet(
                              context,
                              controller: controller,
                              initialRoomId: defaultRoomId,
                              onSavedInRoom: onRoomInteracted,
                            );
                          },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    enabled: hasRooms,
                    leading: const CircleAvatar(
                      backgroundColor: Color(0x1AC86D4A),
                      foregroundColor: AppTheme.terracottaAccent,
                      child: Icon(Icons.layers_outlined),
                    ),
                    title: const Text(
                      'Materiaal',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      hasRooms
                          ? 'Vloer, tegels, kit & voeg, plinten of raamdecoratie'
                          : 'Voeg eerst een kamer toe',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: !hasRooms
                        ? null
                        : () {
                            Navigator.of(sheetContext).pop();
                            showAddMaterialSpecSheet(
                              context,
                              controller: controller,
                              initialRoomId: defaultRoomId,
                              onSavedInRoom: onRoomInteracted,
                            );
                          },
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Color(0x1A4A7C6F),
                      foregroundColor: AppTheme.sageSecondary,
                      child: Icon(Icons.meeting_room_outlined),
                    ),
                    title: const Text(
                      'Kamer toevoegen',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: const Text('Bijv. Zolder / Werkkamer of Garage'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      showPassportRoomSheet(
                        context,
                        controller: controller,
                        onSavedRoom: onRoomInteracted,
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

Future<void> showPassportRoomSheet(
  BuildContext context, {
  required HomeController controller,
  HomeRoom? existingRoom,
  ValueChanged<String>? onSavedRoom,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.warmCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _PassportRoomSheet(
      controller: controller,
      existingRoom: existingRoom,
      onSavedRoom: onSavedRoom,
    ),
  );
}

class _PassportRoomSheet extends StatefulWidget {
  const _PassportRoomSheet({
    required this.controller,
    this.existingRoom,
    this.onSavedRoom,
  });

  final HomeController controller;
  final HomeRoom? existingRoom;
  final ValueChanged<String>? onSavedRoom;

  @override
  State<_PassportRoomSheet> createState() => _PassportRoomSheetState();
}

class _PassportRoomSheetState extends State<_PassportRoomSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late String _iconName;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(
      text: widget.existingRoom?.name ?? '',
    );
    _iconName = widget.existingRoom?.iconName ?? 'home_work';
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existingRoom != null;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _SheetHandle(),
              const SizedBox(height: 16),
              Text(
                isEdit ? 'Kamer bewerken' : 'Kamer toevoegen',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _nameController,
                autofocus: true,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Kamernaam',
                  hintText: 'Bijv. Zolder / Werkkamer',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Vul een kamernaam in'
                    : null,
              ),
              const SizedBox(height: 14),
              const Text(
                'Icoon',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.inkMuted,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: passportRoomIcons.entries.map((entry) {
                  final selected = entry.key == _iconName;
                  return ChoiceChip(
                    label: Icon(
                      entry.value,
                      size: 20,
                      color: selected ? AppTheme.forestPrimary : AppTheme.inkMuted,
                    ),
                    selected: selected,
                    showCheckmark: false,
                    onSelected: (_) => setState(() => _iconName = entry.key),
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () async {
                  if (!_formKey.currentState!.validate()) return;
                  final name = _nameController.text.trim();
                  if (isEdit) {
                    await widget.controller.renameRoom(
                      widget.existingRoom!.id,
                      name,
                      iconName: _iconName,
                    );
                    widget.onSavedRoom?.call(widget.existingRoom!.id);
                  } else {
                    final created = await widget.controller.addRoom(
                      name: name,
                      iconName: _iconName,
                    );
                    if (created != null) {
                      widget.onSavedRoom?.call(created.id);
                    }
                  }
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: Text(isEdit ? 'Kamer opslaan' : 'Kamer toevoegen'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showAddPaintSpecSheet(
  BuildContext context, {
  required HomeController controller,
  String? initialRoomId,
  PaintColorSpec? existing,
  ValueChanged<String>? onSavedInRoom,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.warmCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _AddPaintSpecSheet(
      controller: controller,
      initialRoomId: initialRoomId,
      existing: existing,
      onSavedInRoom: onSavedInRoom,
    ),
  );
}

class _AddPaintSpecSheet extends StatefulWidget {
  const _AddPaintSpecSheet({
    required this.controller,
    this.initialRoomId,
    this.existing,
    this.onSavedInRoom,
  });

  final HomeController controller;
  final String? initialRoomId;
  final PaintColorSpec? existing;
  final ValueChanged<String>? onSavedInRoom;

  @override
  State<_AddPaintSpecSheet> createState() => _AddPaintSpecSheetState();
}

class _AddPaintSpecSheetState extends State<_AddPaintSpecSheet> {
  final _formKey = GlobalKey<FormState>();
  late String _roomId;
  late final TextEditingController _surfaceController;
  late final TextEditingController _brandController;
  late final TextEditingController _productController;
  late final TextEditingController _colorCodeController;
  late final TextEditingController _colorNameController;
  late final TextEditingController _finishController;
  late final TextEditingController _hexController;
  late final TextEditingController _notesController;

  late int _swatchHex;

  @override
  void initState() {
    super.initState();
    final rooms = widget.controller.passportRooms;
    final preferredRoomId = widget.initialRoomId;
    if (preferredRoomId != null && rooms.any((r) => r.id == preferredRoomId)) {
      _roomId = preferredRoomId;
    } else {
      _roomId = rooms.first.id;
    }

    final existing = widget.existing;
    _swatchHex = existing?.swatchHex ?? commonDutchRalPresets.first.hex;
    _surfaceController = TextEditingController(
      text: existing?.surface ?? 'Wanden',
    );
    _brandController = TextEditingController(text: existing?.brand ?? '');
    _productController = TextEditingController(
      text: existing?.productLine ?? '',
    );
    _colorCodeController = TextEditingController(
      text: existing?.colorCode ?? '',
    );
    _colorNameController = TextEditingController(
      text: existing?.colorName ?? '',
    );
    _finishController = TextEditingController(text: existing?.finish ?? 'Mat');
    _hexController = TextEditingController(text: formatHexColor(_swatchHex));
    _notesController = TextEditingController(text: existing?.notes ?? '');
  }

  @override
  void dispose() {
    _surfaceController.dispose();
    _brandController.dispose();
    _productController.dispose();
    _colorCodeController.dispose();
    _colorNameController.dispose();
    _finishController.dispose();
    _hexController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _applyRalPreset(RalColorPreset preset) {
    setState(() {
      _colorCodeController.text = preset.code;
      _colorNameController.text = preset.name;
      _swatchHex = preset.hex;
      _hexController.text = formatHexColor(preset.hex);
    });
  }

  void _onColorCodeChanged(String value) {
    final preset = findRalPresetByCode(value);
    if (preset != null) {
      setState(() {
        _swatchHex = preset.hex;
        _hexController.text = formatHexColor(preset.hex);
        if (_colorNameController.text.trim().isEmpty) {
          _colorNameController.text = preset.name;
        }
      });
    }
  }

  void _onHexChanged(String value) {
    final parsed = parseHexColor(value);
    if (parsed != null && parsed != _swatchHex) {
      setState(() => _swatchHex = parsed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rooms = widget.controller.passportRooms;
    final isEdit = widget.existing != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _SheetHandle(),
              const SizedBox(height: 16),
              Text(
                isEdit ? 'Verfkleur bewerken' : 'Verfkleur toevoegen',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _roomId,
                decoration: const InputDecoration(labelText: 'Kamer'),
                items: rooms
                    .map(
                      (r) => DropdownMenuItem(value: r.id, child: Text(r.name)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _roomId = value);
                },
              ),
              const SizedBox(height: 12),
              const Text(
                'Oppervlak',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.inkMuted,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: defaultPaintSurfaces.map((surface) {
                  final selected =
                      _surfaceController.text.trim().toLowerCase() ==
                      surface.toLowerCase();
                  return ChoiceChip(
                    label: Text(surface),
                    selected: selected,
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      _surfaceController.text = surface;
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _surfaceController,
                decoration: const InputDecoration(
                  labelText: 'Oppervlak (of eigen omschrijving)',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Vul een oppervlak in'
                    : null,
              ),
              const SizedBox(height: 14),
              const Text(
                'Veelgebruikte RAL-kleuren',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.inkMuted,
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: commonDutchRalPresets.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final preset = commonDutchRalPresets[index];
                    final isSelected =
                        _colorCodeController.text.trim().toUpperCase() ==
                        preset.code;
                    return ActionChip(
                      avatar: _ColorSwatchDot(
                        color: preset.color,
                        size: 18,
                      ),
                      label: Text(preset.label),
                      side: BorderSide(
                        color: isSelected
                            ? AppTheme.forestPrimary
                            : AppTheme.inkDark.withValues(alpha: 0.14),
                        width: isSelected ? 1.6 : 1,
                      ),
                      backgroundColor: isSelected
                          ? AppTheme.forestPrimary.withValues(alpha: 0.1)
                          : AppTheme.cardSurface,
                      onPressed: () => _applyRalPreset(preset),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _colorCodeController,
                onChanged: _onColorCodeChanged,
                decoration: const InputDecoration(
                  labelText: 'Kleurcode (bijv. RAL 9010 of NCS)',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Vul een kleurcode in'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _colorNameController,
                decoration: const InputDecoration(
                  labelText: 'Kleurnaam (optioneel, bijv. Zuiver wit)',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 8, right: 12),
                    child: _ColorSwatchDot(
                      key: const ValueKey('paint_sheet_swatch_preview'),
                      color: Color(_swatchHex),
                      size: 38,
                    ),
                  ),
                  Expanded(
                    child: TextFormField(
                      controller: _hexController,
                      onChanged: _onHexChanged,
                      decoration: const InputDecoration(
                        labelText: 'Kleurstaal hex-code',
                        hintText: '#F4F2EA',
                      ),
                      validator: (v) {
                        if (v == null || parseHexColor(v) == null) {
                          return 'Ongeldige hex-kleur (bijv. #DFD6CB)';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _brandController,
                decoration: const InputDecoration(
                  labelText: 'Merk (bijv. Sikkens, Sigma, Flexa)',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Vul een merk in' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _productController,
                decoration: const InputDecoration(
                  labelText: 'Productlijn (optioneel, bijv. Alphacryl Pure Mat)',
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: defaultPaintFinishes.map((finish) {
                  final selected =
                      _finishController.text.trim().toLowerCase() ==
                      finish.toLowerCase();
                  return ChoiceChip(
                    label: Text(finish),
                    selected: selected,
                    showCheckmark: false,
                    onSelected: (_) => setState(() {
                      _finishController.text = finish;
                    }),
                  );
                }).toList(),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _finishController,
                decoration: const InputDecoration(
                  labelText: 'Afwerking / glansgraad',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notities (optioneel)',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  if (!_formKey.currentState!.validate()) return;
                  final parsedHex =
                      parseHexColor(_hexController.text) ?? _swatchHex;
                  final spec = PaintColorSpec(
                    id:
                        widget.existing?.id ??
                        'paint_${DateTime.now().microsecondsSinceEpoch}',
                    surface: _surfaceController.text.trim(),
                    brand: _brandController.text.trim(),
                    productLine: _productController.text.trim(),
                    colorCode: _colorCodeController.text.trim(),
                    colorName: _colorNameController.text.trim(),
                    finish: _finishController.text.trim().isEmpty
                        ? 'Mat'
                        : _finishController.text.trim(),
                    swatchHex: parsedHex,
                    notes: _notesController.text.trim().isEmpty
                        ? null
                        : _notesController.text.trim(),
                  );

                  final previousRoomId = widget.initialRoomId;
                  if (isEdit &&
                      previousRoomId != null &&
                      previousRoomId != _roomId) {
                    await widget.controller.deletePaintSpec(
                      previousRoomId,
                      spec.id,
                    );
                  }
                  await widget.controller.savePaintSpec(_roomId, spec);
                  widget.onSavedInRoom?.call(_roomId);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: const Text('Verfkleur opslaan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showAddMaterialSpecSheet(
  BuildContext context, {
  required HomeController controller,
  String? initialRoomId,
  MaterialSpec? existing,
  ValueChanged<String>? onSavedInRoom,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.warmCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => _AddMaterialSpecSheet(
      controller: controller,
      initialRoomId: initialRoomId,
      existing: existing,
      onSavedInRoom: onSavedInRoom,
    ),
  );
}

class _AddMaterialSpecSheet extends StatefulWidget {
  const _AddMaterialSpecSheet({
    required this.controller,
    this.initialRoomId,
    this.existing,
    this.onSavedInRoom,
  });

  final HomeController controller;
  final String? initialRoomId;
  final MaterialSpec? existing;
  final ValueChanged<String>? onSavedInRoom;

  @override
  State<_AddMaterialSpecSheet> createState() => _AddMaterialSpecSheetState();
}

class _AddMaterialSpecSheetState extends State<_AddMaterialSpecSheet> {
  final _formKey = GlobalKey<FormState>();
  late String _roomId;
  late MaterialKind _kind;
  late final TextEditingController _titleController;
  late final TextEditingController _brandModelController;
  late final TextEditingController _codeController;
  late final TextEditingController _supplierController;
  late final TextEditingController _notesController;

  @override
  void initState() {
    super.initState();
    final rooms = widget.controller.passportRooms;
    final preferredRoomId = widget.initialRoomId;
    if (preferredRoomId != null && rooms.any((r) => r.id == preferredRoomId)) {
      _roomId = preferredRoomId;
    } else {
      _roomId = rooms.first.id;
    }

    final existing = widget.existing;
    _kind = existing?.kind ?? MaterialKind.flooring;
    _titleController = TextEditingController(text: existing?.title ?? '');
    _brandModelController = TextEditingController(
      text: existing?.brandModel ?? '',
    );
    _codeController = TextEditingController(
      text: existing?.colorOrArticleCode ?? '',
    );
    _supplierController = TextEditingController(
      text: existing?.supplier ?? '',
    );
    _notesController = TextEditingController(text: existing?.notes ?? '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _brandModelController.dispose();
    _codeController.dispose();
    _supplierController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rooms = widget.controller.passportRooms;
    final isEdit = widget.existing != null;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              _SheetHandle(),
              const SizedBox(height: 16),
              Text(
                isEdit ? 'Materiaal bewerken' : 'Materiaal toevoegen',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _roomId,
                decoration: const InputDecoration(labelText: 'Kamer'),
                items: rooms
                    .map(
                      (r) => DropdownMenuItem(value: r.id, child: Text(r.name)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _roomId = value);
                },
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<MaterialKind>(
                initialValue: _kind,
                decoration: const InputDecoration(labelText: 'Categorie'),
                items: MaterialKind.values
                    .map(
                      (kind) => DropdownMenuItem(
                        value: kind,
                        child: Text(kind.label),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) setState(() => _kind = value);
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Omschrijving (bijv. PVC Visgraat of Sanitairkit)',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Vul een omschrijving in'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _brandModelController,
                decoration: const InputDecoration(
                  labelText: 'Merk & model (optioneel)',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _codeController,
                decoration: const InputDecoration(
                  labelText: 'Kleur- of artikelcode (optioneel)',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _supplierController,
                decoration: const InputDecoration(
                  labelText: 'Leverancier (optioneel)',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notities (bijv. batchnummer of schoonmaakadvies)',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  if (!_formKey.currentState!.validate()) return;
                  final spec = MaterialSpec(
                    id:
                        widget.existing?.id ??
                        'mat_${DateTime.now().microsecondsSinceEpoch}',
                    kind: _kind,
                    title: _titleController.text.trim(),
                    brandModel: _brandModelController.text.trim(),
                    colorOrArticleCode: _codeController.text.trim(),
                    supplier: _supplierController.text.trim(),
                    notes: _notesController.text.trim().isEmpty
                        ? null
                        : _notesController.text.trim(),
                  );

                  final previousRoomId = widget.initialRoomId;
                  if (isEdit &&
                      previousRoomId != null &&
                      previousRoomId != _roomId) {
                    await widget.controller.deleteMaterialSpec(
                      previousRoomId,
                      spec.id,
                    );
                  }
                  await widget.controller.saveMaterialSpec(_roomId, spec);
                  widget.onSavedInRoom?.call(_roomId);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: const Text('Materiaal opslaan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorSwatchDot extends StatelessWidget {
  const _ColorSwatchDot({super.key, required this.color, required this.size});

  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: AppTheme.inkDark.withValues(alpha: 0.22),
          width: 1.2,
        ),
      ),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 42,
        height: 4,
        decoration: BoxDecoration(
          color: AppTheme.inkMuted.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(99),
        ),
      ),
    );
  }
}
