import 'package:material_ui/material_ui.dart';

import '../state/home_controller.dart';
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
          MaintenanceScreen(controller: widget.controller),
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
