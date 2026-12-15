import 'package:material_ui/material_ui.dart';

enum MaterialKind {
  flooring('Vloer', Icons.layers_outlined),
  wallTile('Wandtegels', Icons.grid_view_outlined),
  floorTile('Vloertegels', Icons.apps_outlined),
  groutSealant('Kit & Voeg', Icons.water_drop_outlined),
  trim('Plinten & Afwerking', Icons.straighten_outlined),
  windowCovering('Raamdecoratie', Icons.blinds_outlined),
  other('Overig', Icons.category_outlined);

  const MaterialKind(this.label, this.icon);

  final String label;
  final IconData icon;
}

const Map<String, IconData> passportRoomIcons = {
  'weekend': Icons.weekend_outlined,
  'kitchen': Icons.kitchen_outlined,
  'stairs': Icons.stairs_outlined,
  'bathtub': Icons.bathtub_outlined,
  'bed': Icons.bed_outlined,
  'roofing': Icons.roofing_outlined,
  'home_work': Icons.home_work_outlined,
  'garage': Icons.garage_outlined,
  'yard': Icons.yard_outlined,
  'wc': Icons.wc_outlined,
  'meeting_room': Icons.meeting_room_outlined,
};

IconData roomIconForName(String iconName) {
  return passportRoomIcons[iconName] ?? Icons.meeting_room_outlined;
}

/// Parses `#RRGGBB`, `RRGGBB`, `#AARRGGBB`, or `0xAARRGGBB` into an ARGB int.
/// Returns `null` when [input] is not a valid hex color string.
int? parseHexColor(String input) {
  var cleaned = input.trim().toUpperCase();
  if (cleaned.startsWith('#')) {
    cleaned = cleaned.substring(1);
  } else if (cleaned.startsWith('0X')) {
    cleaned = cleaned.substring(2);
  }
  if (cleaned.length == 6 && RegExp(r'^[0-9A-F]{6}$').hasMatch(cleaned)) {
    return int.tryParse('FF$cleaned', radix: 16);
  }
  if (cleaned.length == 8 && RegExp(r'^[0-9A-F]{8}$').hasMatch(cleaned)) {
    return int.tryParse(cleaned, radix: 16);
  }
  return null;
}

String formatHexColor(int argb) {
  final rgb = argb & 0x00FFFFFF;
  return '#${rgb.toRadixString(16).toUpperCase().padLeft(6, '0')}';
}

const Object _sentinel = Object();

class PaintColorSpec {
  const PaintColorSpec({
    required this.id,
    required this.surface,
    required this.brand,
    this.productLine = '',
    required this.colorCode,
    this.colorName = '',
    this.finish = 'Mat',
    required this.swatchHex,
    this.notes,
  });

  final String id;
  final String surface;
  final String brand;
  final String productLine;
  final String colorCode;
  final String colorName;
  final String finish;
  final int swatchHex;
  final String? notes;

  Color get swatchColor => Color(swatchHex);

  String get formattedHex => formatHexColor(swatchHex);

  PaintColorSpec copyWith({
    String? id,
    String? surface,
    String? brand,
    String? productLine,
    String? colorCode,
    String? colorName,
    String? finish,
    int? swatchHex,
    Object? notes = _sentinel,
  }) {
    return PaintColorSpec(
      id: id ?? this.id,
      surface: surface ?? this.surface,
      brand: brand ?? this.brand,
      productLine: productLine ?? this.productLine,
      colorCode: colorCode ?? this.colorCode,
      colorName: colorName ?? this.colorName,
      finish: finish ?? this.finish,
      swatchHex: swatchHex ?? this.swatchHex,
      notes: identical(notes, _sentinel) ? this.notes : notes as String?,
    );
  }

  bool matchesQuery(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    final compactQuery = normalized.replaceAll(' ', '');
    final fields = [
      surface,
      brand,
      productLine,
      colorCode,
      colorName,
      finish,
      formattedHex,
      notes ?? '',
    ];
    for (final field in fields) {
      final lower = field.toLowerCase();
      if (lower.contains(normalized) ||
          lower.replaceAll(' ', '').contains(compactQuery)) {
        return true;
      }
    }
    return false;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'surface': surface,
    'brand': brand,
    'productLine': productLine,
    'colorCode': colorCode,
    'colorName': colorName,
    'finish': finish,
    'swatchHex': swatchHex,
    'notes': notes,
  };

