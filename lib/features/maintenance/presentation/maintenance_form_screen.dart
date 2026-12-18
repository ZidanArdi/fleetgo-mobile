import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/state_views.dart';
import '../../vehicles/domain/vehicle.dart';
import '../../vehicles/presentation/vehicle_providers.dart';
import '../domain/maintenance_record.dart';
import 'maintenance_providers.dart';

class MaintenanceFormScreen extends ConsumerStatefulWidget {
  const MaintenanceFormScreen({super.key, this.recordId});

  final int? recordId;

  bool get isEditing => recordId != null;

  @override
  ConsumerState<MaintenanceFormScreen> createState() =>
      _MaintenanceFormScreenState();
}

class _MaintenanceFormScreenState extends ConsumerState<MaintenanceFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _serviceTypeController = TextEditingController();
  final _serviceDateController = TextEditingController();
  final _odometerController = TextEditingController();
  final _workshopController = TextEditingController();
  final _nextServiceDateController = TextEditingController();
  final _costController = TextEditingController(text: '0');
  final _descriptionController = TextEditingController();

  int? _selectedVehicleId;
  MaintenanceStatus _status = MaintenanceStatus.scheduled;
  bool _initialized = false;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (!widget.isEditing) {
      _serviceDateController.text = AppFormatters.formatDateInput(
        DateTime.now(),
      );
    }
  }

  @override
  void dispose() {
    _serviceTypeController.dispose();
    _serviceDateController.dispose();
    _odometerController.dispose();
    _workshopController.dispose();
    _nextServiceDateController.dispose();
    _costController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _populateFromRecord(MaintenanceRecord record) {
    if (_initialized) return;
    _initialized = true;
    _selectedVehicleId = record.vehicleId;
    _serviceTypeController.text = record.serviceType;
    _serviceDateController.text = AppFormatters.shortDate(record.serviceDate);
    _odometerController.text = '${record.odometerKm}';
    _workshopController.text = record.workshop ?? '';
    _nextServiceDateController.text = record.nextServiceDate != null
        ? AppFormatters.shortDate(record.nextServiceDate!)
        : '';
    _costController.text = record.cost == record.cost.roundToDouble()
        ? '${record.cost.toInt()}'
        : '${record.cost}';
    _descriptionController.text = record.description ?? '';
    _status = record.status;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isEditing) {
      final recordAsync = ref.watch(
        maintenanceDetailProvider(widget.recordId!),
      );
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Maintenance')),
        body: recordAsync.when(
          loading: () =>
              const AppLoadingView(message: 'Loading maintenance...'),
          error: (err, _) => AppErrorView(message: err.toString()),
          data: (record) {
            if (record == null) {
              return const AppEmptyView(
                title: 'Record not found',
                subtitle:
                    'Cannot edit a maintenance record that does not exist.',
              );
            }
            _populateFromRecord(record);
            return _buildForm();
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Record Maintenance')),
      body: _buildForm(),
    );
  }

  Widget _buildForm() {
    final vehiclesAsync = ref.watch(vehiclesOptionsProvider(widget.isEditing));

    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.danger.withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                _errorMessage!,
                style: const TextStyle(color: AppColors.danger),
              ),
            ),
            const SizedBox(height: 14),
          ],
          vehiclesAsync.when(
            loading: () => const LinearProgressIndicator(),
            error: (err, _) => Text('Failed to load vehicles: $err'),
            data: (vehicles) {
              final selectable = vehicles
                  .where(
                    (v) =>
                        v.id == _selectedVehicleId ||
                        (!v.isArchived && v.status != VehicleStatus.inactive),
                  )
                  .toList();
              return DropdownButtonFormField<int>(
                initialValue: selectable.any((v) => v.id == _selectedVehicleId)
                    ? _selectedVehicleId
                    : null,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Vehicle *'),
                items: [
                  for (final v in selectable)
                    DropdownMenuItem(
                      value: v.id,
                      child: Text(
                        '${v.plateNumber} • ${v.brand} ${v.model} (${v.status.label})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  setState(() => _selectedVehicleId = value);
                  if (value != null && _odometerController.text.isEmpty) {
                    final selected = selectable.firstWhere(
                      (v) => v.id == value,
                    );
                    _odometerController.text = '${selected.odometerKm}';
                  }
                },
                validator: (v) => v == null ? 'Select a vehicle' : null,
              );
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _serviceTypeController,
            decoration: const InputDecoration(
              labelText: 'Service Type *',
              hintText: 'e.g. Oil Change, Brake Overhaul',
            ),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Service type is required'
                : null,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _serviceDateController,
                  decoration: InputDecoration(
                    labelText: 'Service Date *',
                    hintText: 'YYYY-MM-DD',
                    suffixIcon: IconButton(
                      tooltip: 'Pick date',
                      icon: const Icon(Icons.calendar_today_outlined),
                      onPressed: () => _pickDate(_serviceDateController),
                    ),
                  ),
                  validator: (v) {
                    if (DateTime.tryParse(v?.trim() ?? '') == null) {
                      return 'Use YYYY-MM-DD';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<MaintenanceStatus>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Status *'),
                  items: [
                    for (final status in MaintenanceStatus.values)
                      DropdownMenuItem(
                        value: status,
                        child: Text(status.label),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _status = value);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _odometerController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Odometer (km) *',
                  ),
                  validator: (v) {
                    final val = int.tryParse(v?.trim() ?? '');
                    if (val == null || val < 0) return 'Must be >= 0';
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _costController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Cost (Rp) *',
                    hintText: 'e.g. 750000',
                  ),
                  validator: (v) {
                    final val = double.tryParse(v?.trim() ?? '');
                    if (val == null || val < 0) return 'Must be >= 0';
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _workshopController,
            decoration: const InputDecoration(
              labelText: 'Workshop / Vendor',
              hintText: 'e.g. Bengkel Resmi Hino',
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _nextServiceDateController,
            decoration: InputDecoration(
              labelText: 'Next Service Date (optional)',
              hintText: 'YYYY-MM-DD',
              suffixIcon: IconButton(
                tooltip: 'Pick date',
                icon: const Icon(Icons.event_available_outlined),
                onPressed: () => _pickDate(_nextServiceDateController),
              ),
            ),
            validator: (v) {
              final text = v?.trim() ?? '';
              if (text.isEmpty) return null;
              if (DateTime.tryParse(text) == null) return 'Use YYYY-MM-DD';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _descriptionController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Description / Notes',
              hintText: 'Parts replaced or technician remarks',
            ),
          ),
          const SizedBox(height: 22),
          FilledButton(
            onPressed: _isSaving ? null : _submit,
            child: _isSaving
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(widget.isEditing ? 'Save Changes' : 'Save Maintenance'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate(TextEditingController controller) async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(controller.text.trim()) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) {
      controller.text = AppFormatters.formatDateInput(picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedVehicleId == null) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final input = MaintenanceInput(
      vehicleId: _selectedVehicleId!,
      serviceType: _serviceTypeController.text,
      description: _descriptionController.text,
      serviceDate: _serviceDateController.text.trim(),
      odometerKm: int.parse(_odometerController.text.trim()),
      workshop: _workshopController.text,
      nextServiceDate: _nextServiceDateController.text.trim().isEmpty
          ? null
          : _nextServiceDateController.text.trim(),
      cost: double.parse(_costController.text.trim()),
      status: _status,
    );

    try {
      final repo = ref.read(maintenanceRepositoryProvider);
      if (widget.isEditing) {
        await repo.updateRecord(widget.recordId!, input);
        invalidateMaintenanceData(ref, widget.recordId);
      } else {
        await repo.createRecord(input);
        invalidateMaintenanceData(ref);
      }
      if (mounted) context.pop();
    } catch (error) {
      setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
