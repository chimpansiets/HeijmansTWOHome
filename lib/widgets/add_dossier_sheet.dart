import 'package:material_ui/material_ui.dart';

import '../models/dossier_item.dart';
import '../models/maintenance_task.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';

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

  DossierDocumentType _type = DossierDocumentType.maintenanceReport;
  String _categoryName = MaintenanceCategory.heating.label;
  String? _linkedTaskId;

  @override
  void dispose() {
    _titleController.dispose();
    _providerController.dispose();
    _refController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tasks = widget.controller.evaluatedTasks;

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
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  if (!_formKey.currentState!.validate()) return;
                  final doc = DossierDocument(
                    id: 'doc_${DateTime.now().millisecondsSinceEpoch}',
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
                  );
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
