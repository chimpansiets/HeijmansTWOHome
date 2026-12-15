import 'package:material_ui/material_ui.dart';

import '../state/home_controller.dart';
import '../widgets/task_detail_sheet.dart';
import 'dossier_screen.dart';
import 'home_screen.dart';
import 'maintenance_screen.dart';
import 'profile_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.controller});

  final HomeController controller;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  MaintenanceViewMode? _requestedMaintenanceMode;
  int _maintenanceModeVersion = 0;
  bool _handlingNotificationPayload = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _scheduleNotificationPayloadCheck();
  }

  @override
  void didUpdateWidget(covariant AppShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _scheduleNotificationPayloadCheck();
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    super.dispose();
  }

  void _onControllerChanged() {
    if (widget.controller.pendingNotificationPayload != null) {
      _scheduleNotificationPayloadCheck();
    }
  }

  void _scheduleNotificationPayloadCheck() {
    if (_handlingNotificationPayload) return;
    if (widget.controller.pendingNotificationPayload == null) return;
    _handlingNotificationPayload = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handlingNotificationPayload = false;
      if (!mounted) return;
      _consumeNotificationPayload();
    });
  }

  void _consumeNotificationPayload() {
    final payload = widget.controller.consumePendingNotificationPayload();
    if (payload == null || payload.isEmpty) return;

    if (payload.startsWith('task:')) {
      final taskId = payload.substring('task:'.length).trim();
      setState(() => _selectedIndex = 1);
      if (taskId.isNotEmpty && widget.controller.findTaskById(taskId) != null) {
        showTaskDetailSheet(
          context,
          controller: widget.controller,
          taskId: taskId,
        );
      }
      return;
    }

    if (payload.startsWith('season:')) {
      setState(() {
        _selectedIndex = 1;
        _requestedMaintenanceMode = MaintenanceViewMode.seasons;
        _maintenanceModeVersion++;
      });
      return;
    }

    if (payload.startsWith('dossier:')) {
      setState(() => _selectedIndex = 2);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.controller,
      builder: (context, _) {
        final urgentCount = widget.controller.urgentTasks.length;

        final screens = [
          HomeScreen(
            controller: widget.controller,
            onNavigateToTab: (index) => setState(() => _selectedIndex = index),
          ),
          MaintenanceScreen(
            controller: widget.controller,
            requestedViewMode: _requestedMaintenanceMode,
            viewModeRequestVersion: _maintenanceModeVersion,
          ),
          DossierScreen(controller: widget.controller),
          ProfileScreen(controller: widget.controller),
        ];

        return Scaffold(
          body: IndexedStack(index: _selectedIndex, children: screens),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: (index) =>
                setState(() => _selectedIndex = index),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Overzicht',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: urgentCount > 0,
                  label: Text('$urgentCount'),
                  child: const Icon(Icons.build_circle_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: urgentCount > 0,
                  label: Text('$urgentCount'),
                  child: const Icon(Icons.build_circle_rounded),
                ),
                label: 'Onderhoud',
              ),
              const NavigationDestination(
                icon: Icon(Icons.folder_outlined),
                selectedIcon: Icon(Icons.folder_rounded),
                label: 'Dossier',
              ),
              const NavigationDestination(
                icon: Icon(Icons.tune_outlined),
                selectedIcon: Icon(Icons.tune_rounded),
                label: 'Woning',
              ),
            ],
          ),
        );
      },
    );
  }
}
