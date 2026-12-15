import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../models/dossier_item.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/add_dossier_sheet.dart';

class DossierScreen extends StatefulWidget {
  const DossierScreen({super.key, required this.controller});

  final HomeController controller;

  @override
  State<DossierScreen> createState() => _DossierScreenState();
}

class _DossierScreenState extends State<DossierScreen> {
  DossierDocumentType? _typeFilter;

  Future<void> _editInstallation(HomeInstallation installation) async {
    final modelCtrl = TextEditingController(text: installation.brandModel);
    final installerCtrl = TextEditingController(
      text: installation.installerName,
    );
    final phoneCtrl = TextEditingController(text: installation.installerPhone);
    final serialCtrl = TextEditingController(
      text: installation.serialNumber ?? '',
    );
    final notesCtrl = TextEditingController(text: installation.notes ?? '');

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: AppTheme.warmCanvas,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            16,
            20,
            MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  installation.name,
                  style: const TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: modelCtrl,
                  decoration: const InputDecoration(labelText: 'Merk & type'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: serialCtrl,
                  decoration: const InputDecoration(labelText: 'Serienummer'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: installerCtrl,
                  decoration: const InputDecoration(labelText: 'Installateur'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: phoneCtrl,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'Telefoonnummer / servicecontact',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Notities (bijv. filtertype of garantiecode)',
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () async {
                    await widget.controller.updateInstallation(
                      installation.copyWith(
                        brandModel: modelCtrl.text.trim(),
                        installerName: installerCtrl.text.trim(),
                        installerPhone: phoneCtrl.text.trim(),
                        serialNumber: serialCtrl.text.trim().isEmpty
                            ? null
                            : serialCtrl.text.trim(),
                        notes: notesCtrl.text.trim().isEmpty
                            ? null
                            : notesCtrl.text.trim(),
                      ),
                    );
                    if (context.mounted) Navigator.of(context).pop();
                  },
                  child: const Text('Gegevens opslaan'),
                ),
              ],
            ),
          ),
        );
      },
    );

    modelCtrl.dispose();
    installerCtrl.dispose();
    phoneCtrl.dispose();
    serialCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final docs = widget.controller.dossierDocuments.where((d) {
      if (_typeFilter == null) return true;
      return d.type == _typeFilter;
    }).toList();
    final dateFmt = DateFormat('d MMM yyyy', 'nl_NL');

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Woningdossier'),
          bottom: const TabBar(
            labelColor: AppTheme.forestPrimary,
            indicatorColor: AppTheme.forestPrimary,
            tabs: [
              Tab(text: 'Documenten & Facturen'),
              Tab(text: 'Installaties'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () =>
              showAddDossierSheet(context, controller: widget.controller),
          backgroundColor: AppTheme.forestPrimary,
          foregroundColor: Colors.white,
          icon: const Icon(Icons.note_add_outlined),
          label: const Text('Document'),
        ),
        body: TabBarView(
          children: [
            // TAB 1: Documents & warranty records
            Column(
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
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
                Expanded(
                  child: docs.isEmpty
                      ? const Center(
                          child: Text(
                            'Geen documenten in deze categorie.',
                            style: TextStyle(color: AppTheme.inkMuted),
                          ),
                        )
                      : ListView.separated(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                          itemCount: docs.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 10),
                          itemBuilder: (context, index) {
                            final doc = docs[index];
                            return Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.all(10),
                                          decoration: BoxDecoration(
                                            color: AppTheme.forestPrimary
                                                .withValues(alpha: 0.1),
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          child: Icon(
                                            doc.type.icon,
                                            color: AppTheme.forestPrimary,
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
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
                                          onPressed: () => widget.controller
                                              .deleteDossierDocument(doc.id),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 10),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 6,
                                      children: [
                                        _DossierTag(
                                          text: dateFmt.format(doc.date),
                                        ),
                                        if (doc.provider != null)
                                          _DossierTag(text: doc.provider!),
                                        if (doc.referenceNumber != null)
                                          _DossierTag(
                                            text: 'Ref: ${doc.referenceNumber}',
                                          ),
                                        if (doc.warrantyUntil != null)
                                          _DossierTag(
                                            text:
                                                'Garantie t/m ${dateFmt.format(doc.warrantyUntil!)}',
                                            color: AppTheme.statusWarranty,
                                          ),
                                      ],
                                    ),
                                    if (doc.notes != null) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        doc.notes!,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppTheme.inkMuted,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),

            // TAB 2: Home installations & specs
            ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
              itemCount: widget.controller.installations.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                final item = widget.controller.installations[index];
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
                            'Installateur: ${item.installerName}${item.installerPhone.isNotEmpty ? ' (${item.installerPhone})' : ''}',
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
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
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
