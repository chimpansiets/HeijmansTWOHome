import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

import '../models/dossier_item.dart';
import '../services/dossier_file_store.dart';
import '../theme/app_theme.dart';

/// Displays an attachment chip for a saved [DossierDocument], showing filename,
/// formatted size, missing-file status if restored on another device, and
/// opening an in-app preview/share sheet on tap.
class DossierAttachmentChip extends StatefulWidget {
  const DossierAttachmentChip({
    super.key,
    required this.attachment,
    required this.fileStore,
    this.onTap,
    this.onRemove,
  });

  final DossierAttachment attachment;
  final DossierFileStore fileStore;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  State<DossierAttachmentChip> createState() => _DossierAttachmentChipState();
}

class _DossierAttachmentChipState extends State<DossierAttachmentChip> {
  late Future<bool> _existsFuture;

  @override
  void initState() {
    super.initState();
    _existsFuture = widget.fileStore.exists(widget.attachment.relativePath);
  }

  @override
  void didUpdateWidget(covariant DossierAttachmentChip oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.attachment.relativePath != widget.attachment.relativePath ||
        oldWidget.fileStore != widget.fileStore) {
      _existsFuture = widget.fileStore.exists(widget.attachment.relativePath);
    }
  }

  @override
  Widget build(BuildContext context) {
    final attachment = widget.attachment;
    return FutureBuilder<bool>(
      future: _existsFuture,
      builder: (context, snapshot) {
        final isAvailable = snapshot.data ?? true;
        final accent = !isAvailable
            ? AppTheme.statusSoon
            : (attachment.isPdf
                  ? AppTheme.terracottaAccent
                  : AppTheme.forestPrimary);

        return InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap:
              widget.onTap ??
              () => showDossierAttachmentPreview(
                context,
                attachment: attachment,
                fileStore: widget.fileStore,
              ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.09),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: accent.withValues(alpha: 0.25)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  !isAvailable
                      ? Icons.warning_amber_rounded
                      : (attachment.isPdf
                            ? Icons.picture_as_pdf_outlined
                            : Icons.image_outlined),
                  size: 15,
                  color: accent,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${attachment.fileName} (${attachment.formattedSize})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: accent,
                        ),
                      ),
                      if (!isAvailable)
                        const Text(
                          'Bestand niet lokaal op dit apparaat',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (widget.onRemove != null) ...[
                  const SizedBox(width: 4),
                  GestureDetector(
                    onTap: widget.onRemove,
                    child: Icon(Icons.close_rounded, size: 15, color: accent),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Opens an in-app preview (zoomable image dialog or PDF preview/share view)
/// for [attachment], handling missing local files gracefully.
Future<void> showDossierAttachmentPreview(
  BuildContext context, {
  required DossierAttachment attachment,
  required DossierFileStore fileStore,
}) async {
  final Uint8List? bytes = await fileStore.readBytes(attachment.relativePath);
  if (!context.mounted) return;

  if (bytes == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Bestand niet lokaal op dit apparaat.'),
      ),
    );
    return;
  }

  if (attachment.isPdf) {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(attachment.fileName)),
          body: PdfPreview(
            build: (_) async => bytes,
            pdfFileName: attachment.fileName,
            allowPrinting: true,
            allowSharing: true,
            canChangeOrientation: false,
            canChangePageFormat: false,
            canDebug: false,
          ),
        ),
      ),
    );
    return;
  }

  await showDialog<void>(
    context: context,
    builder: (dialogContext) => Dialog(
      insetPadding: const EdgeInsets.all(16),
      backgroundColor: AppTheme.cardSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    attachment.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Delen',
                  icon: const Icon(Icons.share_outlined, size: 20),
                  onPressed: () async {
                    final file = XFile.fromData(
                      bytes,
                      mimeType: attachment.mimeType,
                      name: attachment.fileName,
                    );
                    await SharePlus.instance.share(
                      ShareParams(
                        files: [file],
                        fileNameOverrides: [attachment.fileName],
                      ),
                    );
                  },
                ),
                IconButton(
                  tooltip: 'Sluiten',
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: () => Navigator.of(dialogContext).pop(),
                ),
              ],
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(dialogContext).size.height * 0.65,
            ),
            child: InteractiveViewer(
              minScale: 0.5,
              maxScale: 4.0,
              child: Image.memory(bytes, fit: BoxFit.contain),
            ),
          ),
          const SizedBox(height: 12),
        ],
      ),
    ),
  );
}

