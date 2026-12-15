import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../models/dossier_item.dart';
import '../services/dossier_pdf_export_service.dart';
import '../services/external_action_launcher.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/add_dossier_sheet.dart';
import '../widgets/add_passport_item_sheet.dart';
import '../widgets/backup_restore_helper.dart';
import '../widgets/dossier_attachment_widgets.dart';
import '../widgets/huispaspoort_tab.dart';
import '../widgets/warranty_timeline_card.dart';
import 'aftercare_screen.dart';

class DossierScreen extends StatefulWidget {
  const DossierScreen({
    super.key,
    required this.controller,
    this.actionLauncher = const ExternalActionLauncher(),
    this.pdfExportService,
    this.backupHelper = const BackupRestoreHelper(),
  });

  final HomeController controller;
  final ExternalActionLauncher actionLauncher;
  final DossierPdfExportService? pdfExportService;
  final BackupRestoreHelper backupHelper;

  @override
  State<DossierScreen> createState() => _DossierScreenState();
}

class _DossierScreenState extends State<DossierScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late final DossierPdfExportService _pdfExportService;
  DossierDocumentType? _typeFilter;

  @override
  void initState() {
    super.initState();
    _pdfExportService = widget.pdfExportService ?? DossierPdfExportService();
    _tabController = TabController(length: 3, vsync: this)
      ..addListener(_handleTabChanged);
  }

  Future<void> _exportPdf() async {
    try {
      await _pdfExportService.layoutWoningdossierPdf(widget.controller);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kan Woningdossier PDF nu niet genereren.'),
          ),
        );
      }
    }
  }

  void _handleTabChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _tabController
      ..removeListener(_handleTabChanged)
      ..dispose();
    super.dispose();
  }

  Future<void> _launchAction(
    Future<bool> Function() action,
    String failureMessage,
  ) async {
    final launched = await action();
    if (!launched && mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failureMessage)));
    }
  }

  Future<void> _editInstallation(HomeInstallation installation) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.warmCanvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _EditInstallationSheet(
        controller: widget.controller,
        installation: installation,
      ),
    );
  }

  Widget _buildDocumentCard(
    BuildContext context,
    DossierDocument doc,
    DateFormat dateFmt,
  ) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppTheme.forestPrimary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(doc.type.icon, color: AppTheme.forestPrimary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        doc.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${doc.type.label} • ${doc.categoryName}',
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Verwijderen',
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 20,
                    color: AppTheme.inkMuted,
                  ),
                  onPressed: () =>
                      widget.controller.deleteDossierDocument(doc.id),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                _DossierTag(text: dateFmt.format(doc.date)),
                if (doc.provider != null) _DossierTag(text: doc.provider!),
                if (doc.referenceNumber != null)
                  _DossierTag(text: 'Ref: ${doc.referenceNumber}'),
                if (doc.warrantyUntil != null)
                  _DossierTag(
                    text: 'Garantie t/m ${dateFmt.format(doc.warrantyUntil!)}',
                    color: AppTheme.statusWarranty,
                  ),
              ],
            ),
            if (doc.attachments.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: doc.attachments
                    .map(
                      (att) => DossierAttachmentChip(
                        attachment: att,
                        fileStore: widget.controller.dossierFileStore,
                      ),
                    )
                    .toList(),
              ),
            ],
            if (doc.notes != null) ...[
              const SizedBox(height: 8),
              Text(
                doc.notes!,
                style: const TextStyle(fontSize: 13, color: AppTheme.inkMuted),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget? _buildFloatingActionButton() {
    switch (_tabController.index) {
      case 0:
        return FloatingActionButton.extended(
          onPressed: () =>
              showAddDossierSheet(context, controller: widget.controller),
          backgroundColor: AppTheme.forestPrimary,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.note_add_outlined),
          label: const Text('Document'),
        );
      case 2:
        return FloatingActionButton.extended(
          onPressed: () => showPassportAddChoiceSheet(
            context,
            controller: widget.controller,
          ),
          backgroundColor: AppTheme.forestPrimary,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.add),
          label: const Text('Toevoegen'),
        );
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final dateFmt = DateFormat('d MMM yyyy', 'nl_NL');

    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final docs = widget.controller.dossierDocuments.where((d) {
          if (_typeFilter == null) return true;
          return d.type == _typeFilter;
        }).toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('Woningdossier'),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Exporteren & back-up',
                onSelected: (action) {
                  switch (action) {
                    case 'pdf':
                      _exportPdf();
                    case 'backup_export':
                      widget.backupHelper.exportBackup(
                        context,
                        widget.controller,
                      );
                    case 'backup_restore':
                      widget.backupHelper.importBackupWithConfirmation(
                        context,
                        widget.controller,
                      );
                  }
                },
                itemBuilder: (context) => const [
                  PopupMenuItem<String>(
                    value: 'pdf',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.picture_as_pdf_outlined, size: 20),
                      title: Text('Exporteer als PDF'),
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'backup_export',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.download_outlined, size: 20),
                      title: Text('Back-up exporteren (JSON)'),
                    ),
                  ),
                  PopupMenuItem<String>(
                    value: 'backup_restore',
                    child: ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.upload_file_outlined, size: 20),
                      title: Text('Back-up herstellen'),
                    ),
                  ),
                ],
              ),
            ],
            bottom: TabBar(
              controller: _tabController,
              labelColor: AppTheme.forestPrimary,
              indicatorColor: AppTheme.forestPrimary,
              tabs: const [
                Tab(text: 'Documenten'),
                Tab(text: 'Installaties'),
                Tab(text: 'Huispaspoort'),
              ],
            ),
          ),
          floatingActionButton: _buildFloatingActionButton(),
          body: TabBarView(
            controller: _tabController,
            children: [
              // TAB 1: Aftercare entry, Warranty timeline & Documents
              ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
                children: [
                  _AftercareDossierCard(
                    controller: widget.controller,
                    dateFmt: dateFmt,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            AftercareScreen(controller: widget.controller),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  WarrantyTimelineCard(
                    items: widget.controller.warrantyTimelineItems,
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.fromLTRB(0, 12, 0, 10),
                    child: Row(
                      children: [
                        FilterChip(
                          label: const Text('Alles'),
                          selected: _typeFilter == null,
                          showCheckmark: false,
                          onSelected: (_) => setState(() => _typeFilter = null),
                        ),
                        const SizedBox(width: 8),
                        ...DossierDocumentType.values.map(
                          (type) => Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: FilterChip(
                              label: Text(type.label),
                              selected: _typeFilter == type,
                              showCheckmark: false,
                              onSelected: (_) =>
                                  setState(() => _typeFilter = type),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (docs.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          'Geen documenten in deze categorie.',
                          style: TextStyle(color: AppTheme.inkMuted),
                        ),
                      ),
                    )
                  else
                    for (var i = 0; i < docs.length; i++) ...[
                      if (i > 0) const SizedBox(height: 10),
                      _buildDocumentCard(context, docs[i], dateFmt),
                    ],
                ],
              ),

              // TAB 2: Home installations & specs
              ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
                itemCount: widget.controller.installations.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final item = widget.controller.installations[index];
                  final hasActions =
                      item.hasInstallerPhone ||
                      item.hasInstallerEmail ||
                      item.hasValidReorderUrl;

                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _editInstallation(item),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    item.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.edit_outlined,
                                  size: 18,
                                  color: AppTheme.inkMuted,
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.brandModel,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w500,
                                color: AppTheme.forestPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Installateur: ${item.installerName}${item.hasInstallerPhone ? ' (${item.installerPhone})' : ''}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.inkMuted,
                              ),
                            ),
                            if (item.hasInstallerEmail)
                              Text(
                                'E-mail: ${item.installerEmail}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.inkMuted,
                                ),
                              ),
                            if (item.serialNumber != null)
                              Text(
                                'Serienummer: ${item.serialNumber}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.inkMuted,
                                ),
                              ),
                            if (item.consumableSpec != null &&
                                item.consumableSpec!.trim().isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.sageSecondary.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.inventory_2_outlined,
                                      size: 16,
                                      color: AppTheme.forestPrimary,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        item.consumableSpec!,
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.inkDark,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            if (item.notes != null) ...[
                              const SizedBox(height: 6),
                              Text(
                                item.notes!,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppTheme.inkDark,
                                ),
                              ),
                            ],
                            if (hasActions) ...[
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  if (item.hasInstallerPhone)
                                    OutlinedButton.icon(
                                      onPressed: () => _launchAction(
                                        () => widget.actionLauncher.callPhone(
                                          item.installerPhone,
                                        ),
                                        'Kan bel-app niet openen voor dit nummer.',
                                      ),
                                      icon: const Icon(
                                        Icons.call_outlined,
                                        size: 16,
                                      ),
                                      label: const Text('Bellen'),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                  if (item.hasInstallerEmail)
                                    OutlinedButton.icon(
                                      onPressed: () => _launchAction(
                                        () => widget.actionLauncher.sendEmail(
                                          item.installerEmail!,
                                          subject: 'Vraag over ${item.name}',
                                        ),
                                        'Kan e-mailapp niet openen.',
                                      ),
                                      icon: const Icon(
                                        Icons.mail_outline,
                                        size: 16,
                                      ),
                                      label: const Text('Mailen'),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                  if (item.hasValidReorderUrl)
                                    FilledButton.tonalIcon(
                                      onPressed: () => _launchAction(
                                        () => widget.actionLauncher.openUrl(
                                          item.reorderUrl!,
                                        ),
                                        'Kan nabestellink niet openen.',
                                      ),
                                      icon: const Icon(
                                        Icons.open_in_new,
                                        size: 16,
                                      ),
                                      label: const Text('Nabestellen'),
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppTheme
                                            .terracottaAccent
                                            .withValues(alpha: 0.14),
                                        foregroundColor:
                                            AppTheme.terracottaAccent,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 8,
                                        ),
                                        visualDensity: VisualDensity.compact,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),

              // TAB 3: Huispaspoort (rooms, paint swatches & materials)
              HuispaspoortTab(controller: widget.controller),
            ],
          ),
        );
      },
    );
  }
}

