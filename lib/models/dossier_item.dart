import 'package:material_ui/material_ui.dart';

enum DossierDocumentType {
  warranty('Garantiebewijs', Icons.verified_outlined),
  maintenanceReport('Onderhoudsrapport', Icons.assignment_turned_in_outlined),
  invoice('Factuur', Icons.receipt_long_outlined),
  manual('Handleiding', Icons.menu_book_outlined),
  delivery('Opleverdocument', Icons.home_outlined);

  const DossierDocumentType(this.label, this.icon);
  final String label;
  final IconData icon;
}

class DossierAttachment {
  const DossierAttachment({
    required this.id,
    required this.fileName,
    required this.mimeType,
    required this.relativePath,
    required this.sizeBytes,
    required this.addedAt,
  });

  final String id;
  final String fileName;
  final String mimeType;
  final String relativePath;
  final int sizeBytes;
  final DateTime addedAt;

  bool get isPdf =>
      mimeType.toLowerCase() == 'application/pdf' ||
      fileName.toLowerCase().endsWith('.pdf');

  bool get isImage => mimeType.toLowerCase().startsWith('image/');

  String get formattedSize {
    if (sizeBytes < 1024) {
      return '$sizeBytes B';
    }
    if (sizeBytes < 1024 * 1024) {
      return '${(sizeBytes / 1024).round()} KB';
    }
    final mb = (sizeBytes / (1024 * 1024)).toStringAsFixed(1).replaceAll('.', ',');
    return '$mb MB';
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'fileName': fileName,
        'mimeType': mimeType,
        'relativePath': relativePath,
        'sizeBytes': sizeBytes,
        'addedAt': addedAt.toIso8601String(),
      };

