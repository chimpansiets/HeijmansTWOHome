import 'package:material_ui/material_ui.dart';

import '../models/house_passport.dart';

class RalColorPreset {
  const RalColorPreset({
    required this.code,
    required this.name,
    required this.hex,
  });

  final String code;
  final String name;
  final int hex;

  Color get color => Color(hex);

  String get label => '$code ($name)';
}

/// Common Dutch architectural RAL color swatches for modern new-build homes.
const List<RalColorPreset> commonDutchRalPresets = [
  RalColorPreset(code: 'RAL 9010', name: 'Zuiver wit', hex: 0xFFF4F2EA),
  RalColorPreset(code: 'RAL 9016', name: 'Verkeerswit', hex: 0xFFF6F7F5),
  RalColorPreset(code: 'RAL 9001', name: 'Crèmewit', hex: 0xFFF0E9D8),
  RalColorPreset(code: 'RAL 9003', name: 'Signaalwit', hex: 0xFFF3F4F0),
  RalColorPreset(code: 'RAL 1013', name: 'Parelwit', hex: 0xFFE6DFCE),
  RalColorPreset(code: 'RAL 1015', name: 'Licht ivoor', hex: 0xFFE6D6B8),
  RalColorPreset(code: 'RAL 7047', name: 'Telegrijs 4', hex: 0xFFD0D0CE),
  RalColorPreset(code: 'RAL 7035', name: 'Lichtgrijs', hex: 0xFFD0D4D0),
  RalColorPreset(code: 'RAL 7044', name: 'Zijdegrijs', hex: 0xFFBDBBB1),
  RalColorPreset(code: 'RAL 7030', name: 'Steengrijs', hex: 0xFF939388),
  RalColorPreset(code: 'RAL 7039', name: 'Kwartsgrijs', hex: 0xFF6B695F),
  RalColorPreset(code: 'RAL 7012', name: 'Bazaltgrijs', hex: 0xFF575D5E),
  RalColorPreset(code: 'RAL 7022', name: 'Ombergrijs', hex: 0xFF4B4D4B),
  RalColorPreset(code: 'RAL 7016', name: 'Antracietgrijs', hex: 0xFF383E42),
  RalColorPreset(code: 'RAL 7021', name: 'Zwartgrijs', hex: 0xFF2F3234),
  RalColorPreset(code: 'RAL 9011', name: 'Grafietzwart', hex: 0xFF27292B),
  RalColorPreset(code: 'RAL 9005', name: 'Gitzwart', hex: 0xFF141517),
  RalColorPreset(code: 'RAL 6011', name: 'Resedagroen', hex: 0xFF6C7C59),
  RalColorPreset(code: 'RAL 6009', name: 'Dennengroen', hex: 0xFF27352A),
  RalColorPreset(code: 'RAL 5011', name: 'Staalblauw', hex: 0xFF1D2939),
  RalColorPreset(code: 'RAL 8019', name: 'Grijsbruin', hex: 0xFF3E3632),
];

const List<String> defaultPaintSurfaces = [
  'Wanden',
  'Plafond',
  'Kozijnen',
  'Deuren',
  'Buitenhoutwerk',
  'Trap',
];

const List<String> defaultPaintFinishes = [
  'Mat',
  'Extra mat',
  'Zijdeglans',
  'Hoogglans',
  'Schrobvast mat',
];

/// Looks up a built-in RAL preset from inputs such as `RAL 9010`, `ral9010`,
/// `9010`, or `RAL 9010 (Zuiver wit)`.
RalColorPreset? findRalPresetByCode(String input) {
  final trimmed = input.trim().toUpperCase();
  if (trimmed.isEmpty) return null;

  final ralMatch = RegExp(r'RAL\s*(\d{4})').firstMatch(trimmed);
  String? normalizedCode;
  if (ralMatch != null) {
    normalizedCode = 'RAL ${ralMatch.group(1)}';
  } else if (RegExp(r'^\d{4}$').hasMatch(trimmed)) {
    normalizedCode = 'RAL $trimmed';
  }

  if (normalizedCode != null) {
    for (final preset in commonDutchRalPresets) {
      if (preset.code == normalizedCode) return preset;
    }
  }

  for (final preset in commonDutchRalPresets) {
    if (preset.name.toUpperCase() == trimmed) return preset;
  }
  return null;
}

List<HomeRoom> createDefaultPassportRooms() => const [
  HomeRoom(id: 'room_woonkamer', name: 'Woonkamer', iconName: 'weekend'),
  HomeRoom(id: 'room_keuken', name: 'Keuken', iconName: 'kitchen'),
  HomeRoom(id: 'room_hal_trap', name: 'Hal & Trap', iconName: 'stairs'),
  HomeRoom(id: 'room_badkamer', name: 'Badkamer', iconName: 'bathtub'),
  HomeRoom(id: 'room_slaapkamer', name: 'Slaapkamer', iconName: 'bed'),
  HomeRoom(id: 'room_buitenzijde', name: 'Buitenzijde', iconName: 'roofing'),
];
