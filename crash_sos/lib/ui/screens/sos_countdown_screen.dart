import 'package:crash_sos/controllers/monitor_controller.dart';
import 'package:crash_sos/controllers/profile_controller.dart';
import 'package:crash_sos/core/config/app_config.dart';
import 'package:crash_sos/core/errors/app_failure.dart';
import 'package:crash_sos/core/theme/app_theme.dart';
import 'package:crash_sos/core/utils/geo_utils.dart';
import 'package:crash_sos/domain/sos_message_builder.dart';
import 'package:crash_sos/models/emergency_profile.dart';
import 'package:crash_sos/ui/widgets/severity_badge.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class SosCountdownScreen extends StatelessWidget {
  const SosCountdownScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final monitor = context.watch<MonitorController>();
    final profile = context.watch<ProfileController>().profile;
    final theme = Theme.of(context);
    final assessment = monitor.activeAssessment;
    final isSimulated = assessment?.isSimulated ?? false;
    final expired = monitor.alertCountdownExpired;
    final dispatchMessage = monitor.dispatchStatusMessage;
    final double progress = monitor.totalCountdownSeconds > 0
        ? monitor.remainingSeconds / monitor.totalCountdownSeconds
        : 0.0;
    final sosMessage = SosMessageBuilder.build(
      profile: profile,
      assessment: assessment,
      location: monitor.alertLocation,
      nearestHospital: monitor.alertNearestHospital,
    );

    return PopScope(
      canPop: false,
      child: ScaffoldMessenger(
        child: Builder(
          builder: (context) => Scaffold(
            backgroundColor: const Color(0xFF1C0C0C),
            body: SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.emergency_share,
                          color: Colors.redAccent,
                          size: 28,
                        ),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'ALERTA CRASH SOS',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.0,
                            ),
                          ),
                        ),
                        if (assessment != null) ...[
                          const SizedBox(width: 8),
                          SeverityBadge(
                            severity: assessment.severity,
                            score: assessment.severityScore,
                          ),
                        ],
                      ],
                    ),
                    if (isSimulated) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.amberAccent),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.shield_outlined,
                              color: Colors.amberAccent,
                              size: 18,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'MODO SIMULACRO SEGURO',
                                    style: TextStyle(
                                      color: Colors.amberAccent,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w900,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                  SizedBox(height: 2),
                                  Text(
                                    'Prueba de laboratorio: no se llamará al 911 ni se enviarán mensajes reales.',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    // Contador circular
                    Semantics(
                      liveRegion: true,
                      label: expired
                          ? (isSimulated
                                ? 'Cuenta regresiva finalizada en modo simulacro seguro'
                                : 'Cuenta regresiva finalizada, alerta SOS lista para despacho')
                          : 'Cuenta regresiva de emergencia: ${monitor.remainingSeconds} segundos restantes',
                      child: Center(
                        child: SizedBox(
                          width: 146,
                          height: 146,
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                width: 146,
                                height: 146,
                                child: CircularProgressIndicator(
                                  value: expired ? 1.0 : progress,
                                  strokeWidth: 10,
                                  color: expired
                                      ? Colors.orangeAccent
                                      : AppTheme.emergencyRed,
                                  backgroundColor: Colors.white12,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.all(14),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        expired
                                            ? 'SOS'
                                            : '${monitor.remainingSeconds}s',
                                        maxLines: 1,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 42,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      Text(
                                        expired
                                            ? (isSimulated
                                                  ? 'SIMULACRO SEGURO'
                                                  : monitor.hasDispatchError
                                                  ? 'REVISAR DESPACHO'
                                                  : dispatchMessage != null
                                                  ? 'DESPACHO PROCESADO'
                                                  : 'LISTO PARA ENVÍO')
                                            : (isSimulated
                                                  ? 'SIMULACRO ACTIVO'
                                                  : 'ENVÍO AUTOMÁTICO'),
                                        maxLines: 1,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (assessment != null)
                      Text(
                        assessment.reason,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    if (dispatchMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color:
                              (monitor.hasDispatchError
                                      ? Colors.redAccent
                                      : isSimulated
                                      ? Colors.amberAccent
                                      : AppTheme.safeGreen)
                                  .withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: monitor.hasDispatchError
                                ? Colors.redAccent
                                : isSimulated
                                ? Colors.amberAccent
                                : AppTheme.safeGreen,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              monitor.hasDispatchError
                                  ? Icons.error_outline
                                  : isSimulated
                                  ? Icons.verified_user_outlined
                                  : Icons.check_circle_outline,
                              color: monitor.hasDispatchError
                                  ? Colors.redAccent
                                  : isSimulated
                                  ? Colors.amberAccent
                                  : Colors.lightGreenAccent,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                dispatchMessage,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    // Botón gigante de cancelación visible sin scroll para evitar falsos positivos
                    if (!expired)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.safeGreen,
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 12,
                          ),
                        ),
                        onPressed: () async {
                          await monitor.cancelActiveAlert();
                        },
                        icon: const Icon(Icons.check_circle_outline, size: 26),
                        label: const Text(
                          'ESTOY BIEN — CANCELAR ALERTA',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      )
                    else
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.white,
                          side: const BorderSide(color: Colors.white38),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: monitor.closeDispatchedAlert,
                        icon: const Icon(Icons.close),
                        label: const Text('Cerrar pantalla de alerta'),
                      ),
                    const SizedBox(height: 12),
                    // Tarjeta Médica ICE compacta para socorristas
                    _IceMedicalCard(profile: profile),
                    const SizedBox(height: 12),
                    // Contexto de ubicación y hospital cercano
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on,
                                color: Colors.redAccent,
                                size: 18,
                              ),
                              const SizedBox(width: 6),
                              const Expanded(
                                child: Text(
                                  'Contexto de Emergencia',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              if (monitor.isEnrichingContext)
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white70,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (monitor.alertLocation != null) ...[
                            Text(
                              monitor.alertLocation!.address ??
                                  'Coordenadas: ${monitor.alertLocation!.coordinatesText}',
                              style: const TextStyle(color: Colors.white),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'GPS: ${monitor.alertLocation!.coordinatesText}',
                              style: const TextStyle(
                                color: Colors.white60,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          if (monitor.alertNearestHospital != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Centro cercano: ${monitor.alertNearestHospital!.name} '
                              '(${GeoUtils.formatDistance(monitor.alertNearestHospital!.distanceKm)})',
                              style: const TextStyle(
                                color: Colors.lightGreenAccent,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                          if (monitor.contextNotice != null &&
                              monitor.contextNotice != dispatchMessage) ...[
                            const SizedBox(height: 6),
                            Text(
                              monitor.contextNotice!,
                              style: const TextStyle(
                                color: Colors.amberAccent,
                                fontSize: 12,
                              ),
                            ),
                          ],
                          if (monitor.alertContextFailure
                                  is PermissionPermanentlyDeniedFailure ||
                              monitor.alertContextFailure
                                  is LocationDisabledFailure) ...[
                            const SizedBox(height: 8),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.amberAccent,
                                  side: const BorderSide(
                                    color: Colors.amberAccent,
                                  ),
                                  visualDensity: VisualDensity.compact,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                ),
                                onPressed: () {
                                  if (monitor.alertContextFailure
                                      is LocationDisabledFailure) {
                                    monitor.openLocationSettings();
                                  } else {
                                    monitor.openAppSettings();
                                  }
                                },
                                icon: Icon(
                                  monitor.alertContextFailure
                                          is LocationDisabledFailure
                                      ? Icons.location_searching
                                      : Icons.settings_outlined,
                                  size: 16,
                                ),
                                label: Text(
                                  monitor.alertContextFailure
                                          is LocationDisabledFailure
                                      ? 'Activar ubicación'
                                      : 'Abrir ajustes',
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 8),
                          Text(
                            profile.primaryContact != null
                                ? 'Contacto principal: ${profile.primaryContact!.name} (${profile.primaryContact!.relationship})'
                                : isSimulated
                                ? 'Sin contacto configurado: al expirar se completará un simulacro seguro sin marcar al ${AppConfig.defaultEmergencyNumber}.'
                                : 'Sin contacto configurado: al expirar se abrirá el marcador asistido (${AppConfig.defaultEmergencyNumber}).',
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    // Vista previa colapsable del mensaje SOS + botón copiar
                    _SosMessagePreviewCard(
                      message: sosMessage,
                      onCopy: () async {
                        await Clipboard.setData(
                          ClipboardData(text: sosMessage),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Mensaje SOS copiado al portapapeles.',
                              ),
                            ),
                          );
                      },
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Acciones de despacho inmediato:',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: Colors.white70,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.emergencyRed,
                            ),
                            onPressed: () async {
                              final error = await monitor.dispatchSmsNow();
                              if (error != null && context.mounted) {
                                ScaffoldMessenger.of(
                                  context,
                                ).showSnackBar(SnackBar(content: Text(error)));
                              }
                            },
                            icon: const Icon(Icons.sms_outlined, size: 18),
                            label: const Text('SMS'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF128C7E),
                            ),
                            onPressed: () async {
                              final error = await monitor.dispatchWhatsAppNow();
                              if (error != null && context.mounted) {
                                ScaffoldMessenger.of(
                                  context,
                                ).showSnackBar(SnackBar(content: Text(error)));
                              }
                            },
                            icon: const Icon(Icons.chat_outlined, size: 18),
                            label: const Text('WhatsApp'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.redAccent,
                        side: const BorderSide(color: Colors.redAccent),
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 12,
                        ),
                      ),
                      onPressed: () async {
                        final error = await monitor.dispatchCallNow();
                        if (error != null && context.mounted) {
                          ScaffoldMessenger.of(context)
                              .showSnackBar(SnackBar(content: Text(error)));
                        }
                      },
                      icon: const Icon(Icons.call),
                      label: Text(
                        profile.primaryContact != null
                            ? (isSimulated
                                  ? 'Simular llamada a ${profile.primaryContact!.name}'
                                  : 'Llamar a ${profile.primaryContact!.name}')
                            : (isSimulated
                                  ? 'Simular llamada a Emergencias (${AppConfig.defaultEmergencyNumber})'
                                  : 'Abrir marcador de Emergencias (${AppConfig.defaultEmergencyNumber})'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _IceMedicalCard extends StatelessWidget {
  const _IceMedicalCard({required this.profile});

  final EmergencyProfile profile;

  @override
  Widget build(BuildContext context) {
    final fullName = profile.fullName.trim();
    final hasBloodType =
        profile.bloodType.isNotEmpty && profile.bloodType != 'No especificado';
    final allergies = profile.allergies.trim();
    final notes = profile.medicalNotes.trim();
    final hasAnyData =
        fullName.isNotEmpty ||
        hasBloodType ||
        allergies.isNotEmpty ||
        notes.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.red.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.45)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.medical_information_outlined,
                color: Colors.redAccent,
                size: 18,
              ),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Tarjeta Médica ICE',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              if (hasBloodType)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.emergencyRed,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    profile.bloodType,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (!hasAnyData)
            const Text(
              'Aún no tienes una ficha médica completa. Configúrala en Perfil para mostrar datos vitales a socorristas.',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            )
          else ...[
            if (fullName.isNotEmpty)
              _IceInfoLine(label: 'Paciente', value: fullName),
            if (hasBloodType)
              _IceInfoLine(label: 'Tipo de sangre', value: profile.bloodType),
            if (allergies.isNotEmpty)
              _IceInfoLine(label: 'Alergias', value: allergies),
            if (notes.isNotEmpty)
              _IceInfoLine(label: 'Notas médicas', value: notes),
          ],
        ],
      ),
    );
  }
}

class _IceInfoLine extends StatelessWidget {
  const _IceInfoLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            TextSpan(
              text: value,
              style: const TextStyle(color: Colors.white, fontSize: 12.5),
            ),
          ],
        ),
      ),
    );
  }
}

class _SosMessagePreviewCard extends StatelessWidget {
  const _SosMessagePreviewCard({required this.message, required this.onCopy});

  final String message;
  final VoidCallback onCopy;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Colors.white12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 12),
              childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              iconColor: Colors.white70,
              collapsedIconColor: Colors.white70,
              leading: const Icon(
                Icons.message_outlined,
                color: Colors.white70,
                size: 18,
              ),
              title: const Text(
                'Vista previa del mensaje SOS',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.28),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white12),
                  ),
                  child: SelectableText(
                    message,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.white,
                side: const BorderSide(color: Colors.white24),
                visualDensity: VisualDensity.compact,
              ),
              onPressed: onCopy,
              icon: const Icon(Icons.copy_rounded, size: 16),
              label: const Text(
                'Copiar mensaje SOS',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
