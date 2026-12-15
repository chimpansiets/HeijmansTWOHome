import 'package:material_ui/material_ui.dart';

import '../models/maintenance_task.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';

Future<void> showAddTaskSheet(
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
    builder: (context) => _AddTaskSheet(controller: controller),
  );
}

class _AddTaskSheet extends StatefulWidget {
  const _AddTaskSheet({required this.controller});

  final HomeController controller;

  @override
  State<_AddTaskSheet> createState() => _AddTaskSheetState();
}

class _AddTaskSheetState extends State<_AddTaskSheet> {
  final _formKey = GlobalKey<FormState>();
  final _componentController = TextEditingController();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _tipController = TextEditingController();
  final _estimatedCostController = TextEditingController();

  MaintenanceCategory _category = MaintenanceCategory.exterior;
  PerformerType _performer = PerformerType.resident;
  SeasonalBundle _season = SeasonalBundle.none;
  int _intervalDays = 180;
  bool _warrantyRequired = false;

  @override
  void dispose() {
    _componentController.dispose();
    _titleController.dispose();
    _descriptionController.dispose();
    _tipController.dispose();
    _estimatedCostController.dispose();
    super.dispose();
  }

  String _intervalLabel(int days) {
    if (days <= 30) return 'Maandelijks';
    if (days <= 90) return 'Per kwartaal';
    if (days <= 180) return 'Halfjaarlijks';
    if (days <= 365) return 'Jaarlijks';
    return 'Elke ${(days / 365).round()} jaar';
  }

  @override
  Widget build(BuildContext context) {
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
                'Eigen onderhoudstaak toevoegen',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              DropdownButtonFormField<MaintenanceCategory>(
                initialValue: _category,
                decoration: const InputDecoration(labelText: 'Categorie'),
                items: MaintenanceCategory.values
                    .map(
                      (c) => DropdownMenuItem(value: c, child: Text(c.label)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _category = v);
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _componentController,
                decoration: const InputDecoration(
                  labelText: 'Onderdeel (bijv. Laadpaal of Airco)',
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Vul een onderdeel in' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _titleController,
                decoration: const InputDecoration(labelText: 'Onderhoudstaak'),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Vul een taak in' : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _descriptionController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Omschrijving / werkwijze',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<int>(
                      initialValue: _intervalDays,
                      decoration: const InputDecoration(labelText: 'Interval'),
                      items: const [
                        DropdownMenuItem(value: 30, child: Text('Maandelijks')),
                        DropdownMenuItem(value: 90, child: Text('Per kwartaal')),
                        DropdownMenuItem(
                          value: 180,
                          child: Text('Halfjaarlijks'),
                        ),
                        DropdownMenuItem(value: 365, child: Text('Jaarlijks')),
                        DropdownMenuItem(value: 730, child: Text('Elke 2 jaar')),
                        DropdownMenuItem(
                          value: 1825,
                          child: Text('Elke 5 jaar'),
                        ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _intervalDays = v);
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DropdownButtonFormField<PerformerType>(
                      initialValue: _performer,
                      decoration: const InputDecoration(labelText: 'Uitvoerder'),
                      items: PerformerType.values
                          .map(
                            (p) => DropdownMenuItem(
                              value: p,
                              child: Text(p.label),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _performer = v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<SeasonalBundle>(
                initialValue: _season,
                decoration: const InputDecoration(labelText: 'Seizoensbundel'),
                items: SeasonalBundle.values
                    .map(
                      (s) => DropdownMenuItem(value: s, child: Text(s.label)),
                    )
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _season = v);
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _estimatedCostController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Geschatte kosten per keer in € (optioneel)',
                  prefixText: '€ ',
                ),
                validator: (v) {
                  if (v == null || v.trim().isEmpty) return null;
                  final parsed = double.tryParse(
                    v.trim().replaceAll(',', '.'),
                  );
                  if (parsed == null || parsed < 0) {
                    return 'Vul een geldig bedrag in';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _tipController,
                decoration: const InputDecoration(
                  labelText: 'Let-op tip (optioneel)',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Verplicht voor fabrieksgarantie'),
                value: _warrantyRequired,
                onChanged: (v) => setState(() => _warrantyRequired = v),
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () async {
                  if (!_formKey.currentState!.validate()) return;
                  final rawCost = _estimatedCostController.text.trim();
                  final estimatedCost = rawCost.isEmpty
                      ? null
                      : double.tryParse(rawCost.replaceAll(',', '.'));
                  final task = MaintenanceTask(
                    id: 'custom_${DateTime.now().millisecondsSinceEpoch}',
                    category: _category,
                    component: _componentController.text.trim(),
                    title: _titleController.text.trim(),
                    description: _descriptionController.text.trim().isEmpty
                        ? _titleController.text.trim()
                        : _descriptionController.text.trim(),
                    baseIntervalDays: _intervalDays,
                    intervalSummary: _intervalLabel(_intervalDays),
                    performer: _performer,
                    triggerType: TriggerType.calendar,
                    seasonalBundle: _season,
                    warrantyRequired: _warrantyRequired,
                    warningTip: _tipController.text.trim().isEmpty
                        ? null
                        : _tipController.text.trim(),
                    isCustom: true,
                    defaultEstimatedCostEuro: estimatedCost,
                  );
                  await widget.controller.addCustomTask(task);
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: const Text('Taak toevoegen'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
