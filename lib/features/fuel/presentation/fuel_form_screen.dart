import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/state_views.dart';
import '../../trips/presentation/trip_providers.dart';
import '../../vehicles/domain/vehicle.dart';
import '../../vehicles/presentation/vehicle_providers.dart';
import '../domain/fuel_transaction.dart';
import 'fuel_providers.dart';

class FuelFormScreen extends ConsumerStatefulWidget {
  const FuelFormScreen({super.key, this.transactionId});

  final int? transactionId;

  bool get isEditing => transactionId != null;

  @override
  ConsumerState<FuelFormScreen> createState() => _FuelFormScreenState();
}

class _FuelFormScreenState extends ConsumerState<FuelFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _litersController = TextEditingController();
  final _priceController = TextEditingController();
  final _odometerController = TextEditingController();
  final _filledAtController = TextEditingController();
  final _notesController = TextEditingController();

  int? _selectedVehicleId;
  int? _selectedTripId;
  String _fuelType = FuelTransaction.fuelTypes.first;
  bool _initialized = false;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (!widget.isEditing) {
      _filledAtController.text = AppFormatters.formatDateTimeInput(
        DateTime.now(),
      );
    }
    _litersController.addListener(_onAmountInputsChanged);
    _priceController.addListener(_onAmountInputsChanged);
  }

  void _onAmountInputsChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _litersController.removeListener(_onAmountInputsChanged);
    _priceController.removeListener(_onAmountInputsChanged);
    _litersController.dispose();
    _priceController.dispose();
    _odometerController.dispose();
    _filledAtController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  double get _previewTotalCost {
    final liters = double.tryParse(_litersController.text.trim()) ?? 0;
    final price = double.tryParse(_priceController.text.trim()) ?? 0;
    if (liters <= 0 || price <= 0) return 0;
    return liters * price;
  }

  void _populateFromTransaction(FuelTransaction tx) {
    if (_initialized) return;
    _initialized = true;
    _selectedVehicleId = tx.vehicleId;
    _selectedTripId = tx.tripId;
    _fuelType = FuelTransaction.fuelTypes.contains(tx.fuelType)
        ? tx.fuelType
        : FuelTransaction.fuelTypes.first;
    _litersController.text = tx.liters == tx.liters.roundToDouble()
        ? '${tx.liters.toInt()}'
        : '${tx.liters}';
    _priceController.text = tx.pricePerLiter == tx.pricePerLiter.roundToDouble()
        ? '${tx.pricePerLiter.toInt()}'
        : '${tx.pricePerLiter}';
    _odometerController.text = '${tx.odometerKm}';
    _filledAtController.text = AppFormatters.shortDateTime(tx.filledAt);
    _notesController.text = tx.notes ?? '';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isEditing) {
      final txAsync = ref.watch(fuelDetailProvider(widget.transactionId!));
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Fuel Transaction')),
        body: txAsync.when(
          loading: () =>
              const AppLoadingView(message: 'Loading fuel transaction...'),
          error: (err, _) => AppErrorView(message: err.toString()),
          data: (tx) {
            if (tx == null) {
              return const AppEmptyView(
                title: 'Transaction not found',
                subtitle: 'Cannot edit a fuel transaction that does not exist.',
              );
            }
            _populateFromTransaction(tx);
            return _buildForm();
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Log Fuel Refill')),
      body: _buildForm(),
    );
  }

  Widget _buildForm() {
    final vehiclesAsync = ref.watch(vehiclesOptionsProvider(widget.isEditing));
    final tripsAsync = ref.watch(tripOptionsProvider);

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
                        '${v.plateNumber} • ${v.brand} ${v.model}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedVehicleId = value;
                    _selectedTripId = null;
                  });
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
          tripsAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (trips) {
              final vehicleTrips = _selectedVehicleId == null
                  ? trips
                  : trips
                        .where((t) => t.vehicleId == _selectedVehicleId)
                        .toList();
              return DropdownButtonFormField<int?>(
                initialValue: vehicleTrips.any((t) => t.id == _selectedTripId)
                    ? _selectedTripId
                    : null,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Related Trip (optional)',
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('No trip linked'),
                  ),
                  for (final t in vehicleTrips)
                    DropdownMenuItem<int?>(
                      value: t.id,
                      child: Text(
                        '${t.tripCode} • ${t.origin} → ${t.destination}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) => setState(() => _selectedTripId = value),
              );
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _fuelType,
            decoration: const InputDecoration(labelText: 'Fuel Type *'),
            items: [
              for (final type in FuelTransaction.fuelTypes)
                DropdownMenuItem(value: type, child: Text(type)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _fuelType = value);
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _litersController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Liters *',
                    hintText: 'e.g. 45',
                  ),
                  validator: (v) {
                    final val = double.tryParse(v?.trim() ?? '');
                    if (val == null || val <= 0) return 'Must be > 0';
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _priceController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Price / Liter (Rp) *',
                    hintText: 'e.g. 14000',
                  ),
                  validator: (v) {
                    final val = double.tryParse(v?.trim() ?? '');
                    if (val == null || val <= 0) return 'Must be > 0';
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.emeraldLight.withValues(alpha: 0.45),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.emerald.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Calculated Total Cost',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.navy,
                  ),
                ),
                Text(
                  AppFormatters.currency(_previewTotalCost),
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.emerald,
                  ),
                ),
              ],
            ),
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
                  controller: _filledAtController,
                  decoration: InputDecoration(
                    labelText: 'Refill Date & Time *',
                    hintText: 'YYYY-MM-DD HH:MM',
                    suffixIcon: IconButton(
                      tooltip: 'Pick date & time',
                      icon: const Icon(Icons.calendar_today_outlined),
                      onPressed: _pickDateTime,
                    ),
                  ),
                  validator: (v) {
                    final normalized = (v?.trim() ?? '').replaceFirst(' ', 'T');
                    if (DateTime.tryParse(normalized) == null) {
                      return 'Use YYYY-MM-DD HH:MM';
                    }
                    return null;
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notesController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Notes (optional)',
              hintText: 'Gas station location or receipt remarks',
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
                : Text(widget.isEditing ? 'Save Changes' : 'Save Fuel Log'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDateTime() async {
    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 5),
    );
    if (pickedDate == null || !mounted) return;
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(now),
    );
    final time = pickedTime ?? TimeOfDay.fromDateTime(now);
    final dt = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      time.hour,
      time.minute,
    );
    _filledAtController.text = AppFormatters.formatDateTimeInput(dt);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedVehicleId == null) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final filledIso = _filledAtController.text.trim().replaceFirst(' ', 'T');
    final input = FuelTransactionInput(
      vehicleId: _selectedVehicleId!,
      tripId: _selectedTripId,
      fuelType: _fuelType,
      liters: double.parse(_litersController.text.trim()),
      pricePerLiter: double.parse(_priceController.text.trim()),
      odometerKm: int.parse(_odometerController.text.trim()),
      filledAt: filledIso,
      notes: _notesController.text,
    );

    try {
      final repo = ref.read(fuelRepositoryProvider);
      if (widget.isEditing) {
        await repo.updateTransaction(widget.transactionId!, input);
        invalidateFuelData(ref, widget.transactionId);
      } else {
        await repo.createTransaction(input);
        invalidateFuelData(ref);
      }
      if (mounted) context.pop();
    } catch (error) {
      setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
