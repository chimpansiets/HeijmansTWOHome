import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/dossier_item.dart';
import '../models/maintenance_task.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';
import 'dossier_attachment_widgets.dart';

Future<void> showTaskDetailSheet(
  BuildContext context, {
  required HomeController controller,
  required String taskId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: AppTheme.warmCanvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _TaskDetailSheet(
      controller: controller,
      taskId: taskId,
    ),
  );
}

class _TaskDetailSheet extends StatefulWidget {
  const _TaskDetailSheet({
    required this.controller,
    required this.taskId,
  });

  final HomeController controller;
  final String taskId;

  @override
  State<_TaskDetailSheet> createState() => _TaskDetailSheetState();
}

class _TaskDetailSheetState extends State<_TaskDetailSheet> {
  final _notesController = TextEditingController();
  final _performerController = TextEditingController();
  final _costController = TextEditingController();
  final _docTitleController = TextEditingController();
  final _docRefController = TextEditingController();
  late final String _pendingDocId;
  bool _saveToDossier = false;
  bool _showCompleteForm = false;
  DateTime? _docWarrantyUntil;
  List<DossierAttachment> _docAttachments = const [];
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _pendingDocId = 'doc_${DateTime.now().millisecondsSinceEpoch}';
    final evaluated = widget.controller.findTaskById(widget.taskId);
    if (evaluated != null) {
      _performerController.text = evaluated.task.performer.label;
      _saveToDossier = evaluated.task.warrantyRequired;
      _docTitleController.text =
          'Onderhoudsrapport ${evaluated.task.component}';
    }
  }

  @override
  void dispose() {
    if (!_saved && _docAttachments.isNotEmpty) {
      unawaited(
        widget.controller.dossierFileStore.deleteAllForDocument(
          _pendingDocId,
          attachments: _docAttachments,
        ),
      );
    }
    _notesController.dispose();
    _performerController.dispose();
    _costController.dispose();
    _docTitleController.dispose();
    _docRefController.dispose();
    super.dispose();
  }

  Future<void> _pickDocWarrantyDate() async {
    final now = DateTime.now();
    final initial =
        _docWarrantyUntil ?? DateTime(now.year + 2, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2015),
      lastDate: DateTime(now.year + 30),
      locale: const Locale('nl', 'NL'),
    );
    if (picked != null && mounted) {
      setState(() => _docWarrantyUntil = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final evaluated = widget.controller.findTaskById(widget.taskId);
        if (evaluated == null) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Taak niet gevonden.'),
          );
        }

        final task = evaluated.task;
        final linkedDocs = widget.controller.documentsForTask(task.id);
        final dateFmt = DateFormat('d MMMM yyyy', 'nl_NL');

        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return ListView(
              controller: scrollController,
              padding: EdgeInsets.fromLTRB(
                20,
                12,
                20,
                MediaQuery.of(context).viewInsets.bottom + 28,
              ),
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
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: task.category.color.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        task.category.icon,
                        color: task.category.color,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${task.category.label} • ${task.component}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            task.title,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.inkDark,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          task.description,
                          style: const TextStyle(
                            fontSize: 14.5,
                            height: 1.45,
                            color: AppTheme.inkDark,
                          ),
                        ),
                        const Divider(height: 24),
                        _DetailRow(
                          icon: Icons.repeat_rounded,
                          label: 'Interval',
                          value: evaluated.effectiveIntervalLabel,
                        ),
                        const SizedBox(height: 8),
                        _DetailRow(
                          icon: Icons.event_outlined,
                          label: 'Volgende keer',
                          value: evaluated.nextDueDate != null
                              ? dateFmt.format(evaluated.nextDueDate!)
                              : 'Op basis van signaal',
                        ),
                        const SizedBox(height: 8),
                        _DetailRow(
                          icon: Icons.person_outline_rounded,
                          label: 'Uitvoerder',
                          value: task.performer.label,
                        ),
                        const SizedBox(height: 8),
                        _DetailRow(
                          icon: task.triggerType.icon,
                          label: 'Meldingstype',
                          value: task.triggerType.label,
                        ),
                        if (task.seasonalBundle != SeasonalBundle.none) ...[
                          const SizedBox(height: 8),
                          _DetailRow(
                            icon: Icons.wb_sunny_outlined,
                            label: 'Seizoensbundel',
                            value: task.seasonalBundle.label,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                if (evaluated.dynamicReason != null) ...[
                  const SizedBox(height: 12),
                  _InfoBanner(
                    icon: Icons.auto_awesome_rounded,
                    color: AppTheme.forestPrimary,
                    title: 'Dynamisch interval actief',
                    body: evaluated.dynamicReason!,
                  ),
                ],
                if (task.warrantyRequired) ...[
                  const SizedBox(height: 12),
                  const _InfoBanner(
                    icon: Icons.verified_user_outlined,
                    color: AppTheme.statusWarranty,
                    title: 'Belangrijk voor fabrieksgarantie',
                    body:
                        'Voeg na uitvoering het onderhoudsrapport of de factuur toe aan het Woningdossier.',
                  ),
                ],
                if (task.warningTip != null) ...[
                  const SizedBox(height: 12),
                  _InfoBanner(
                    icon: Icons.warning_amber_rounded,
                    color: AppTheme.statusSoon,
                    title: 'Let op',
                    body: task.warningTip!,
                  ),
                ],
                if (task.usageThreshold != null) ...[
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'Verbruiksmeter',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                '${evaluated.currentUsage.round()} / ${task.usageThreshold!.round()} ${task.usageUnit}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.forestPrimary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Slider(
                            value: evaluated.currentUsage.clamp(
                              0,
                              task.usageThreshold!,
                            ),
                            min: 0,
                            max: task.usageThreshold!,
                            divisions: 35,
                            activeColor: AppTheme.forestPrimary,
                            label:
                                '${evaluated.currentUsage.round()} ${task.usageUnit}',
                            onChanged: (value) {
                              widget.controller.updateUsage(task.id, value);
                            },
                          ),
                          const Text(
                            'Schuif om het geschatte verbruik bij te werken. Bij vervanging wordt de teller automatisch gereset.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppTheme.inkMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (!_showCompleteForm) ...[
                  FilledButton.icon(
                    onPressed: () => setState(() => _showCompleteForm = true),
                    icon: const Icon(Icons.check_circle_outline),
                    label: const Text('Markeer als uitgevoerd'),
                  ),
                  if (evaluated.nextDueDate != null) ...[
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await widget.controller.exportTaskToCalendar(evaluated);
                      },
                      icon: const Icon(Icons.event_available_outlined),
                      label: const Text('Zet in agenda (.ics)'),
                    ),
                  ],
                ] else
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Uitvoering registreren',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _performerController,
                            decoration: const InputDecoration(
                              labelText: 'Uitgevoerd door',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _costController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Kosten in € (optioneel)',
                              prefixText: '€ ',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _notesController,
                            maxLines: 2,
                            decoration: const InputDecoration(
                              labelText: 'Notitie (bijv. filtertype of druk)',
                            ),
                          ),
                          const SizedBox(height: 8),
                          SwitchListTile(
                            contentPadding: EdgeInsets.zero,
                            title: const Text(
                              'Rapport / factuur vastleggen in Dossier',
                              style: TextStyle(fontSize: 14),
                            ),
                            value: _saveToDossier,
                            onChanged: (v) =>
                                setState(() => _saveToDossier = v),
                          ),
                          if (_saveToDossier) ...[
                            TextField(
                              controller: _docTitleController,
                              decoration: const InputDecoration(
                                labelText: 'Documenttitel',
                              ),
                            ),
                            const SizedBox(height: 8),
                            TextField(
                              controller: _docRefController,
                              decoration: const InputDecoration(
                                labelText:
                                    'Factuur- / rapportnummer (optioneel)',
                              ),
                            ),
                            const SizedBox(height: 8),
                            Material(
                              color: AppTheme.warmCanvas,
                              borderRadius: BorderRadius.circular(12),
                              clipBehavior: Clip.antiAlias,
                              child: ListTile(
                                dense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                leading: const Icon(
                                  Icons.verified_user_outlined,
                                  size: 20,
                                  color: AppTheme.statusWarranty,
                                ),
                                title: const Text(
                                  'Garantie t/m (optioneel)',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  _docWarrantyUntil != null
                                      ? dateFmt.format(_docWarrantyUntil!)
                                      : 'Geen einddatum ingesteld',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: _docWarrantyUntil != null
                                    ? IconButton(
                                        tooltip: 'Wis datum',
                                        icon: const Icon(
                                          Icons.close_rounded,
                                          size: 18,
                                        ),
                                        onPressed: () => setState(
                                          () => _docWarrantyUntil = null,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.calendar_today_outlined,
                                        size: 18,
                                      ),
                                onTap: _pickDocWarrantyDate,
                              ),
                            ),
                            const SizedBox(height: 10),
                            DossierAttachmentPickerSection(
                              docId: _pendingDocId,
                              fileStore: widget.controller.dossierFileStore,
                              attachments: _docAttachments,
                              onChanged: (updated) =>
                                  setState(() => _docAttachments = updated),
                            ),
                          ],
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  onPressed: () =>
                                      setState(() => _showCompleteForm = false),
                                  child: const Text('Annuleren'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 2,
                                child: FilledButton(
                                  onPressed: () async {
                                    final parsedCost = double.tryParse(
                                      _costController.text.replaceAll(',', '.'),
                                    );
                                    _saved = true;
                                    await widget.controller.completeTask(
                                      taskId: task.id,
                                      performedBy:
                                          _performerController.text
                                              .trim()
                                              .isEmpty
                                          ? task.performer.label
                                          : _performerController.text.trim(),
                                      notes: _notesController.text,
                                      costEuro: parsedCost,
                                      saveToDossier: _saveToDossier,
                                      documentId: _pendingDocId,
                                      documentTitle: _docTitleController.text,
                                      documentReference: _docRefController.text,
                                      documentWarrantyUntil: _docWarrantyUntil,
                                      documentAttachments: _docAttachments,
                                    );
                                    if (context.mounted) {
                                      Navigator.of(context).pop();
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(
                                              content: Text(
                                                '${task.component} geregistreerd als uitgevoerd!',
                                              ),
                                            ),
                                          );
                                    }
                                  },
                                  child: const Text('Opslaan'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                if (linkedDocs.isNotEmpty) ...[
                  const SizedBox(height: 20),
                  const Text(
                    'Gekoppelde dossierdocumenten',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.inkDark,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...linkedDocs.map(
                    (doc) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          leading: Icon(
                            doc.type.icon,
                            color: AppTheme.forestPrimary,
                          ),
                          title: Text(
                            doc.title,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Text(
                            '${doc.type.label} • ${dateFmt.format(doc.date)}'
                            '${doc.attachments.isNotEmpty ? ' • ${doc.attachments.length} ${doc.attachments.length == 1 ? 'bijlage' : 'bijlagen'}' : ''}',
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                const Text(
                  'Uitvoeringshistorie',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.inkDark,
                  ),
                ),
                const SizedBox(height: 8),
                if (evaluated.logs.isEmpty)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Nog niet uitgevoerd sinds oplevering (${dateFmt.format(widget.controller.profile.deliveryDate)}).',
                        style: const TextStyle(color: AppTheme.inkMuted),
                      ),
                    ),
                  )
                else
                  ...evaluated.logs.map(
                    (log) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        child: ListTile(
                          leading: const Icon(
                            Icons.check_circle_rounded,
                            color: AppTheme.statusOk,
                          ),
                          title: Text(
                            dateFmt.format(log.completedAt),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Uitgevoerd door: ${log.performedBy}'),
                              if (log.costEuro != null)
                                Text(
                                  'Kosten: € ${log.costEuro!.toStringAsFixed(2)}',
                                ),
                              if (log.notes != null) Text(log.notes!),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                if (task.isCustom) ...[
                  const SizedBox(height: 16),
                  TextButton.icon(
                    onPressed: () async {
                      await widget.controller.deleteCustomTask(task.id);
                      if (context.mounted) Navigator.of(context).pop();
                    },
                    style: TextButton.styleFrom(
                      foregroundColor: AppTheme.statusOverdue,
                    ),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Eigen taak verwijderen'),
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppTheme.inkMuted),
        const SizedBox(width: 8),
        SizedBox(
          width: 112,
          child: Text(
            label,
            style: const TextStyle(fontSize: 13, color: AppTheme.inkMuted),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.inkDark,
            ),
          ),
        ),
      ],
    );
  }
}

class _InfoBanner extends StatelessWidget {
  const _InfoBanner({
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppTheme.inkDark,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