  factory DossierAttachment.fromJson(Map<String, dynamic> json) {
    return DossierAttachment(
      id: json['id'] as String,
      fileName: json['fileName'] as String,
      mimeType: json['mimeType'] as String? ?? 'application/octet-stream',
      relativePath: json['relativePath'] as String,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      addedAt:
          DateTime.tryParse(json['addedAt'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

const Object _dossierDocumentSentinel = Object();

class DossierDocument {
  const DossierDocument({
    required this.id,
    required this.title,
    required this.type,
    required this.categoryName,
    required this.date,
    this.provider,
    this.referenceNumber,
    this.notes,
    this.linkedTaskId,
    this.warrantyUntil,
    this.attachments = const [],
  });

  final String id;
  final String title;
  final DossierDocumentType type;
  final String categoryName;
  final DateTime date;
  final String? provider;
  final String? referenceNumber;
  final String? notes;
  final String? linkedTaskId;
  final DateTime? warrantyUntil;
  final List<DossierAttachment> attachments;

  DossierDocument copyWith({
    String? title,
    DossierDocumentType? type,
    String? categoryName,
    DateTime? date,
    Object? provider = _dossierDocumentSentinel,
    Object? referenceNumber = _dossierDocumentSentinel,
    Object? notes = _dossierDocumentSentinel,
    Object? linkedTaskId = _dossierDocumentSentinel,
    Object? warrantyUntil = _dossierDocumentSentinel,
    List<DossierAttachment>? attachments,
  }) {
    return DossierDocument(
      id: id,
      title: title ?? this.title,
      type: type ?? this.type,
      categoryName: categoryName ?? this.categoryName,
      date: date ?? this.date,
      provider: identical(provider, _dossierDocumentSentinel)
          ? this.provider
          : provider as String?,
      referenceNumber: identical(referenceNumber, _dossierDocumentSentinel)
          ? this.referenceNumber
          : referenceNumber as String?,
      notes: identical(notes, _dossierDocumentSentinel)
          ? this.notes
          : notes as String?,
      linkedTaskId: identical(linkedTaskId, _dossierDocumentSentinel)
          ? this.linkedTaskId
          : linkedTaskId as String?,
      warrantyUntil: identical(warrantyUntil, _dossierDocumentSentinel)
          ? this.warrantyUntil
          : warrantyUntil as DateTime?,
      attachments: attachments ?? this.attachments,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'type': type.name,
        'categoryName': categoryName,
        'date': date.toIso8601String(),
        'provider': provider,
        'referenceNumber': referenceNumber,
        'notes': notes,
        'linkedTaskId': linkedTaskId,
        'warrantyUntil': warrantyUntil?.toIso8601String(),
        'attachments': attachments.map((e) => e.toJson()).toList(),
      };

  factory DossierDocument.fromJson(Map<String, dynamic> json) {
    return DossierDocument(
      id: json['id'] as String,
      title: json['title'] as String,
      type: DossierDocumentType.values.firstWhere(
        (e) => e.name == json['type'],
        orElse: () => DossierDocumentType.manual,
      ),
      categoryName: json['categoryName'] as String? ?? 'Algemeen',
      date: DateTime.parse(json['date'] as String),
      provider: json['provider'] as String?,
      referenceNumber: json['referenceNumber'] as String?,
      notes: json['notes'] as String?,
      linkedTaskId: json['linkedTaskId'] as String?,
      warrantyUntil: json['warrantyUntil'] != null
          ? DateTime.tryParse(json['warrantyUntil'] as String)
          : null,
      attachments: ((json['attachments'] as List<dynamic>?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(DossierAttachment.fromJson)
          .toList(),
    );
  }
}

const Object _installationSentinel = Object();

/// Parses an external HTTP(S) URL and rejects non-HTTP(S) schemes or empty hosts.
Uri? parseValidHttpUrl(String? raw) {
  if (raw == null) return null;
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return null;
  final uri = Uri.tryParse(trimmed);
  if (uri == null) return null;
  final scheme = uri.scheme.toLowerCase();
  if (scheme != 'https' && scheme != 'http') return null;
  if (!uri.hasAuthority || uri.host.trim().isEmpty) return null;
  return uri;
}

bool isValidReorderUrl(String? raw) => parseValidHttpUrl(raw) != null;

/// Form validator for optional installation reorder URLs.
String? validateReorderUrlInput(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  if (!isValidReorderUrl(raw)) {
    return 'Voer een geldige https:// link in';
  }
  return null;
}

class HomeInstallation {
  const HomeInstallation({
    required this.id,
    required this.name,
    required this.categoryName,
    required this.brandModel,
    required this.installerName,
    required this.installerPhone,
    this.installerEmail,
    this.consumableSpec,
    this.reorderUrl,
    this.serialNumber,
    this.warrantyYears,
    this.notes,
  });

  final String id;
  final String name;
  final String categoryName;
  final String brandModel;
  final String installerName;
  final String installerPhone;
  final String? installerEmail;
  final String? consumableSpec;
  final String? reorderUrl;
  final String? serialNumber;
  final int? warrantyYears;
  final String? notes;

  bool get hasInstallerPhone => installerPhone.trim().isNotEmpty;
  bool get hasInstallerEmail =>
      installerEmail != null && installerEmail!.trim().isNotEmpty;
  bool get hasValidReorderUrl => isValidReorderUrl(reorderUrl);

  HomeInstallation copyWith({
    String? brandModel,
    String? installerName,
    String? installerPhone,
    Object? installerEmail = _installationSentinel,
    Object? consumableSpec = _installationSentinel,
    Object? reorderUrl = _installationSentinel,
    Object? serialNumber = _installationSentinel,
    Object? warrantyYears = _installationSentinel,
    Object? notes = _installationSentinel,
  }) {
    return HomeInstallation(
      id: id,
      name: name,
      categoryName: categoryName,
      brandModel: brandModel ?? this.brandModel,
      installerName: installerName ?? this.installerName,
      installerPhone: installerPhone ?? this.installerPhone,
      installerEmail: identical(installerEmail, _installationSentinel)
          ? this.installerEmail
          : installerEmail as String?,
      consumableSpec: identical(consumableSpec, _installationSentinel)
          ? this.consumableSpec
          : consumableSpec as String?,
      reorderUrl: identical(reorderUrl, _installationSentinel)
          ? this.reorderUrl
          : reorderUrl as String?,
      serialNumber: identical(serialNumber, _installationSentinel)
          ? this.serialNumber
          : serialNumber as String?,
      warrantyYears: identical(warrantyYears, _installationSentinel)
          ? this.warrantyYears
          : warrantyYears as int?,
      notes: identical(notes, _installationSentinel)
          ? this.notes
          : notes as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'categoryName': categoryName,
        'brandModel': brandModel,
        'installerName': installerName,
        'installerPhone': installerPhone,
        'installerEmail': installerEmail,
        'consumableSpec': consumableSpec,
        'reorderUrl': reorderUrl,
        'serialNumber': serialNumber,
        'warrantyYears': warrantyYears,
        'notes': notes,
      };

  factory HomeInstallation.fromJson(Map<String, dynamic> json) {
    return HomeInstallation(
      id: json['id'] as String,
      name: json['name'] as String,
      categoryName: json['categoryName'] as String? ?? 'Algemeen',
      brandModel: json['brandModel'] as String? ?? '',
      installerName: json['installerName'] as String? ?? '',
      installerPhone: json['installerPhone'] as String? ?? '',
      installerEmail: json['installerEmail'] as String?,
      consumableSpec: json['consumableSpec'] as String?,
      reorderUrl: json['reorderUrl'] as String?,
      serialNumber: json['serialNumber'] as String?,
      warrantyYears: json['warrantyYears'] as int?,
      notes: json['notes'] as String?,
    );
  }
}
