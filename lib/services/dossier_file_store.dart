import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

import '../models/dossier_item.dart';

class DossierFileStoreException implements Exception {
  const DossierFileStoreException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Manages local photo and PDF attachments under
/// `<appDocumentsDir>/dossier_attachments/<docId>/<id>_<sanitizedName>`.
class DossierFileStore {
  DossierFileStore({
    Future<Directory> Function()? baseDirectoryProvider,
    ImagePicker? imagePicker,
    DateTime Function()? clock,
  }) : _baseDirectoryProvider =
           baseDirectoryProvider ?? getApplicationDocumentsDirectory,
       _imagePicker = imagePicker ?? ImagePicker(),
       _clock = clock ?? DateTime.now;

  static const String rootFolderName = 'dossier_attachments';
  static const int maxFileSizeBytes = 15 * 1024 * 1024; // 15 MB
  static const List<String> allowedExtensions = ['pdf', 'jpg', 'jpeg', 'png'];
  static int _sequence = 0;

  final Future<Directory> Function() _baseDirectoryProvider;
  final ImagePicker _imagePicker;
  final DateTime Function() _clock;
  final Map<String, Uint8List> _webMemoryFiles = <String, Uint8List>{};

  bool get isLocalDiskSupported => !kIsWeb;

  String _sanitizeSegment(String input, {String fallback = 'doc'}) {
    final cleaned = input.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return cleaned.isEmpty ? fallback : cleaned;
  }

  String _sanitizeFileName(String rawName) {
    final trimmed = rawName.trim();
    final baseName = trimmed.split(RegExp(r'[/\\]')).last;
    final sanitized = baseName.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    if (sanitized.isEmpty || sanitized == '.' || sanitized == '..') {
      return 'bijlage.bin';
    }
    return sanitized;
  }

  String inferMimeType(String fileName) {
    final lower = fileName.toLowerCase();
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    return 'application/octet-stream';
  }

  bool isAllowedFileName(String fileName) {
    final dot = fileName.lastIndexOf('.');
    if (dot < 0 || dot == fileName.length - 1) return false;
    final ext = fileName.substring(dot + 1).toLowerCase();
    return allowedExtensions.contains(ext);
  }

  void _validateSize(int sizeBytes) {
    if (sizeBytes > maxFileSizeBytes) {
      throw const DossierFileStoreException(
        'Bestand is te groot (maximaal 15 MB per bijlage).',
      );
    }
  }

