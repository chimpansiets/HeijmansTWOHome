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
    );
  }
}

class HomeInstallation {
  const HomeInstallation({
    required this.id,
    required this.name,
    required this.categoryName,
    required this.brandModel,
    required this.installerName,
    required this.installerPhone,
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
  final String? serialNumber;
  final int? warrantyYears;
  final String? notes;

  HomeInstallation copyWith({
    String? brandModel,
    String? installerName,
    String? installerPhone,
    String? serialNumber,
    int? warrantyYears,
    String? notes,
  }) {
    return HomeInstallation(
      id: id,
      name: name,
      categoryName: categoryName,
      brandModel: brandModel ?? this.brandModel,
      installerName: installerName ?? this.installerName,
      installerPhone: installerPhone ?? this.installerPhone,
      serialNumber: serialNumber ?? this.serialNumber,
      warrantyYears: warrantyYears ?? this.warrantyYears,
      notes: notes ?? this.notes,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'categoryName': categoryName,
        'brandModel': brandModel,
        'installerName': installerName,
        'installerPhone': installerPhone,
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
      serialNumber: json['serialNumber'] as String?,
      warrantyYears: json['warrantyYears'] as int?,
      notes: json['notes'] as String?,
    );
  }
}
