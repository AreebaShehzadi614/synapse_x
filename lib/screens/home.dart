import 'package:flutter/material.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme.dart';
import 'dashboard.dart';
import 'scanner.dart';
import 'map_screen.dart';
import 'twin.dart';
import 'reports.dart';
import 'profile.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _i = 0;
  List<String> get _titles => [tr('Dashboard'), tr('AI Scanner'), tr('Hazard Map'), tr('3D Digital Twin'), tr('Reports')];

  Widget _page() => switch (_i) {
        0 => DashboardScreen(onGo: (i) => setState(() => _i = i)),
        1 => const ScannerScreen(),
        2 => const MapScreen(),
        3 => const TwinScreen(),
        _ => const ReportsScreen(),
      };

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([appState, langCtl]),
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(_titles[_i]),
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 4),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                  color: kLavender, borderRadius: BorderRadius.circular(20)),
              child: Row(children: [
                Icon(appState.offlineMode ? Icons.cloud_off : Icons.cloud_done,
                    size: 16),
                const SizedBox(width: 5),
                Text(appState.offlineMode ? tr('Offline') : tr('Online'),
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700)),
              ]),
            ),
            IconButton(
              icon: const CircleAvatar(
                  radius: 15,
                  backgroundColor: kPurple,
                  child: Icon(Icons.person, color: Colors.white, size: 18)),
              onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ProfileScreen())),
            ),
          ],
        ),
        body: AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: KeyedSubtree(key: ValueKey('$_i${langCtl.ur}'), child: _page()),
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _i,
          onDestinationSelected: (i) => setState(() => _i = i),
          destinations: [
            NavigationDestination(icon: Icon(Icons.space_dashboard_outlined), selectedIcon: Icon(Icons.space_dashboard), label: tr('Home')),
            NavigationDestination(icon: Icon(Icons.center_focus_strong_outlined), selectedIcon: Icon(Icons.center_focus_strong), label: tr('Scan')),
            NavigationDestination(icon: Icon(Icons.map_outlined), selectedIcon: Icon(Icons.map), label: tr('Map')),
            NavigationDestination(icon: Icon(Icons.view_in_ar_outlined), selectedIcon: Icon(Icons.view_in_ar), label: tr('3D Twin')),
            NavigationDestination(icon: Icon(Icons.report_outlined), selectedIcon: Icon(Icons.report), label: tr('Reports')),
          ],
        ),
      ),
    );
  }
}
