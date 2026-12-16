import 'package:crash_sos/controllers/nearby_health_controller.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/core/theme/app_theme.dart';
import 'package:crash_sos/core/utils/geo_utils.dart';
import 'package:crash_sos/models/health_facility.dart';
import 'package:crash_sos/ui/widgets/state_feedback_view.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class NearbyHospitalsScreen extends StatelessWidget {
  const NearbyHospitalsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<NearbyHealthController>();
    final theme = Theme.of(context);

    return Column(
      children: [
        // Encabezado con ubicación actual y botón actualizar
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Card(
            child: ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0x1FD32F2F),
                child: Icon(Icons.my_location, color: AppTheme.emergencyRed),
              ),
              title: Text(
                ctrl.location?.address ??
                    (ctrl.location != null
                        ? 'GPS: ${ctrl.location!.coordinatesText}'
                        : 'Ubicación actual pendiente'),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                ctrl.location != null
                    ? 'Radio de búsqueda: 5 km (OpenStreetMap)'
                    : 'Pulsa actualizar para ubicar centros médicos cercanos',
                style: theme.textTheme.bodySmall,
              ),
              trailing: IconButton(
                tooltip: 'Actualizar ubicación y centros',
                onPressed: ctrl.state == NearbyLoadState.loading
                    ? null
                    : ctrl.refresh,
                icon: const Icon(Icons.refresh),
              ),
            ),
          ),
        ),
        // Filtros por tipo (solo visibles cuando hay centros cargados)
        if (ctrl.state == NearbyLoadState.loaded &&
            ctrl.allFacilities.isNotEmpty) ...[
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                FilterChip(
                  label: const Text('Todos'),
                  selected: ctrl.selectedFilter == null,
                  onSelected: (_) => ctrl.setFilter(null),
                ),
                const SizedBox(width: 8),
                ...HealthFacilityType.values.map(
                  (type) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(type.label),
                      selected: ctrl.selectedFilter == type,
                      onSelected: (_) => ctrl.setFilter(type),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
        ],
        Expanded(child: _buildBody(context, ctrl)),
      ],
    );
  }

  Widget _buildBody(BuildContext context, NearbyHealthController ctrl) {
    switch (ctrl.state) {
      case NearbyLoadState.idle:
        return StateFeedbackView(
          icon: Icons.local_hospital_outlined,
          title: 'Centros de salud cercanos',
          message: 'Pulsa buscar para consultar hospitales y clínicas en un radio de 5 km usando tu GPS y OpenStreetMap.',
          primaryActionLabel: 'Buscar centros cercanos',
          primaryActionIcon: Icons.location_on,
          onPrimaryAction: ctrl.refresh,
        );

      case NearbyLoadState.loading:
        return const Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(),
              SizedBox(height: 14),
              Text('Consultando GPS y centros de salud cercanos...'),
            ],
          ),
        );

      case NearbyLoadState.error:
        final failure = ctrl.failure;
        if (failure is PermissionPermanentlyDeniedFailure) {
          return StateFeedbackView(
            icon: Icons.location_off_outlined,
            iconColor: AppTheme.emergencyRed,
            title: 'Permiso de ubicación bloqueado',
            message: failure.message,
            primaryActionLabel: 'Abrir ajustes de la app',
            primaryActionIcon: Icons.settings,
            onPrimaryAction: ctrl.openAppSettings,
            secondaryActionLabel: 'Reintentar',
            onSecondaryAction: ctrl.refresh,
          );
        }
        if (failure is LocationDisabledFailure) {
          return StateFeedbackView(
            icon: Icons.gps_off,
            iconColor: AppTheme.warningAmber,
            title: 'GPS desactivado',
            message: failure.message,
            primaryActionLabel: 'Activar ubicación',
            primaryActionIcon: Icons.location_on,
            onPrimaryAction: ctrl.openLocationSettings,
            secondaryActionLabel: 'Reintentar',
            onSecondaryAction: ctrl.refresh,
          );
        }
        if (failure is PermissionDeniedFailure) {
          return StateFeedbackView(
            icon: Icons.location_disabled,
            iconColor: AppTheme.warningAmber,
            title: 'Permiso de ubicación necesario',
            message: failure.message,
            primaryActionLabel: 'Conceder permiso',
            primaryActionIcon: Icons.security,
            onPrimaryAction: ctrl.refresh,
          );
        }
        if (failure is TimeoutFailure) {
          return StateFeedbackView(
            icon: Icons.timer_off_rounded,
            iconColor: AppTheme.warningAmber,
            title: 'Tiempo de espera agotado',
            message: failure.message,
            primaryActionLabel: 'Reintentar',
            primaryActionIcon: Icons.refresh,
            onPrimaryAction: ctrl.refresh,
          );
        }
        if (failure is ServiceUnavailableFailure) {
          return StateFeedbackView(
            icon: Icons.cloud_off_rounded,
            iconColor: AppTheme.warningAmber,
            title: 'Servicio de mapas temporalmente ocupado',
            message: failure.message,
            primaryActionLabel: 'Reintentar',
            primaryActionIcon: Icons.refresh,
            onPrimaryAction: ctrl.refresh,
          );
        }
        if (failure is ValidationFailure) {
          return StateFeedbackView(
            icon: Icons.error_outline_rounded,
            iconColor: AppTheme.emergencyRed,
            title: 'Datos de ubicación inválidos',
            message: failure.message,
            primaryActionLabel: 'Reintentar',
            primaryActionIcon: Icons.refresh,
            onPrimaryAction: ctrl.refresh,
          );
        }
        return StateFeedbackView(
          icon: Icons.wifi_off_rounded,
          iconColor: AppTheme.emergencyRed,
          title: 'No se pudieron cargar los centros cercanos',
          message: failure?.message ?? 'Error de conexión.',
          primaryActionLabel: 'Reintentar',
          primaryActionIcon: Icons.refresh,
          onPrimaryAction: ctrl.refresh,
        );

      case NearbyLoadState.empty:
        return StateFeedbackView(
          icon: Icons.local_hospital_outlined,
          title: 'Sin centros registrados en 5 km',
          message: 'No se encontraron hospitales o clínicas en OpenStreetMap dentro de 5 km de tu posición actual.',
          primaryActionLabel: 'Buscar de nuevo',
          primaryActionIcon: Icons.refresh,
          onPrimaryAction: ctrl.refresh,
        );

      case NearbyLoadState.loaded:
        final items = ctrl.filteredFacilities;
        if (items.isEmpty) {
          return StateFeedbackView(
            icon: Icons.filter_alt_off_outlined,
            title: 'Sin resultados para este filtro',
            message: 'Prueba seleccionando "Todos" para ver todos los centros médicos encontrados.',
            primaryActionLabel: 'Mostrar todos',
            primaryActionIcon: Icons.filter_alt_off,
            onPrimaryAction: () => ctrl.setFilter(null),
          );
        }

        return RefreshIndicator(
          onRefresh: ctrl.refresh,
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final facility = items[index];
              return _FacilityCard(facility: facility);
            },
          ),
        );
    }
  }
}