  factory PaintColorSpec.fromJson(Map<String, dynamic> json) {
    final rawHex = json['swatchHex'];
    int parsedHex = 0xFFF4F2EA;
    if (rawHex is int) {
      parsedHex = rawHex;
    } else if (rawHex is String) {
      parsedHex = parseHexColor(rawHex) ?? 0xFFF4F2EA;
    }

    return PaintColorSpec(
      id: json['id'] as String,
      surface: json['surface'] as String? ?? 'Wanden',
      brand: json['brand'] as String? ?? '',
      productLine: json['productLine'] as String? ?? '',
      colorCode: json['colorCode'] as String? ?? '',
      colorName: json['colorName'] as String? ?? '',
      finish: json['finish'] as String? ?? 'Mat',
      swatchHex: parsedHex,
      notes: json['notes'] as String?,
    );
  }
}

class MaterialSpec {
  const MaterialSpec({
    required this.id,
    required this.kind,
    required this.title,
    this.brandModel = '',
    this.colorOrArticleCode = '',
    this.supplier = '',
    this.notes,
  });

  final String id;
  final MaterialKind kind;
  final String title;
  final String brandModel;
  final String colorOrArticleCode;
  final String supplier;
  final String? notes;

  MaterialSpec copyWith({
    String? id,
    MaterialKind? kind,
    String? title,
    String? brandModel,
    String? colorOrArticleCode,
    String? supplier,
    Object? notes = _sentinel,
  }) {
    return MaterialSpec(
      id: id ?? this.id,
      kind: kind ?? this.kind,
      title: title ?? this.title,
      brandModel: brandModel ?? this.brandModel,
      colorOrArticleCode: colorOrArticleCode ?? this.colorOrArticleCode,
      supplier: supplier ?? this.supplier,
      notes: identical(notes, _sentinel) ? this.notes : notes as String?,
    );
  }

  bool matchesQuery(String query) {
    final normalized = query.trim().toLowerCase();
    if (normalized.isEmpty) return true;
    final compactQuery = normalized.replaceAll(' ', '');
    final fields = [
      kind.label,
      title,
      brandModel,
      colorOrArticleCode,
      supplier,
      notes ?? '',
    ];
    for (final field in fields) {
      final lower = field.toLowerCase();
      if (lower.contains(normalized) ||
          lower.replaceAll(' ', '').contains(compactQuery)) {
        return true;
      }
    }
    return false;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'title': title,
    'brandModel': brandModel,
    'colorOrArticleCode': colorOrArticleCode,
    'supplier': supplier,
    'notes': notes,
  };

  factory MaterialSpec.fromJson(Map<String, dynamic> json) {
    return MaterialSpec(
      id: json['id'] as String,
      kind: MaterialKind.values.firstWhere(
        (e) => e.name == json['kind'],
        orElse: () => MaterialKind.other,
      ),
      title: json['title'] as String? ?? '',
      brandModel: json['brandModel'] as String? ?? '',
      colorOrArticleCode: json['colorOrArticleCode'] as String? ?? '',
      supplier: json['supplier'] as String? ?? '',
      notes: json['notes'] as String?,
    );
  }
}

class HomeRoom {
  const HomeRoom({
    required this.id,
    required this.name,
    this.iconName = 'meeting_room',
    this.paints = const [],
    this.materials = const [],
  });

  final String id;
  final String name;
  final String iconName;
  final List<PaintColorSpec> paints;
  final List<MaterialSpec> materials;

  IconData get icon => roomIconForName(iconName);

  int get itemCount => paints.length + materials.length;

  HomeRoom copyWith({
    String? id,
    String? name,
    String? iconName,
    List<PaintColorSpec>? paints,
    List<MaterialSpec>? materials,
  }) {
    return HomeRoom(
      id: id ?? this.id,
      name: name ?? this.name,
      iconName: iconName ?? this.iconName,
      paints: paints ?? this.paints,
      materials: materials ?? this.materials,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'iconName': iconName,
    'paints': paints.map((e) => e.toJson()).toList(),
    'materials': materials.map((e) => e.toJson()).toList(),
  };

  factory HomeRoom.fromJson(Map<String, dynamic> json) {
    return HomeRoom(
      id: json['id'] as String,
      name: json['name'] as String? ?? 'Kamer',
      iconName: json['iconName'] as String? ?? 'meeting_room',
      paints: ((json['paints'] as List<dynamic>?) ?? const [])
          .map((e) => PaintColorSpec.fromJson(e as Map<String, dynamic>))
          .toList(),
      materials: ((json['materials'] as List<dynamic>?) ?? const [])
          .map((e) => MaterialSpec.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
