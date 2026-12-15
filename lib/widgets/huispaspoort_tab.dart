import 'package:material_ui/material_ui.dart';

import '../models/house_passport.dart';
import '../state/home_controller.dart';
import '../theme/app_theme.dart';
import 'add_passport_item_sheet.dart';

class HuispaspoortTab extends StatefulWidget {
  const HuispaspoortTab({super.key, required this.controller});

  final HomeController controller;

  @override
  State<HuispaspoortTab> createState() => _HuispaspoortTabState();
}

class _HuispaspoortTabState extends State<HuispaspoortTab> {
  final TextEditingController _searchController = TextEditingController();
  final Set<String> _expandedRoomIds = {};
  final Map<String, int> _lastItemCounts = {};
  String _query = '';

  @override
  void initState() {
    super.initState();
    for (final room in widget.controller.passportRooms) {
      _lastItemCounts[room.id] = room.itemCount;
      if (room.itemCount > 0) {
        _expandedRoomIds.add(room.id);
      }
    }
    if (_expandedRoomIds.isEmpty && widget.controller.passportRooms.isNotEmpty) {
      _expandedRoomIds.add(widget.controller.passportRooms.first.id);
    }
    widget.controller.addListener(_onControllerChanged);
  }

  @override
  void didUpdateWidget(covariant HuispaspoortTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
    }
  }

  void _onControllerChanged() {
    var changed = false;
    final rooms = widget.controller.passportRooms;
    for (final room in rooms) {
      final prev = _lastItemCounts[room.id];
      if (prev == null || room.itemCount > prev) {
        if (_expandedRoomIds.add(room.id)) {
          changed = true;
        }
      }
      _lastItemCounts[room.id] = room.itemCount;
    }
    if (changed && mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _searchController.dispose();
    super.dispose();
  }

  void _expandRoom(String roomId) {
    setState(() => _expandedRoomIds.add(roomId));
  }

  List<_FilteredRoom> _filterRooms(List<HomeRoom> rooms) {
    final normalized = _query.trim().toLowerCase();
    if (normalized.isEmpty) {
      return rooms
          .map(
            (r) => _FilteredRoom(
              room: r,
              paints: r.paints,
              materials: r.materials,
            ),
          )
          .toList();
    }

    final results = <_FilteredRoom>[];
    for (final room in rooms) {
      final roomMatches = room.name.toLowerCase().contains(normalized);
      final matchingPaints = room.paints
          .where((p) => p.matchesQuery(normalized))
          .toList();
      final matchingMaterials = room.materials
          .where((m) => m.matchesQuery(normalized))
          .toList();

      if (matchingPaints.isNotEmpty || matchingMaterials.isNotEmpty) {
        results.add(
          _FilteredRoom(
            room: room,
            paints: matchingPaints,
            materials: matchingMaterials,
          ),
        );
      } else if (roomMatches) {
        results.add(
          _FilteredRoom(
            room: room,
            paints: room.paints,
            materials: room.materials,
          ),
        );
      }
    }
    return results;
  }

  Future<void> _confirmDeleteRoom(HomeRoom room) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Kamer verwijderen?'),
          content: Text(
            'Weet je zeker dat je "${room.name}" en alle bijbehorende verfkleuren en materialen wilt verwijderen?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Annuleren'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.statusOverdue,
              ),
              child: const Text('Verwijderen'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      _expandedRoomIds.remove(room.id);
      await widget.controller.deleteRoom(room.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final rooms = widget.controller.passportRooms;
        final filteredRooms = _filterRooms(rooms);
        final isSearching = _query.trim().isNotEmpty;

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                key: const ValueKey('huispaspoort_search_field'),
                controller: _searchController,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: 'Zoek op RAL-code, merk, materiaal of kamer...',
                  prefixIcon: const Icon(
                    Icons.search,
                    color: AppTheme.inkMuted,
                  ),
                  suffixIcon: isSearching
                      ? IconButton(
                          tooltip: 'Zoekopdracht wissen',
                          icon: const Icon(Icons.close, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _query = '');
                          },
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                ),
              ),
            ),
            Expanded(
              child: filteredRooms.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 28),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isSearching
                                  ? Icons.search_off_outlined
                                  : Icons.home_outlined,
                              size: 40,
                              color: AppTheme.inkMuted.withValues(alpha: 0.6),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              isSearching
                                  ? 'Geen kamers, verfkleuren of materialen gevonden voor "$_query".'
                                  : 'Nog geen kamers in je Huispaspoort. Voeg een kamer toe met de knop rechtsonder.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: AppTheme.inkMuted),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 96),
                      itemCount: filteredRooms.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, index) {
                        final entry = filteredRooms[index];
                        final room = entry.room;
                        final expanded =
                            isSearching || _expandedRoomIds.contains(room.id);

                        return _RoomPassportCard(
                          room: room,
                          paints: entry.paints,
                          materials: entry.materials,
                          expanded: expanded,
                          onToggleExpanded: () {
                            setState(() {
                              if (_expandedRoomIds.contains(room.id)) {
                                _expandedRoomIds.remove(room.id);
                              } else {
                                _expandedRoomIds.add(room.id);
                              }
                            });
                          },
                          onAddPaint: () => showAddPaintSpecSheet(
                            context,
                            controller: widget.controller,
                            initialRoomId: room.id,
                            onSavedInRoom: _expandRoom,
                          ),
                          onEditPaint: (paint) => showAddPaintSpecSheet(
                            context,
                            controller: widget.controller,
                            initialRoomId: room.id,
                            existing: paint,
                            onSavedInRoom: _expandRoom,
                          ),
                          onDeletePaint: (paint) => widget.controller
                              .deletePaintSpec(room.id, paint.id),
                          onAddMaterial: () => showAddMaterialSpecSheet(
                            context,
                            controller: widget.controller,
                            initialRoomId: room.id,
                            onSavedInRoom: _expandRoom,
                          ),
                          onEditMaterial: (mat) => showAddMaterialSpecSheet(
                            context,
                            controller: widget.controller,
                            initialRoomId: room.id,
                            existing: mat,
                            onSavedInRoom: _expandRoom,
                          ),
                          onDeleteMaterial: (mat) => widget.controller
                              .deleteMaterialSpec(room.id, mat.id),
                          onRenameRoom: () => showPassportRoomSheet(
                            context,
                            controller: widget.controller,
                            existingRoom: room,
                            onSavedRoom: _expandRoom,
                          ),
                          onDeleteRoom: () => _confirmDeleteRoom(room),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _FilteredRoom {
  const _FilteredRoom({
    required this.room,
    required this.paints,
    required this.materials,
  });

  final HomeRoom room;
  final List<PaintColorSpec> paints;
  final List<MaterialSpec> materials;
}

class _RoomPassportCard extends StatelessWidget {
  const _RoomPassportCard({
    required this.room,
    required this.paints,
    required this.materials,
    required this.expanded,
    required this.onToggleExpanded,
    required this.onAddPaint,
    required this.onEditPaint,
    required this.onDeletePaint,
    required this.onAddMaterial,
    required this.onEditMaterial,
    required this.onDeleteMaterial,
    required this.onRenameRoom,
    required this.onDeleteRoom,
  });

  final HomeRoom room;
  final List<PaintColorSpec> paints;
  final List<MaterialSpec> materials;
  final bool expanded;
  final VoidCallback onToggleExpanded;
  final VoidCallback onAddPaint;
  final ValueChanged<PaintColorSpec> onEditPaint;
  final ValueChanged<PaintColorSpec> onDeletePaint;
  final VoidCallback onAddMaterial;
  final ValueChanged<MaterialSpec> onEditMaterial;
  final ValueChanged<MaterialSpec> onDeleteMaterial;
  final VoidCallback onRenameRoom;
  final VoidCallback onDeleteRoom;

  String _summaryText() {
    final parts = <String>[];
    if (paints.isNotEmpty) {
      parts.add(
        paints.length == 1 ? '1 verfkleur' : '${paints.length} verfkleuren',
      );
    }
    if (materials.isNotEmpty) {
      parts.add(
        materials.length == 1
            ? '1 materiaal'
            : '${materials.length} materialen',
      );
    }
    return parts.isEmpty ? 'Nog geen verf of materialen' : parts.join(' • ');
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onToggleExpanded,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppTheme.forestPrimary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      room.icon,
                      color: AppTheme.forestPrimary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          room.name,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.inkDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _summaryText(),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.inkMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!expanded && paints.isNotEmpty) ...[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: paints
                          .take(3)
                          .map(
                            (p) => Padding(
                              padding: const EdgeInsets.only(right: 4),
                              child: Container(
                                width: 16,
                                height: 16,
                                decoration: BoxDecoration(
                                  color: p.swatchColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppTheme.inkDark.withValues(
                                      alpha: 0.22,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(width: 4),
                  ],
                  PopupMenuButton<String>(
                    tooltip: 'Kameropties',
                    icon: const Icon(
                      Icons.more_vert,
                      size: 20,
                      color: AppTheme.inkMuted,
                    ),
                    onSelected: (value) {
                      switch (value) {
                        case 'add_paint':
                          onAddPaint();
                        case 'add_material':
                          onAddMaterial();
                        case 'rename':
                          onRenameRoom();
                        case 'delete':
                          onDeleteRoom();
                      }
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: 'add_paint',
                        child: Text('Verfkleur toevoegen'),
                      ),
                      PopupMenuItem(
                        value: 'add_material',
                        child: Text('Materiaal toevoegen'),
                      ),
                      PopupMenuItem(
                        value: 'rename',
                        child: Text('Kamer hernoemen'),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text('Kamer verwijderen'),
                      ),
                    ],
                  ),
                  Icon(
                    expanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: AppTheme.inkMuted,
                  ),
                ],
              ),
            ),
          ),
          if (expanded) ...[
            Divider(height: 1, color: AppTheme.inkDark.withValues(alpha: 0.08)),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (paints.isNotEmpty) ...[
                    const Text(
                      'Verfkleuren',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...paints.map(
                      (paint) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _PaintSpecTile(
                          paint: paint,
                          onTap: () => onEditPaint(paint),
                          onDelete: () => onDeletePaint(paint),
                        ),
                      ),
                    ),
                  ],
                  if (materials.isNotEmpty) ...[
                    if (paints.isNotEmpty) const SizedBox(height: 6),
                    const Text(
                      'Materialen & afwerking',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.3,
                        color: AppTheme.inkMuted,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...materials.map(
                      (mat) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _MaterialSpecTile(
                          material: mat,
                          onTap: () => onEditMaterial(mat),
                          onDelete: () => onDeleteMaterial(mat),
                        ),
                      ),
                    ),
                  ],
                  if (paints.isEmpty && materials.isEmpty)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 10),
                      child: Text(
                        'Bewaar hier verfkleuren (RAL/NCS), vloeren, tegels of kitkleuren voor deze ruimte.',
                        style: TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        onPressed: onAddPaint,
                        icon: const Icon(Icons.palette_outlined, size: 16),
                        label: const Text('Verfkleur'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: onAddMaterial,
                        icon: const Icon(Icons.layers_outlined, size: 16),
                        label: const Text('Materiaal'),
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
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PaintSpecTile extends StatelessWidget {
  const _PaintSpecTile({
    required this.paint,
    required this.onTap,
    required this.onDelete,
  });

  final PaintColorSpec paint;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final codeAndName = paint.colorName.isNotEmpty
        ? '${paint.colorCode} • ${paint.colorName}'
        : paint.colorCode;
    final detailParts = <String>[
      if (paint.brand.isNotEmpty) paint.brand,
      if (paint.productLine.isNotEmpty) paint.productLine,
      if (paint.finish.isNotEmpty) paint.finish,
    ];

    return Material(
      color: AppTheme.warmCanvas,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Container(
                  key: ValueKey('paint_swatch_${paint.id}'),
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: paint.swatchColor,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: AppTheme.inkDark.withValues(alpha: 0.22),
                      width: 1.2,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          codeAndName,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppTheme.inkDark,
                          ),
                        ),
                        _PassportBadge(
                          text: paint.surface,
                          color: AppTheme.forestPrimary,
                        ),
                      ],
                    ),
                    if (detailParts.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        detailParts.join(' • '),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ],
                    if (paint.notes != null && paint.notes!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        paint.notes!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.inkDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Verfkleur verwijderen',
                icon: const Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: AppTheme.inkMuted,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MaterialSpecTile extends StatelessWidget {
  const _MaterialSpecTile({
    required this.material,
    required this.onTap,
    required this.onDelete,
  });

  final MaterialSpec material;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final metaParts = <String>[
      if (material.brandModel.isNotEmpty) material.brandModel,
      if (material.colorOrArticleCode.isNotEmpty) material.colorOrArticleCode,
      if (material.supplier.isNotEmpty) material.supplier,
    ];

    return Material(
      color: AppTheme.warmCanvas,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 6, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: AppTheme.terracottaAccent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    material.kind.icon,
                    size: 18,
                    color: AppTheme.terracottaAccent,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          material.title,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: AppTheme.inkDark,
                          ),
                        ),
                        _PassportBadge(
                          text: material.kind.label,
                          color: AppTheme.terracottaAccent,
                        ),
                      ],
                    ),
                    if (metaParts.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        metaParts.join(' • '),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.inkMuted,
                        ),
                      ),
                    ],
                    if (material.notes != null &&
                        material.notes!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        material.notes!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.inkDark,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Materiaal verwijderen',
                icon: const Icon(
                  Icons.delete_outline,
                  size: 18,
                  color: AppTheme.inkMuted,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PassportBadge extends StatelessWidget {
  const _PassportBadge({required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}
