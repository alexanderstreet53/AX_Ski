import 'package:flutter/material.dart';

import '../features/map/map_page.dart';
import '../features/webcams/webcams_page.dart';
import '../features/weather/weather_page.dart';
import '../features/pass/my_pass_page.dart';
import '../widgets/glencoe_bottom_nav.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  static const _tabs = [
    _TabSpec(
      label: 'Map',
      icon: Icons.map_outlined,
      selectedIcon: Icons.map,
      page: MapPage(),
    ),
    _TabSpec(
      label: 'Cams',
      icon: Icons.videocam_outlined,
      selectedIcon: Icons.videocam,
      page: WebcamsPage(),
    ),
    _TabSpec(
      label: 'Weather',
      icon: Icons.cloud_outlined,
      selectedIcon: Icons.cloud,
      page: WeatherPage(),
    ),
    _TabSpec(
      label: 'My Pass',
      icon: Icons.confirmation_number_outlined,
      selectedIcon: Icons.confirmation_number,
      page: MyPassPage(),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _selectedIndex,
        children: [for (final t in _tabs) t.page],
      ),
      bottomNavigationBar: GlencoeBottomNav(
        selectedIndex: _selectedIndex,
        onSelect: (i) => setState(() => _selectedIndex = i),
        items: [
          for (final t in _tabs)
            GlencoeBottomNavItem(
              label: t.label,
              icon: t.icon,
              selectedIcon: t.selectedIcon,
            ),
        ],
      ),
    );
  }
}

class _TabSpec {
  const _TabSpec({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.page,
  });
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;
}
