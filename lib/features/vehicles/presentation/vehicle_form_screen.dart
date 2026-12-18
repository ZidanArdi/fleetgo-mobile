import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/vehicle.dart';
import 'vehicle_providers.dart';

class VehicleFormScreen extends ConsumerStatefulWidget {
  const VehicleFormScreen({super.key, this.vehicleId});

  final int? vehicleId;

  bool get isEditing => vehicleId != null;

  @override
  ConsumerState<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends ConsumerState<VehicleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _plateController = TextEditingController();
  final _brandController = TextEditingController();
  final _modelController = TextEditingController();
  final _yearController = TextEditingController();
  final _typeController = TextEditingController();
  final _capacityController = TextEditingController();
  final _odometerController = TextEditingController(text: '0');
  final _taxExpiryController = TextEditingController();
  final _notesController = TextEditingController();

  String _capacityUnit = 'kg';
  VehicleStatus _status = VehicleStatus.available;
  bool _initialized = false;
  bool _isSaving = false;
  String? _errorMessage;

  static const _capacityUnits = ['kg', 'ton', 'm3', 'liter'];

  @override
  void dispose() {
    _plateController.dispose();
    _brandController.dispose();
    _modelController.dispose();
    _yearController.dispose();
    _typeController.dispose();
    _capacityController.dispose();
    _odometerController.dispose();
    _taxExpiryController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _populateFromVehicle(Vehicle vehicle) {
    if (_initialized) return;
    _initialized = true;
    _plateController.text = vehicle.plateNumber;
    _brandController.text = vehicle.brand;
    _modelController.text = vehicle.model;
    _yearController.text = '${vehicle.year}';
    _typeController.text = vehicle.type;
    _capacityController.text =
        vehicle.capacity == vehicle.capacity.roundToDouble()
        ? '${vehicle.capacity.toInt()}'
        : '${vehicle.capacity}';
    _capacityUnit = _capacityUnits.contains(vehicle.capacityUnit)
        ? vehicle.capacityUnit
        : 'kg';
    _status = vehicle.status;
    _odometerController.text = '${vehicle.odometerKm}';
    _taxExpiryController.text = vehicle.taxExpiryDate ?? '';
    _notesController.text = vehicle.notes ?? '';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isEditing) {
      final vehicleAsync = ref.watch(vehicleDetailProvider(widget.vehicleId!));
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Vehicle')),
        body: vehicleAsync.when(
          loading: () => const AppLoadingView(message: 'Loading vehicle...'),
          error: (err, _) => AppErrorView(message: err.toString()),
          data: (vehicle) {
            if (vehicle == null) {
              return const AppEmptyView(
                title: 'Vehicle not found',
                subtitle: 'Cannot edit a vehicle that does not exist.',
              );
            }
            _populateFromVehicle(vehicle);
            return _buildForm();
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Add Vehicle')),
      body: _buildForm(),
    );
  }

  Widget _buildForm() {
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
          TextFormField(
            controller: _plateController,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Plate Number *',
              hintText: 'e.g. B 9102 FGO',
            ),
            validator: (value) {
              final text = value?.trim() ?? '';
              if (text.length < 3 || text.length > 15) {
                return 'Enter a valid plate number (3-15 characters).';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _brandController,
                  decoration: const InputDecoration(
                    labelText: 'Brand *',
                    hintText: 'e.g. Mitsubishi',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _modelController,
                  decoration: const InputDecoration(
                    labelText: 'Model *',
                    hintText: 'e.g. Fuso Canter',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _yearController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Year *',
                    hintText: 'e.g. 2024',
                  ),
                  validator: (v) {
                    final year = int.tryParse(v?.trim() ?? '');
                    final maxYear = DateTime.now().year + 1;
                    if (year == null || year < 1980 || year > maxYear) {
                      return '1980 - $maxYear';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _typeController,
                  decoration: const InputDecoration(
                    labelText: 'Vehicle Type *',
                    hintText: 'e.g. Box Truck',
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _capacityController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Load Capacity *',
                    hintText: 'e.g. 5000',
                  ),
                  validator: (v) {
                    final val = double.tryParse(v?.trim() ?? '');
                    if (val == null || val <= 0) {
                      return 'Must be > 0';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _capacityUnit,
                  decoration: const InputDecoration(labelText: 'Unit *'),
                  items: [
                    for (final unit in _capacityUnits)
                      DropdownMenuItem(value: unit, child: Text(unit)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _capacityUnit = value);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<VehicleStatus>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Status *'),
                  items: [
                    for (final status in VehicleStatus.values)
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
              const SizedBox(width: 12),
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
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _taxExpiryController,
            decoration: InputDecoration(
              labelText: 'Vehicle Tax Expiry (optional)',
              hintText: 'YYYY-MM-DD',
              suffixIcon: IconButton(
                tooltip: 'Pick tax expiry date',
                icon: const Icon(Icons.calendar_today_outlined),
                onPressed: _pickTaxDate,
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
            controller: _notesController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Notes (optional)',
              hintText: 'Additional vehicle details',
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
                : Text(widget.isEditing ? 'Save Changes' : 'Create Vehicle'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickTaxDate() async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(_taxExpiryController.text.trim()) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 10),
    );
    if (picked != null) {
      final y = picked.year.toString().padLeft(4, '0');
      final m = picked.month.toString().padLeft(2, '0');
      final d = picked.day.toString().padLeft(2, '0');
      _taxExpiryController.text = '$y-$m-$d';
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final input = VehicleInput(
      plateNumber: _plateController.text,
      brand: _brandController.text,
      model: _modelController.text,
      year: int.parse(_yearController.text.trim()),
      type: _typeController.text,
      capacity: double.parse(_capacityController.text.trim()),
      capacityUnit: _capacityUnit,
      status: _status,
      odometerKm: int.parse(_odometerController.text.trim()),
      taxExpiryDate: _taxExpiryController.text,
      notes: _notesController.text,
    );

    try {
      final repo = ref.read(vehicleRepositoryProvider);
      if (widget.isEditing) {
        await repo.updateVehicle(widget.vehicleId!, input);
        invalidateVehicleData(ref, widget.vehicleId);
      } else {
        await repo.createVehicle(input);
        invalidateVehicleData(ref);
      }
      if (mounted) context.pop();
    } catch (error) {
      setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
