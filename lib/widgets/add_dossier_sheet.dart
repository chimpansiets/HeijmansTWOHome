import 'dart:async';

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/dossier_item.dart';
import '../models/maintenance_task.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';
import 'dossier_attachment_widgets.dart';

Future<void> showAddDossierSheet(
  BuildContext context, {
  required HomeController controller,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.warmCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _AddDossierSheet(controller: controller),
  );
}

class _AddDossierSheet extends StatefulWidget {
  const _AddDossierSheet({required this.controller});

  final HomeController controller;

  @override
  State<_AddDossierSheet> createState() => _AddDossierSheetState();
}

class _AddDossierSheetState extends State<_AddDossierSheet> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _providerController = TextEditingController();
  final _refController = TextEditingController();
  final _notesController = TextEditingController();

  late final String _docId;
  DossierDocumentType _type = DossierDocumentType.maintenanceReport;
  String _categoryName = MaintenanceCategory.heating.label;
  String? _linkedTaskId;
  DateTime? _warrantyUntil;
  List<DossierAttachment> _attachments = const [];
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _docId = 'doc_${DateTime.now().millisecondsSinceEpoch}';
  }

  @override
  void dispose() {
    if (!_saved && _attachments.isNotEmpty) {
      unawaited(
        widget.controller.dossierFileStore.deleteAllForDocument(
          _docId,
          attachments: _attachments,
        ),
      );
    }
    _titleController.dispose();
    _providerController.dispose();
    _refController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickWarrantyDate() async {
    final now = DateTime.now();
    final initial = _warrantyUntil ?? DateTime(now.year + 2, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2015),
      lastDate: DateTime(now.year + 30),
      locale: const Locale('nl', 'NL'),
    );
    if (picked != null && mounted) {
      setState(() => _warrantyUntil = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasks = widget.controller.evaluatedTasks;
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
              const Text(
                'Document toevoegen aan dossier',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<DossierDocumentType>(
                initialValue: _type,
                decoration: const InputDecoration(labelText: 'Type document'),
                items: DossierDocumentType.values
                    .map(
                      (t) => DropdownMenuItem(value: t, child: Text(t.label)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _type = v);
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(
                  labelText: 'Titel (bijv. Onderhoudsrapport Warmtepomp 2027)',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Vul een titel in' : null,
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: _categoryName,
                decoration: const InputDecoration(labelText: 'Categorie'),
                items: [
                  ...MaintenanceCategory.values.map(
                    (c) => DropdownMenuItem(value: c.label, child: Text(c.label)),
                  ),
                  const DropdownMenuItem(
                    value: 'Algemeen',
                    child: Text('Algemeen'),
                  ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _categoryName = v);
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _providerController,
                decoration: const InputDecoration(
                  labelText: 'Leverancier / Installateur (optioneel)',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _refController,
                decoration: const InputDecoration(
                  labelText: 'Factuur- / polisnummer (optioneel)',
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  leading: const Icon(
                    Icons.verified_user_outlined,
                    color: AppTheme.statusWarranty,
                  ),
                  title: const Text(
                    'Garantie t/m (optioneel)',
                    style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    _warrantyUntil != null
                        ? dateFmt.format(_warrantyUntil!)
                        : 'Geen einddatum ingesteld',
                    style: const TextStyle(fontSize: 12.5),
                  ),
                  trailing: _warrantyUntil != null
                      ? IconButton(
                          tooltip: 'Wis datum',
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () => setState(() => _warrantyUntil = null),
                        )
                      : const Icon(Icons.calendar_today_outlined, size: 18),
                  onTap: _pickWarrantyDate,
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: _linkedTaskId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Koppel aan onderhoudstaak (optioneel)',
                ),
                items: [
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('Geen koppeling'),
                  ),
                  ...tasks.map(
                    (t) => DropdownMenuItem<String?>(
                      value: t.task.id,
                      child: Text(
                        '${t.task.component}: ${t.task.title}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
                onChanged: (v) => setState(() => _linkedTaskId = v),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Notities (optioneel)',
                ),
              ),
              const SizedBox(height: 14),
              DossierAttachmentPickerSection(
                docId: _docId,
                fileStore: widget.controller.dossierFileStore,
                attachments: _attachments,
                onChanged: (updated) => setState(() => _attachments = updated),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  if (!_formKey.currentState!.validate()) return;
                  final doc = DossierDocument(
                    id: _docId,
                    title: _titleController.text.trim(),
                    type: _type,
                    categoryName: _categoryName,
                    date: DateTime.now(),
                    provider: _providerController.text.trim().isEmpty
                        ? null
                        : _providerController.text.trim(),
                    referenceNumber: _refController.text.trim().isEmpty
                        ? null
                        : _refController.text.trim(),
                    notes: _notesController.text.trim().isEmpty
                        ? null
                        : _notesController.text.trim(),
                    linkedTaskId: _linkedTaskId,
                    warrantyUntil: _warrantyUntil,
                    attachments: _attachments,
                  );
                  _saved = true;
                  await widget.controller.addDossierDocument(doc);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: const Text('Opslaan in dossier'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
