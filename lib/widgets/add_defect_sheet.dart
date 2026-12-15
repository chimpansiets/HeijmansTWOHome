import 'dart:io';

import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/delivery_defect.dart';
import '../services/local_photo_store.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';

const String _customRoomSentinel = '__custom_room__';

Future<void> showAddDefectSheet(
  BuildContext context, {
  required HomeController controller,
  DeliveryDefect? existing,
  String? initialRoom,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.warmCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _AddEditDefectSheet(
      controller: controller,
      existing: existing,
      initialRoom: initialRoom,
    ),
  );
}

Future<void> showDefectDetailSheet(
  BuildContext context, {
  required HomeController controller,
  required String defectId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.warmCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _DefectDetailSheet(
      controller: controller,
      defectId: defectId,
    ),
  );
}

Future<void> showDefectPhotoPreview(
  BuildContext context, {
  required LocalPhotoStore photoStore,
  required String relativePath,
  required String title,
}) {
  return showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(
            title,
            style: const TextStyle(color: Colors.white, fontSize: 16),
          ),
          leading: IconButton(
            tooltip: 'Sluiten',
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ),
        body: Center(
          child: FutureBuilder<File?>(
            future: photoStore.resolveFile(relativePath),
            builder: (context, snapshot) {
              final file = snapshot.data;
              if (snapshot.connectionState != ConnectionState.done) {
                return const CircularProgressIndicator(color: Colors.white);
              }
              if (file == null || !file.existsSync()) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white70,
                        size: 48,
                      ),
                      SizedBox(height: 12),
                      Text(
                        'Foto is niet meer beschikbaar op dit apparaat.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                );
              }
              return InteractiveViewer(
                minScale: 0.8,
                maxScale: 4.0,
                child: Image.file(
                  file,
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => const Icon(
                    Icons.broken_image_outlined,
                    color: Colors.white70,
                    size: 48,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    ),
  );
}

class DefectPhotoThumbnail extends StatelessWidget {
  const DefectPhotoThumbnail({
    super.key,
    required this.photoStore,
    required this.relativePath,
    this.size = 72,
    this.onTap,
    this.onRemove,
  });

  final LocalPhotoStore photoStore;
  final String relativePath;
  final double size;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              width: size,
              height: size,
              color: AppTheme.inkDark.withValues(alpha: 0.06),
              child: FutureBuilder<File?>(
                future: photoStore.resolveFile(relativePath),
                builder: (context, snapshot) {
                  final file = snapshot.data;
                  if (file != null && file.existsSync()) {
                    return Image.file(
                      file,
                      width: size,
                      height: size,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const Icon(
                        Icons.photo_outlined,
                        color: AppTheme.inkMuted,
                      ),
                    );
                  }
                  return const Icon(
                    Icons.photo_outlined,
                    color: AppTheme.inkMuted,
                  );
                },
              ),
            ),
          ),
        ),
        if (onRemove != null)
          Positioned(
            top: -6,
            right: -6,
            child: Material(
              color: AppTheme.inkDark,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onRemove,
                child: const Padding(
                  padding: EdgeInsets.all(4),
                  child: Icon(
                    Icons.close_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _AddEditDefectSheet extends StatefulWidget {
  const _AddEditDefectSheet({
    required this.controller,
    this.existing,
    this.initialRoom,
  });

  final HomeController controller;
  final DeliveryDefect? existing;
  final String? initialRoom;

  @override
  State<_AddEditDefectSheet> createState() => _AddEditDefectSheetState();
}

class _AddEditDefectSheetState extends State<_AddEditDefectSheet> {
  final _formKey = GlobalKey<FormState>();
  late final String _defectId;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _descriptionCtrl;
  late final TextEditingController _referenceCtrl;
  late final TextEditingController _customRoomCtrl;

  late List<String> _roomOptions;
  late String _selectedRoom;
  late DefectStatus _status;
  DateTime? _scheduledDate;
  late List<String> _photoPaths;
  final List<String> _newlyAddedPhotos = [];
  bool _saved = false;
  bool _pickingPhoto = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _defectId =
        existing?.id ?? 'defect_${DateTime.now().microsecondsSinceEpoch}';
    _titleCtrl = TextEditingController(text: existing?.title ?? '');
    _descriptionCtrl = TextEditingController(text: existing?.description ?? '');
    _referenceCtrl = TextEditingController(
      text: existing?.heijmansReference ?? '',
    );
    _customRoomCtrl = TextEditingController();

    _roomOptions = widget.controller.defectRoomOptions;
    final defaultRoom =
        existing?.room ??
        widget.initialRoom ??
        (_roomOptions.isNotEmpty ? _roomOptions.first : 'Woonkamer');
    if (_roomOptions.contains(defaultRoom)) {
      _selectedRoom = defaultRoom;
    } else {
      _selectedRoom = _customRoomSentinel;
      _customRoomCtrl.text = defaultRoom;
    }

    _status = existing?.status ?? DefectStatus.open;
    _scheduledDate = existing?.scheduledDate;
    _photoPaths = List<String>.from(existing?.photoRelativePaths ?? const []);
  }

  @override
  void dispose() {
    if (!_saved && _newlyAddedPhotos.isNotEmpty) {
      for (final path in _newlyAddedPhotos) {
        widget.controller.photoStore.deletePhoto(path).catchError((_) {});
      }
    }
    _titleCtrl.dispose();
    _descriptionCtrl.dispose();
    _referenceCtrl.dispose();
    _customRoomCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    if (_pickingPhoto) return;
    setState(() => _pickingPhoto = true);
    try {
      final relPath = await widget.controller.photoStore.pickAndSavePhoto(
        defectId: _defectId,
        source: source,
      );
      if (relPath != null && mounted) {
        setState(() {
          _photoPaths = [..._photoPaths, relPath];
          _newlyAddedPhotos.add(relPath);
        });
      }
    } on LocalPhotoStoreException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Geen toegang tot camera of fotobibliotheek. Controleer je app-instellingen.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kon de foto niet toevoegen. Probeer het opnieuw.'),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _pickingPhoto = false);
      }
    }
  }

  Future<void> _removePhoto(String relPath) async {
    setState(() {
      _photoPaths = _photoPaths.where((p) => p != relPath).toList();
    });
    if (_newlyAddedPhotos.contains(relPath)) {
      _newlyAddedPhotos.remove(relPath);
      try {
        await widget.controller.photoStore.deletePhoto(relPath);
      } catch (_) {}
    }
  }

  Future<void> _pickScheduledDate() async {
    final now = DateTime.now();
    final initial = _scheduledDate ?? now;
    final picked = await showDatePicker(
      context: context,
      locale: const Locale('nl', 'NL'),
      initialDate: initial,
      firstDate: DateTime(now.year - 2),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null && mounted) {
      setState(() => _scheduledDate = picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    final resolvedRoom = _selectedRoom == _customRoomSentinel
        ? _customRoomCtrl.text.trim()
        : _selectedRoom;
    final trimmedRef = _referenceCtrl.text.trim();
    final now = DateTime.now();

    _saved = true;
    if (_isEditing) {
      final updated = widget.existing!.copyWith(
        title: _titleCtrl.text.trim(),
        room: resolvedRoom.isEmpty ? 'Algemeen' : resolvedRoom,
        description: _descriptionCtrl.text.trim(),
        status: _status,
        updatedAt: now,
        heijmansReference: trimmedRef.isEmpty ? null : trimmedRef,
        clearHeijmansReference: trimmedRef.isEmpty,
        scheduledDate: _scheduledDate,
        clearScheduledDate: _scheduledDate == null,
        photoRelativePaths: _photoPaths,
      );
      await widget.controller.updateDeliveryDefect(updated);
    } else {
      final created = DeliveryDefect(
        id: _defectId,
        title: _titleCtrl.text.trim(),
        room: resolvedRoom.isEmpty ? 'Algemeen' : resolvedRoom,
        description: _descriptionCtrl.text.trim(),
        status: _status,
        createdAt: now,
        updatedAt: now,
        heijmansReference: trimmedRef.isEmpty ? null : trimmedRef,
        scheduledDate: _scheduledDate,
        photoRelativePaths: _photoPaths,
      );
      await widget.controller.addDeliveryDefect(created);
    }

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM yyyy', 'nl_NL');

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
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
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppTheme.inkMuted.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                _isEditing ? 'Opleverpunt bewerken' : 'Opleverpunt toevoegen',
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.inkDark,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _titleCtrl,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Titel',
                  hintText: 'Bijv. Kras op keukenkast',
                ),
                validator: (v) => (v == null || v.trim().isEmpty)
                    ? 'Vul een titel in'
                    : null,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _selectedRoom,
                decoration: const InputDecoration(labelText: 'Ruimte'),
                items: [
                  ..._roomOptions.map(
                    (room) => DropdownMenuItem(value: room, child: Text(room)),
                  ),
                  const DropdownMenuItem(
                    value: _customRoomSentinel,
                    child: Text('Andere ruimte...'),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _selectedRoom = value);
                  }
                },
              ),
              if (_selectedRoom == _customRoomSentinel) ...[
                const SizedBox(height: 10),
                TextFormField(
                  controller: _customRoomCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Naam ruimte',
                    hintText: 'Bijv. Werkkamer',
                  ),
                  validator: (v) {
                    if (_selectedRoom == _customRoomSentinel &&
                        (v == null || v.trim().isEmpty)) {
                      return 'Vul een ruimtenaam in';
                    }
                    return null;
                  },
                ),
              ],
              const SizedBox(height: 10),
              DropdownButtonFormField<DefectStatus>(
                initialValue: _status,
                decoration: const InputDecoration(labelText: 'Status'),
                items: DefectStatus.values
                    .map(
                      (s) => DropdownMenuItem(value: s, child: Text(s.label)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() => _status = value);
                  }
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _descriptionCtrl,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Omschrijving (optioneel)',
                  hintText: 'Exacte plek, afmeting of opmerking voor nazorg',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _referenceCtrl,
                decoration: const InputDecoration(
                  labelText: 'Heijmans referentienummer (optioneel)',
                  hintText: 'Bijv. HM-2026-0412',
                ),
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppTheme.cardSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.inkDark.withValues(alpha: 0.12),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.event_outlined,
                      size: 20,
                      color: AppTheme.forestPrimary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: InkWell(
                        onTap: _pickScheduledDate,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Afspraakdatum (optioneel)',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppTheme.inkMuted,
                              ),
                            ),
                            Text(
                              _scheduledDate != null
                                  ? dateFmt.format(_scheduledDate!)
                                  : 'Nog geen afspraak ingepland',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: _scheduledDate != null
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                                color: _scheduledDate != null
                                    ? AppTheme.inkDark
                                    : AppTheme.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (_scheduledDate != null)
                      IconButton(
                        tooltip: 'Datum wissen',
                        icon: const Icon(
                          Icons.close_rounded,
                          size: 18,
                          color: AppTheme.inkMuted,
                        ),
                        onPressed: () => setState(() => _scheduledDate = null),
                      )
                    else
                      TextButton(
                        onPressed: _pickScheduledDate,
                        child: const Text('Kies datum'),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                'Foto\'s',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.inkDark,
                ),
              ),
              const SizedBox(height: 8),
              if (_photoPaths.isNotEmpty) ...[
                SizedBox(
                  height: 82,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: _photoPaths.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final relPath = _photoPaths[index];
                      return DefectPhotoThumbnail(
                        photoStore: widget.controller.photoStore,
                        relativePath: relPath,
                        size: 74,
                        onTap: () => showDefectPhotoPreview(
                          context,
                          photoStore: widget.controller.photoStore,
                          relativePath: relPath,
                          title: _titleCtrl.text.trim().isEmpty
                              ? 'Foto opleverpunt'
                              : _titleCtrl.text.trim(),
                        ),
                        onRemove: () => _removePhoto(relPath),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickingPhoto
                          ? null
                          : () => _pickPhoto(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: const Text('Camera'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickingPhoto
                          ? null
                          : () => _pickPhoto(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Bibliotheek'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: _submit,
                child: Text(_isEditing ? 'Wijzigingen opslaan' : 'Opslaan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DefectDetailSheet extends StatelessWidget {
  const _DefectDetailSheet({
    required this.controller,
    required this.defectId,
  });

  final HomeController controller;
  final String defectId;

  Future<void> _confirmDelete(
    BuildContext context,
    DeliveryDefect defect,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Opleverpunt verwijderen?'),
        content: Text(
          'Weet je zeker dat je "${defect.title}" wilt verwijderen? Eventuele bijgevoegde foto\'s worden ook verwijderd.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuleren'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.statusOverdue,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Verwijderen'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await controller.deleteDeliveryDefect(defect.id);
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM yyyy', 'nl_NL');

    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final defect = controller.findDeliveryDefectById(defectId);
        if (defect == null) {
          return const SizedBox.shrink();
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Center(
                  child: Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.inkMuted.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.forestPrimary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        defect.room,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.forestPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: defect.status.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            defect.status.icon,
                            size: 14,
                            color: defect.status.color,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            defect.status.label,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: defect.status.color,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  defect.title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.inkDark,
                  ),
                ),
                if (defect.description.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    defect.description.trim(),
                    style: const TextStyle(
                      fontSize: 14,
                      color: AppTheme.inkDark,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    _DetailChip(
                      icon: Icons.calendar_today_outlined,
                      text: 'Gemeld: ${dateFmt.format(defect.createdAt)}',
                    ),
                    if (defect.heijmansReference != null)
                      _DetailChip(
                        icon: Icons.tag_rounded,
                        text: 'Ref: ${defect.heijmansReference}',
                      ),
                    if (defect.scheduledDate != null)
                      _DetailChip(
                        icon: Icons.event_available_outlined,
                        text:
                            'Afspraak: ${dateFmt.format(defect.scheduledDate!)}',
                      ),
                    if (defect.resolvedAt != null)
                      _DetailChip(
                        icon: Icons.check_circle_outline_rounded,
                        text: 'Opgelost: ${dateFmt.format(defect.resolvedAt!)}',
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                const Text(
                  'Status bijwerken',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.inkDark,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: DefectStatus.values
                      .map(
                        (status) => ChoiceChip(
                          label: Text(status.label),
                          selected: defect.status == status,
                          showCheckmark: false,
                          selectedColor: status.color.withValues(alpha: 0.18),
                          labelStyle: TextStyle(
                            fontSize: 12.5,
                            fontWeight: defect.status == status
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: defect.status == status
                                ? status.color
                                : AppTheme.inkDark,
                          ),
                          onSelected: (_) => controller.updateDefectStatus(
                            defect.id,
                            status,
                          ),
                        ),
                      )
                      .toList(),
                ),
                if (defect.photoRelativePaths.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    'Foto\'s (${defect.photoRelativePaths.length})',
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.inkDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: defect.photoRelativePaths
                        .map(
                          (relPath) => DefectPhotoThumbnail(
                            photoStore: controller.photoStore,
                            relativePath: relPath,
                            size: 84,
                            onTap: () => showDefectPhotoPreview(
                              context,
                              photoStore: controller.photoStore,
                              relativePath: relPath,
                              title: defect.title,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => showAddDefectSheet(
                          context,
                          controller: controller,
                          existing: defect,
                        ),
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        label: const Text('Bewerken'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.statusOverdue,
                          side: const BorderSide(color: AppTheme.statusOverdue),
                        ),
                        onPressed: () => _confirmDelete(context, defect),
                        icon: const Icon(Icons.delete_outline, size: 18),
                        label: const Text('Verwijderen'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DetailChip extends StatelessWidget {
  const _DetailChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppTheme.cardSurface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.inkDark.withValues(alpha: 0.08)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: AppTheme.inkMuted),
          const SizedBox(width: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppTheme.inkDark,
            ),
          ),
        ],
      ),
    );
  }
}