class _FacilityCard extends StatelessWidget {
  const _FacilityCard({required this.facility});

  final HealthFacility facility;

  @override
  Widget build(BuildContext context) {
    final ctrl = context.read<NearbyHealthController>();
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CircleAvatar(
                  backgroundColor: facility.type == HealthFacilityType.hospital
                      ? AppTheme.emergencyRed.withValues(alpha: 0.14)
                      : AppTheme.infoBlue.withValues(alpha: 0.14),
                  child: Icon(
                    facility.type == HealthFacilityType.hospital
                        ? Icons.local_hospital
                        : Icons.medical_services_outlined,
                    color: facility.type == HealthFacilityType.hospital
                        ? AppTheme.emergencyRed
                        : AppTheme.infoBlue,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        facility.name,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${facility.type.label} • ${GeoUtils.formatDistance(facility.distanceKm)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: AppTheme.safeGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (facility.address != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          facility.address!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (facility.isEmergency24h)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEE2E2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFCA5A5)),
                    ),
                    child: const Text(
                      'Urgencias',
                      style: TextStyle(
                        color: Color(0xFFB91C1C),
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () async {
                      final error = await ctrl.openDirections(facility);
                      if (error != null && context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(error)));
                      }
                    },
                    icon: const Icon(Icons.directions, size: 18),
                    label: const Text(
                      'Cómo llegar',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                if (facility.phone != null && facility.phone!.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final error = await ctrl.callFacility(facility);
                      if (error != null && context.mounted) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(error)));
                      }
                    },
                    icon: const Icon(Icons.call, size: 18),
                    label: const Text(
                      'Llamar',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