/// Reusable photo/PDF attachment picker section for [AddDossierSheet] and
/// [TaskDetailSheet].
class DossierAttachmentPickerSection extends StatefulWidget {
  const DossierAttachmentPickerSection({
    super.key,
    required this.docId,
    required this.fileStore,
    required this.attachments,
    required this.onChanged,
  });

  final String docId;
  final DossierFileStore fileStore;
  final List<DossierAttachment> attachments;
  final ValueChanged<List<DossierAttachment>> onChanged;

  @override
  State<DossierAttachmentPickerSection> createState() =>
      _DossierAttachmentPickerSectionState();
}

class _DossierAttachmentPickerSectionState
    extends State<DossierAttachmentPickerSection> {
  bool _isPicking = false;
  String? _errorMessage;

  Future<void> _pick(Future<DossierAttachment?> Function() action) async {
    if (_isPicking) return;
    setState(() {
      _isPicking = true;
      _errorMessage = null;
    });
    try {
      final added = await action();
      if (added != null && mounted) {
        widget.onChanged([...widget.attachments, added]);
      }
    } on DossierFileStoreException catch (e) {
      if (mounted) {
        setState(() => _errorMessage = e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _errorMessage = 'Kan bijlage niet toevoegen. Probeer opnieuw.',
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isPicking = false);
      }
    }
  }

  Future<void> _remove(DossierAttachment att) async {
    try {
      await widget.fileStore.deleteAttachment(att);
    } catch (_) {
      // Ignore cleanup failures for already-missing files.
    }
    if (mounted) {
      widget.onChanged(
        widget.attachments.where((item) => item.id != att.id).toList(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Bijlagen (foto of PDF)',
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
          children: [
            OutlinedButton.icon(
              onPressed: _isPicking
                  ? null
                  : () => _pick(
                      () => widget.fileStore.pickAndSaveImage(
                        docId: widget.docId,
                        source: ImageSource.camera,
                      ),
                    ),
              icon: const Icon(Icons.photo_camera_outlined, size: 17),
              label: const Text('Camera'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ),
            OutlinedButton.icon(
              onPressed: _isPicking
                  ? null
                  : () => _pick(
                      () => widget.fileStore.pickAndSaveImage(
                        docId: widget.docId,
                        source: ImageSource.gallery,
                      ),
                    ),
              icon: const Icon(Icons.photo_library_outlined, size: 17),
              label: const Text('Galerij'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ),
            OutlinedButton.icon(
              onPressed: _isPicking
                  ? null
                  : () => _pick(
                      () => widget.fileStore.pickAndSaveDocumentFile(
                        docId: widget.docId,
                      ),
                    ),
              icon: const Icon(Icons.attach_file_rounded, size: 17),
              label: const Text('PDF / bestand'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                visualDensity: VisualDensity.compact,
              ),
            ),
          ],
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 6),
          Text(
            _errorMessage!,
            style: const TextStyle(
              fontSize: 12,
              color: AppTheme.statusOverdue,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        if (widget.attachments.isNotEmpty) ...[
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: widget.attachments
                .map(
                  (att) => DossierAttachmentChip(
                    attachment: att,
                    fileStore: widget.fileStore,
                    onRemove: () => _remove(att),
                  ),
                )
                .toList(),
          ),
        ],
      ],
    );
  }
}
