import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

class LocalPhotoStoreException implements Exception {
  const LocalPhotoStoreException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Manages local defect photo files under `<appDocumentsDir>/defect_photos/<defectId>/`.
class LocalPhotoStore {
  LocalPhotoStore({
    Future<Directory> Function()? baseDirectoryProvider,
    ImagePicker? picker,
  }) : _baseDirectoryProvider =
           baseDirectoryProvider ?? getApplicationDocumentsDirectory,
       _picker = picker ?? ImagePicker();

  static const String rootFolderName = 'defect_photos';
  static int _sequence = 0;

  final Future<Directory> Function() _baseDirectoryProvider;
  final ImagePicker _picker;

  bool get isSupported => !kIsWeb;

  Future<Directory> _baseDir() async {
    if (!isSupported) {
      throw const LocalPhotoStoreException(
        'Lokale foto-opslag is alleen beschikbaar op iOS en Android.',
      );
    }
    return _baseDirectoryProvider();
  }

  String _sanitizeSegment(String input) {
    final sanitized = input.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_');
    return sanitized.isEmpty ? 'defect' : sanitized;
  }

  String _normalizeExtension(String raw) {
    final cleaned = raw.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toLowerCase();
    if (cleaned == 'png' || cleaned == 'jpeg' || cleaned == 'webp') {
      return cleaned;
    }
    return 'jpg';
  }

  String _extensionFromPath(String path) {
    final dot = path.lastIndexOf('.');
    if (dot < 0 || dot == path.length - 1) return 'jpg';
    return _normalizeExtension(path.substring(dot + 1));
  }

  /// Picks an image from [source], compresses it (maxWidth 1600, quality 82),
  /// saves it under `<appDocumentsDir>/defect_photos/<defectId>/`, and returns
  /// the relative storage path. Returns `null` if the user cancels picking.
  Future<String?> pickAndSavePhoto({
    required String defectId,
    required ImageSource source,
  }) async {
    if (!isSupported) {
      throw const LocalPhotoStoreException(
        'Foto\'s toevoegen werkt alleen op een mobiel apparaat (iOS of Android).',
      );
    }
    final XFile? picked = await _picker.pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 82,
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    final ext = _extensionFromPath(picked.name.isNotEmpty ? picked.name : picked.path);
    return savePhotoBytes(defectId: defectId, bytes: bytes, extension: ext);
  }

  /// Saves an existing local [sourceFile] into the defect's photo directory
  /// and returns its relative path (`defect_photos/<defectId>/<file>`).
  Future<String> savePhotoFile({
    required String defectId,
    required File sourceFile,
  }) async {
    final bytes = await sourceFile.readAsBytes();
    final ext = _extensionFromPath(sourceFile.path);
    return savePhotoBytes(defectId: defectId, bytes: bytes, extension: ext);
  }

  /// Saves raw image [bytes] into `<appDocumentsDir>/defect_photos/<defectId>/`
  /// and returns its relative path (`defect_photos/<defectId>/<file>`).
  Future<String> savePhotoBytes({
    required String defectId,
    required Uint8List bytes,
    String extension = 'jpg',
  }) async {
    final base = await _baseDir();
    final safeId = _sanitizeSegment(defectId);
    final ext = _normalizeExtension(extension);
    final defectDir = Directory(
      '${base.path}${Platform.pathSeparator}$rootFolderName${Platform.pathSeparator}$safeId',
    );
    if (!await defectDir.exists()) {
      await defectDir.create(recursive: true);
    }

    _sequence += 1;
    final fileName =
        'photo_${DateTime.now().microsecondsSinceEpoch}_$_sequence.$ext';
    final targetFile = File(
      '${defectDir.path}${Platform.pathSeparator}$fileName',
    );
    await targetFile.writeAsBytes(bytes, flush: true);

    return '$rootFolderName/$safeId/$fileName';
  }

  /// Resolves a stored relative path to a local [File]. Returns `null` on web
  /// or if [relativePath] is invalid / escapes the storage directory.
  Future<File?> resolveFile(String relativePath) async {
    if (!isSupported) return null;
    final normalized = relativePath.trim().replaceAll('\\', '/');
    if (normalized.isEmpty ||
        normalized.startsWith('/') ||
        normalized.contains('..')) {
      return null;
    }

    final base = await _baseDir();
    final segments = normalized.split('/').where((s) => s.isNotEmpty).toList();
    if (segments.isEmpty) return null;

    final fullPath = [base.path, ...segments].join(Platform.pathSeparator);
    return File(fullPath);
  }

  Future<String?> resolveAbsolutePath(String relativePath) async {
    final file = await resolveFile(relativePath);
    return file?.path;
  }

  Future<Uint8List?> readPhotoBytes(String relativePath) async {
    final file = await resolveFile(relativePath);
    if (file == null || !await file.exists()) return null;
    return file.readAsBytes();
  }

  /// Deletes a single stored photo file and removes its parent folder if empty.
  Future<void> deletePhoto(String relativePath) async {
    if (!isSupported) return;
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

  /// Deletes all photos associated with [defectId] and any explicit [relativePaths].
  Future<void> deletePhotosForDefect(
    String defectId, {
    Iterable<String> relativePaths = const [],
  }) async {
    if (!isSupported) return;
    for (final path in relativePaths) {
      await deletePhoto(path);
    }
    final base = await _baseDir();
    final safeId = _sanitizeSegment(defectId);
    final defectDir = Directory(
      '${base.path}${Platform.pathSeparator}$rootFolderName${Platform.pathSeparator}$safeId',
    );
    if (await defectDir.exists()) {
      await defectDir.delete(recursive: true);
    }
  }
}