class _EditInstallationSheet extends StatefulWidget {
  const _EditInstallationSheet({
    required this.controller,
    required this.installation,
  });

  final HomeController controller;
  final HomeInstallation installation;

  @override
  State<_EditInstallationSheet> createState() => _EditInstallationSheetState();
}

class _EditInstallationSheetState extends State<_EditInstallationSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _modelCtrl;
  late final TextEditingController _installerCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _emailCtrl;
  late final TextEditingController _serialCtrl;
  late final TextEditingController _consumableCtrl;
  late final TextEditingController _reorderUrlCtrl;
  late final TextEditingController _notesCtrl;

  @override
  void initState() {
    super.initState();
    final inst = widget.installation;
    _modelCtrl = TextEditingController(text: inst.brandModel);
    _installerCtrl = TextEditingController(text: inst.installerName);
    _phoneCtrl = TextEditingController(text: inst.installerPhone);
    _emailCtrl = TextEditingController(text: inst.installerEmail ?? '');
    _serialCtrl = TextEditingController(text: inst.serialNumber ?? '');
    _consumableCtrl = TextEditingController(text: inst.consumableSpec ?? '');
    _reorderUrlCtrl = TextEditingController(text: inst.reorderUrl ?? '');
    _notesCtrl = TextEditingController(text: inst.notes ?? '');
  }

  @override
  void dispose() {
    _modelCtrl.dispose();
    _installerCtrl.dispose();
    _phoneCtrl.dispose();
    _emailCtrl.dispose();
    _serialCtrl.dispose();
    _consumableCtrl.dispose();
    _reorderUrlCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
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
              Text(
                widget.installation.name,
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _modelCtrl,
                decoration: const InputDecoration(labelText: 'Merk & type'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _serialCtrl,
                decoration: const InputDecoration(labelText: 'Serienummer'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _installerCtrl,
                decoration: const InputDecoration(labelText: 'Installateur'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Telefoonnummer / servicecontact',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'E-mailadres installateur (optioneel)',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _consumableCtrl,
                decoration: const InputDecoration(
                  labelText: 'Filter- / verbruiksartikel (optioneel)',
                  hintText: 'Bijv. ISO Coarse + ePM1 (F7) 500x160mm',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _reorderUrlCtrl,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'Nabestellink (optioneel)',
                  hintText: 'https://...',
                ),
                validator: validateReorderUrlInput,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _notesCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Notities (bijv. garantiecode)',
                ),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  if (!_formKey.currentState!.validate()) return;
                  await widget.controller.updateInstallation(
                    widget.installation.copyWith(
                      brandModel: _modelCtrl.text.trim(),
                      installerName: _installerCtrl.text.trim(),
                      installerPhone: _phoneCtrl.text.trim(),
                      installerEmail: _emailCtrl.text.trim().isEmpty
                          ? null
                          : _emailCtrl.text.trim(),
                      consumableSpec: _consumableCtrl.text.trim().isEmpty
                          ? null
                          : _consumableCtrl.text.trim(),
                      reorderUrl: _reorderUrlCtrl.text.trim().isEmpty
                          ? null
                          : _reorderUrlCtrl.text.trim(),
                      serialNumber: _serialCtrl.text.trim().isEmpty
                          ? null
                          : _serialCtrl.text.trim(),
                      notes: _notesCtrl.text.trim().isEmpty
                          ? null
                          : _notesCtrl.text.trim(),
                    ),
                  );
                  if (context.mounted) Navigator.of(context).pop();
                },
                child: const Text('Gegevens opslaan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AftercareDossierCard extends StatelessWidget {
  const _AftercareDossierCard({
    required this.controller,
    required this.dateFmt,
    required this.onTap,
  });

  final HomeController controller;
  final DateFormat dateFmt;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final openCount = controller.openDeliveryDefects.length;
    final totalCount = controller.deliveryDefects.length;
    final nextMilestone = controller.nextRelevantAftercareMilestone;

    final String subtitle;
    if (openCount > 0) {
      subtitle =
          '$openCount openstaand${openCount == 1 ? ' punt' : 'e punten'} • Heijmans Nazorg & mijlpalen';
    } else if (totalCount > 0) {
      subtitle = 'Alle $totalCount punten opgelost • Mijlpalen & export';
    } else if (nextMilestone != null) {
      subtitle =
          'Opleverpunten, foto\'s & mijlpalen (${dateFmt.format(nextMilestone.targetDate)})';
    } else {
      subtitle = 'Opleverpunten per ruimte, foto\'s & Woningborg-mijlpalen';
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppTheme.forestPrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.checklist_rtl_rounded,
                  color: AppTheme.forestPrimary,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Opleverpunten & Nazorg',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14.5,
                        color: AppTheme.inkDark,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppTheme.inkMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DossierTag extends StatelessWidget {
  const _DossierTag({required this.text, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fg = color ?? AppTheme.inkMuted;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color != null
            ? color!.withValues(alpha: 0.11)
            : AppTheme.warmCanvas,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: fg,
        ),
      ),
    );
  }
}
