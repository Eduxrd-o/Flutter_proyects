import 'package:crash_sos/controllers/profile_controller.dart';
import 'package:crash_sos/core/theme/app_theme.dart';
import 'package:crash_sos/core/utils/validators.dart';
import 'package:crash_sos/models/emergency_profile.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _profileFormKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _allergiesCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  String _bloodType = Validators.validBloodTypes.first;
  int _countdownSeconds = 15;
  bool _initialized = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _allergiesCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _syncFromController(ProfileController ctrl) {
    if (_initialized || ctrl.isLoading) return;
    _initialized = true;
    final p = ctrl.profile;
    _nameCtrl.text = p.fullName;
    _allergiesCtrl.text = p.allergies;
    _notesCtrl.text = p.medicalNotes;
    _bloodType = Validators.validBloodTypes.contains(p.bloodType)
        ? p.bloodType
        : Validators.validBloodTypes.first;
    _countdownSeconds = p.countdownSeconds;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = context.watch<ProfileController>();
    _syncFromController(ctrl);
    final theme = Theme.of(context);

    if (ctrl.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        // Aviso de privacidad y cifrado
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppTheme.safeGreen.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppTheme.safeGreen.withValues(alpha: 0.3)),
          ),
          child: const Row(
            children: [
              Icon(Icons.lock_outline, color: AppTheme.safeGreen),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Tus datos médicos y contactos se almacenan cifrados localmente (Android Keystore) y solo se comparten cuando activas una alerta SOS.',
                  style: TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
        ),
        if (ctrl.error != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.emergencyRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppTheme.emergencyRed.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.error_outline, color: AppTheme.emergencyRed),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ctrl.error!.message,
                    style: const TextStyle(
                      color: AppTheme.emergencyRed,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        // Sección contactos de emergencia
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Contactos de Emergencia',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      onPressed: () => _showAddContactDialog(context, ctrl),
                      icon: const Icon(Icons.person_add, size: 18),
                      label: const Text('Agregar'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                if (ctrl.profile.contacts.isEmpty)
                  Text(
                    'No hay contactos registrados. Agrega al menos un familiar o persona de confianza.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  )
                else
                  ...ctrl.profile.contacts.indexed.map(
                    (entry) {
                      final (index, contact) = entry;
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(
                          backgroundColor:
                              AppTheme.emergencyRed.withValues(alpha: 0.14),
                          child: const Icon(
                            Icons.contact_phone_outlined,
                            color: AppTheme.emergencyRed,
                          ),
                        ),
                        title: Row(
                          children: [
                            Flexible(
                              child: Text(
                                contact.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (index == 0) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.safeGreen
                                      .withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Text(
                                  'Principal',
                                  style: TextStyle(
                                    color: AppTheme.safeGreen,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        subtitle: Text(
                          '${contact.relationship} • ${Validators.maskPhone(contact.phone)}',
                        ),
                        trailing: IconButton(
                          tooltip: 'Eliminar contacto',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: ctrl.isSaving
                              ? null
                              : () => _confirmRemoveContact(
                                    context,
                                    ctrl,
                                    contact,
                                  ),
                        ),
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        // Sección ficha médica y cuenta regresiva
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _profileFormKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ficha Médica y Alerta',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nombre completo *',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: (v) =>
                        Validators.validateName(v, field: 'Tu nombre'),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _bloodType,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Tipo de sangre',
                      prefixIcon: Icon(Icons.bloodtype_outlined),
                    ),
                    items: Validators.validBloodTypes
                        .map(
                          (bt) => DropdownMenuItem(value: bt, child: Text(bt)),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() => _bloodType = value);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _allergiesCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Alergias conocidas (opcional)',
                      prefixIcon: Icon(Icons.medication_outlined),
                      hintText: 'Ej. Penicilina, látex...',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _notesCtrl,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Condiciones médicas / notas (opcional)',
                      prefixIcon: Icon(Icons.note_alt_outlined),
                      hintText: 'Ej. Asma, diabetes, medicación actual...',
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Cuenta regresiva anti-falso positivo:',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$_countdownSeconds s',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          color: AppTheme.emergencyRed,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _countdownSeconds.toDouble(),
                    min: 10,
                    max: 30,
                    divisions: 4,
                    label: '$_countdownSeconds s',
                    onChanged: (v) =>
                        setState(() => _countdownSeconds = v.round()),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: ctrl.isSaving
                          ? null
                          : () => _saveMedicalProfile(context, ctrl),
                      icon: const Icon(Icons.save_outlined),
                      label: Text(
                        ctrl.isSaving ? 'Guardando...' : 'Guardar ficha segura',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _confirmRemoveContact(
    BuildContext context,
    ProfileController ctrl,
    EmergencyContact contact,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar contacto'),
        content: Text(
          '¿Deseas eliminar a ${contact.name} de tus contactos de emergencia?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.emergencyRed,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final ok = await ctrl.removeContact(contact.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Contacto ${contact.name} eliminado.'
                : (ctrl.error?.message ?? 'No se pudo eliminar el contacto.'),
          ),
        ),
      );
  }

  Future<void> _saveMedicalProfile(
    BuildContext context,
    ProfileController ctrl,
  ) async {
    if (!_profileFormKey.currentState!.validate()) return;
    final ok = await ctrl.updateMedicalProfile(
      fullName: _nameCtrl.text,
      bloodType: _bloodType,
      allergies: _allergiesCtrl.text,
      medicalNotes: _notesCtrl.text,
      countdownSeconds: _countdownSeconds,
    );
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Ficha médica guardada de forma segura.'
              : (ctrl.error?.message ?? 'Error al guardar el perfil.'),
        ),
      ),
    );
  }

  Future<void> _showAddContactDialog(
    BuildContext context,
    ProfileController ctrl,
  ) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _AddContactDialog(controller: ctrl),
    );
  }
}

class _AddContactDialog extends StatefulWidget {
  const _AddContactDialog({required this.controller});

  final ProfileController controller;

  @override
  State<_AddContactDialog> createState() => _AddContactDialogState();
}

class _AddContactDialogState extends State<_AddContactDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _relationCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  String? _submitError;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _relationCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nuevo Contacto SOS'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameCtrl,
                enabled: !_isSubmitting,
                decoration: const InputDecoration(
                  labelText: 'Nombre *',
                  hintText: 'Ej. María Pérez',
                ),
                validator: (v) =>
                    Validators.validateName(v, field: 'El nombre'),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _relationCtrl,
                enabled: !_isSubmitting,
                decoration: const InputDecoration(
                  labelText: 'Relación (opcional)',
                  hintText: 'Ej. Madre, Hermano, Pareja',
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phoneCtrl,
                enabled: !_isSubmitting,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Teléfono *',
                  hintText: 'Ej. +573001234567',
                ),
                validator: Validators.validatePhone,
              ),
              if (_submitError != null) ...[
                const SizedBox(height: 10),
                Text(
                  _submitError!,
                  style: const TextStyle(
                    color: AppTheme.emergencyRed,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _isSubmitting
              ? null
              : () async {
                  if (!_formKey.currentState!.validate()) return;
                  setState(() {
                    _isSubmitting = true;
                    _submitError = null;
                  });
                  final err = await widget.controller.addContact(
                    name: _nameCtrl.text,
                    relationship: _relationCtrl.text,
                    phone: _phoneCtrl.text,
                  );
                  if (!mounted) return;
                  if (err != null) {
                    setState(() {
                      _isSubmitting = false;
                      _submitError = err;
                    });
                    return;
                  }
                  if (!context.mounted) return;
                  Navigator.of(context).pop();
                },
          child: _isSubmitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('Guardar'),
        ),
      ],
    );
  }
}