  /// Picks a photo from camera or photo gallery and saves a local copy.
  /// Returns `null` if the user cancels.
  Future<DossierAttachment?> pickAndSaveImage({
    required String docId,
    required ImageSource source,
  }) async {
    final XFile? picked = await _imagePicker.pickImage(
      source: source,
      maxWidth: 2000,
      imageQuality: 85,
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    final rawName = picked.name.isNotEmpty
        ? picked.name
        : picked.path.split(RegExp(r'[/\\]')).last;
    final fileName = rawName.contains('.') ? rawName : '$rawName.jpg';
    return saveBytes(
      docId: docId,
      bytes: bytes,
      fileName: fileName,
      mimeType: inferMimeType(fileName),
    );
  }

  /// Picks a PDF or image file from device storage and saves a local copy.
  /// Returns `null` if the user cancels.
  Future<DossierAttachment?> pickAndSaveDocumentFile({
    required String docId,
  }) async {
    final PlatformFile? picked = await FilePicker.pickFile(
      dialogTitle: 'Selecteer bijlage (PDF of foto)',
      type: FileType.custom,
      allowedExtensions: allowedExtensions,
    );
    if (picked == null) return null;

    final fileName = picked.name;
    if (!isAllowedFileName(fileName)) {
      throw const DossierFileStoreException(
        'Alleen PDF-, JPG- en PNG-bestanden worden ondersteund.',
      );
    }

    final knownSize = await picked.length();
    if (knownSize != null) {
      _validateSize(knownSize);
    }

    final localPath = picked.path;
    if (!kIsWeb && localPath != null && localPath.isNotEmpty) {
      return saveFile(
        docId: docId,
        sourceFile: File(localPath),
        originalFileName: fileName,
      );
    }

    final bytes = await picked.readAsBytes();
    return saveBytes(
      docId: docId,
      bytes: bytes,
      fileName: fileName,
      mimeType: inferMimeType(fileName),
    );
  }

  /// Copies an existing local [sourceFile] into app-managed dossier storage.
  Future<DossierAttachment> saveFile({
    required String docId,
    required File sourceFile,
    String? originalFileName,
    String? mimeType,
  }) async {
    if (!await sourceFile.exists()) {
      throw const DossierFileStoreException(
        'Het geselecteerde bestand kon niet worden gelezen.',
      );
    }
    final size = await sourceFile.length();
    _validateSize(size);

    final fileName = (originalFileName != null &&
            originalFileName.trim().isNotEmpty)
        ? originalFileName.trim()
        : sourceFile.path.split(RegExp(r'[/\\]')).last;
    final bytes = await sourceFile.readAsBytes();
    return saveBytes(
      docId: docId,
      bytes: bytes,
      fileName: fileName,
      mimeType: mimeType ?? inferMimeType(fileName),
    );
  }

  /// Persists raw [bytes] into `<appDocumentsDir>/dossier_attachments/<docId>/`
  /// (or in-memory fallback on Flutter Web) and returns attachment metadata.
  Future<DossierAttachment> saveBytes({
    required String docId,
    required Uint8List bytes,
    required String fileName,
    String? mimeType,
  }) async {
    _validateSize(bytes.length);

    final now = _clock();
    _sequence += 1;
    final attachmentId = 'att_${now.microsecondsSinceEpoch}_$_sequence';
    final safeDocId = _sanitizeSegment(docId);
    final sanitizedName = _sanitizeFileName(fileName);
    final storedName = '${attachmentId}_$sanitizedName';
    final relativePath = '$rootFolderName/$safeDocId/$storedName';

    if (kIsWeb) {
      _webMemoryFiles[relativePath] = Uint8List.fromList(bytes);
    } else {
      final base = await _baseDirectoryProvider();
      final docDir = Directory(
        '${base.path}${Platform.pathSeparator}$rootFolderName${Platform.pathSeparator}$safeDocId',
      );
      if (!await docDir.exists()) {
        await docDir.create(recursive: true);
      }
      final targetFile = File(
        '${docDir.path}${Platform.pathSeparator}$storedName',
      );
      await targetFile.writeAsBytes(bytes, flush: true);
    }

    return DossierAttachment(
      id: attachmentId,
      fileName: fileName.trim().isEmpty ? sanitizedName : fileName.trim(),
      mimeType: mimeType ?? inferMimeType(sanitizedName),
      relativePath: relativePath,
      sizeBytes: bytes.length,
      addedAt: now,
    );
  }

  /// Safely resolves [relativePath] under `<appDocumentsDir>`, rejecting
  /// empty paths, absolute paths, and `..` traversal attempts.
  Future<File?> resolveFile(String relativePath) async {
    if (kIsWeb) return null;
    final normalized = relativePath.trim().replaceAll('\\', '/');
    if (normalized.isEmpty ||
        normalized.startsWith('/') ||
        normalized.contains('..')) {
      return null;
    }

    final segments = normalized.split('/').where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty || segments.first != rootFolderName) {
      return null;
    }

    final base = await _baseDirectoryProvider();
    final fullPath = [base.path, ...segments].join(Platform.pathSeparator);
    return File(fullPath);
  }

  /// Returns whether the stored attachment file is available locally.
  Future<bool> exists(String relativePath) async {
    if (kIsWeb) return _webMemoryFiles.containsKey(relativePath);
    final file = await resolveFile(relativePath);
    if (file == null) return false;
    return file.exists();
  }

  /// Reads attachment bytes or returns `null` when missing or invalid.
  Future<Uint8List?> readBytes(String relativePath) async {
    if (kIsWeb) return _webMemoryFiles[relativePath];
    final file = await resolveFile(relativePath);
    if (file == null || !await file.exists()) return null;
    return file.readAsBytes();
  }

  Future<void> deleteAttachment(DossierAttachment attachment) =>
      deleteByRelativePath(attachment.relativePath);

  Future<void> deleteByRelativePath(String relativePath) async {
    if (kIsWeb) {
      _webMemoryFiles.remove(relativePath);
      return;
    }
    final file = await resolveFile(relativePath);
    if (file == null) return;
    if (await file.exists()) {
      await file.delete();
    }
    final parent = file.parent;
    if (await parent.exists()) {
      final remaining = await parent.list().toList();
      if (remaining.isEmpty && parent.path.contains(rootFolderName)) {
        await parent.delete();
      }
    }
  }

  /// Removes all stored files and the document directory for [docId].
  Future<void> deleteAllForDocument(
    String docId, {
    Iterable<DossierAttachment> attachments = const [],
  }) async {
    for (final att in attachments) {
      await deleteByRelativePath(att.relativePath);
    }
    if (kIsWeb) {
      final prefix = '$rootFolderName/${_sanitizeSegment(docId)}/';
      _webMemoryFiles.removeWhere((key, _) => key.startsWith(prefix));
      return;
    }
    final base = await _baseDirectoryProvider();
    final safeDocId = _sanitizeSegment(docId);
    final docDir = Directory(
      '${base.path}${Platform.pathSeparator}$rootFolderName${Platform.pathSeparator}$safeDocId',
    );
    if (await docDir.exists()) {
      await docDir.delete(recursive: true);
    }
  }
}
