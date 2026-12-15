import 'package:crash_sos/controllers/monitor_controller.dart';
import 'package:crash_sos/controllers/nearby_health_controller.dart';
import 'package:crash_sos/core/theme/app_theme.dart';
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
    final isMonitoring = context.select<MonitorController, bool>(
      (ctrl) => ctrl.isMonitoring,
    );

    final screens = [
      MonitorScreen(
        onNavigateToProfile: () => _onTabSelected(3),
      ),
      const NearbyHospitalsScreen(),
      const HistoryScreen(),
      const ProfileScreen(),
    ];

    return Stack(
      children: [
        ExcludeSemantics(
          excluding: hasActiveAlert,
          child: IgnorePointer(
            ignoring: hasActiveAlert,
            child: Scaffold(
              appBar: AppBar(
                title: Text(
                  _titles[_selectedIndex],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
                actions: [
                  if (isMonitoring)
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Semantics(
                        label: 'Escudo de monitoreo activo',
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.safeGreen.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: AppTheme.safeGreen.withValues(alpha: 0.45),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.shield,
                                size: 14,
                                color: AppTheme.safeGreen,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Escudo activo',
                                style: TextStyle(
                                  color: AppTheme.safeGreen,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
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
            ),
          ),
        ),
        if (hasActiveAlert)
          const Positioned.fill(
            child: SosCountdownScreen(),
          ),
      ],
    );
  }
}
