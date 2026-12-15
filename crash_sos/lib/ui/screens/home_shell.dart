import 'package:crash_sos/controllers/monitor_controller.dart';
import 'package:crash_sos/controllers/nearby_health_controller.dart';
import 'package:crash_sos/ui/screens/history_screen.dart';
import 'package:crash_sos/ui/screens/monitor_screen.dart';
import 'package:crash_sos/ui/screens/nearby_hospitals_screen.dart';
import 'package:crash_sos/ui/screens/profile_screen.dart';
import 'package:crash_sos/ui/screens/sos_countdown_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  static const _titles = [
    'Crash SOS — Monitor',
    'Centros de Emergencia',
    'Historial de Incidentes',
    'Perfil y Contactos SOS',
  ];

  void _onTabSelected(int index) {
    setState(() => _selectedIndex = index);
    if (index == 1) {
      final nearby = context.read<NearbyHealthController>();
      if (nearby.state == NearbyLoadState.idle) {
        nearby.refresh();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasActiveAlert = context.select<MonitorController, bool>(
      (ctrl) => ctrl.hasActiveAlert,
    );

    if (hasActiveAlert) {
      return const SosCountdownScreen();
    }

    final screens = [
      MonitorScreen(
        onNavigateToProfile: () => _onTabSelected(3),
      ),
      const NearbyHospitalsScreen(),
      const HistoryScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _titles[_selectedIndex],
          style: const TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: screens,
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _onTabSelected,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.shield_outlined),
            selectedIcon: Icon(Icons.shield),
            label: 'Monitor',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_hospital_outlined),
            selectedIcon: Icon(Icons.local_hospital),
            label: 'Hospitales',
          ),
          NavigationDestination(
            icon: Icon(Icons.history_outlined),
            selectedIcon: Icon(Icons.history),
            label: 'Historial',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Perfil',
          ),
        ],
      ),
    );
  }
}
