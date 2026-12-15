import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../services/home_repository.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';

typedef BackupShareHandler = Future<ShareResult> Function(ShareParams params);
typedef BackupJsonPicker = Future<String?> Function();

/// Coordinates JSON backup export and validated restore with user confirmation.
class BackupRestoreHelper {
  const BackupRestoreHelper({
    this.shareHandler,
    this.jsonPicker,
  });

  final BackupShareHandler? shareHandler;
  final BackupJsonPicker? jsonPicker;

  Future<void> exportBackup(
    BuildContext context,
    HomeController controller,
  ) async {
    try {
      final now = DateTime.now();
      final json = controller.exportBackupJson(exportedAt: now);
      final stamp = DateFormat('yyyyMMdd').format(now);
      final fileName = 'heijmans_two_home_backup_$stamp.json';
      final bytes = Uint8List.fromList(utf8.encode(json));
      final xFile = XFile.fromData(
        bytes,
        mimeType: 'application/json',
        name: fileName,
      );

      final share = shareHandler ?? SharePlus.instance.share;
      await share(
        ShareParams(
          files: [xFile],
          fileNameOverrides: [fileName],
          subject: 'Heijmans TWO Home back-up ($stamp)',
          text:
              'JSON back-up van ${controller.profile.homeName}. Bewaar veilig om je woninggegevens later te herstellen.',
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kan back-upbestand nu niet delen.'),
          ),
        );
      }
    }
  }

  Future<String?> _defaultPickJson() async {
    final PlatformFile? picked = await FilePicker.pickFile(
      dialogTitle: 'Selecteer JSON back-upbestand',
      type: FileType.custom,
      allowedExtensions: const ['json'],
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    return utf8.decode(bytes);
  }

  /// Picks a `.json` backup, validates its schema, asks explicit confirmation,
  /// and restores local state if confirmed.
  Future<bool> importBackupWithConfirmation(
    BuildContext context,
    HomeController controller,
  ) async {
    final String? rawJson;
    try {
      rawJson = await (jsonPicker ?? _defaultPickJson)();
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Ongeldig back-upbestand: bestand kon niet worden gelezen.'),
          ),
        );
      }
      return false;
    }

    if (rawJson == null || !context.mounted) return false;

    final PersistedHomeState parsed;
    try {
      parsed = controller.validateBackupJson(rawJson);
    } on BackupValidationException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(e.message)));
      }
      return false;
    }

    final totalLogs = parsed.logsByTaskId.values.fold<int>(
      0,
      (sum, list) => sum + list.length,
    );

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Back-up herstellen?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Weet je zeker dat je de huidige gegevens op dit apparaat wilt vervangen door deze back-up?',
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.warmCanvas,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    parsed.profile.homeName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    parsed.profile.address,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.inkMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${parsed.dossierDocuments.length} documenten • $totalLogs onderhoudslogboeken',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              'Let op: JSON bevat alle gegevens en historie; PDF/foto-bijlagen blijven op dit apparaat.',
              style: TextStyle(fontSize: 12, color: AppTheme.inkMuted),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuleren'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Herstellen'),
          ),
        ],
      ),
    );

    if (confirmed != true) return false;

    await controller.restoreFromBackup(parsed);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Back-up succesvol hersteld.')),
      );
    }
    return true;
  }
}
