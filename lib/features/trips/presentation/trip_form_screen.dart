import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/state_views.dart';
import '../../drivers/domain/driver.dart';
import '../../vehicles/domain/vehicle.dart';
import '../domain/trip.dart';
import 'trip_providers.dart';

class TripFormScreen extends ConsumerStatefulWidget {
  const TripFormScreen({super.key, this.tripId});

  final int? tripId;

  bool get isEditing => tripId != null;

  @override
  ConsumerState<TripFormScreen> createState() => _TripFormScreenState();
}

class _TripFormScreenState extends ConsumerState<TripFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _originController = TextEditingController();
  final _destinationController = TextEditingController();
  final _scheduledAtController = TextEditingController();
  final _startOdoController = TextEditingController();
  final _notesController = TextEditingController();

  int? _selectedVehicleId;
  int? _selectedDriverId;
  bool _initialized = false;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (!widget.isEditing) {
      final now = DateTime.now().add(const Duration(hours: 1));
      _scheduledAtController.text = _formatDateTime(now);
    }
  }

  @override
  void dispose() {
    _originController.dispose();
    _destinationController.dispose();
    _scheduledAtController.dispose();
    _startOdoController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _populateFromTrip(Trip trip) {
    if (_initialized) return;
    _initialized = true;
    _selectedVehicleId = trip.vehicleId;
    _selectedDriverId = trip.driverId;
    _originController.text = trip.origin;
    _destinationController.text = trip.destination;
    _scheduledAtController.text = trip.scheduledAt.length >= 16
        ? trip.scheduledAt.substring(0, 16).replaceFirst('T', ' ')
        : trip.scheduledAt;
    _startOdoController.text = trip.startOdometer?.toString() ?? '';
    _notesController.text = trip.notes ?? '';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isEditing) {
      final tripAsync = ref.watch(tripDetailProvider(widget.tripId!));
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Trip')),
        body: tripAsync.when(
          loading: () => const AppLoadingView(message: 'Loading trip...'),
          error: (err, _) => AppErrorView(message: err.toString()),
          data: (trip) {
            if (trip == null) {
              return const AppEmptyView(
                title: 'Trip not found',
                subtitle: 'Cannot edit a trip that does not exist.',
              );
            }
            _populateFromTrip(trip);
            return _buildForm();
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Schedule Trip')),
      body: _buildForm(),
    );
  }

  Widget _buildForm() {
    final vehiclesAsync = ref.watch(assignableVehiclesProvider(widget.tripId));
    final driversAsync = ref.watch(assignableDriversProvider(widget.tripId));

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
            data: (List<Vehicle> vehicles) {
              if (vehicles.isEmpty) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'No eligible vehicles available for assignment.',
                      style: TextStyle(color: AppColors.warning),
                    ),
                  ),
                );
              }
              return DropdownButtonFormField<int>(
                initialValue: vehicles.any((v) => v.id == _selectedVehicleId)
                    ? _selectedVehicleId
                    : null,
                decoration: const InputDecoration(labelText: 'Vehicle *'),
                items: [
                  for (final v in vehicles)
                    DropdownMenuItem(
                      value: v.id,
                      child: Text(
                        '${v.plateNumber} • ${v.brand} ${v.model} (${v.odometerKm} km)',
                      ),
                    ),
                ],
                onChanged: (value) {
                  setState(() => _selectedVehicleId = value);
                  if (value != null && _startOdoController.text.isEmpty) {
                    final selected = vehicles.firstWhere((v) => v.id == value);
                    _startOdoController.text = '${selected.odometerKm}';
                  }
                },
                validator: (v) => v == null ? 'Select a vehicle' : null,
              );
            },
          ),
          const SizedBox(height: 12),
          driversAsync.when(
            loading: () => const LinearProgressIndicator(),
            error: (err, _) => Text('Failed to load drivers: $err'),
            data: (List<Driver> drivers) {
              if (drivers.isEmpty) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(12),
                    child: Text(
                      'No eligible drivers available for assignment.',
                      style: TextStyle(color: AppColors.warning),
                    ),
                  ),
                );
              }
              return DropdownButtonFormField<int>(
                initialValue: drivers.any((d) => d.id == _selectedDriverId)
                    ? _selectedDriverId
                    : null,
                decoration: const InputDecoration(labelText: 'Driver *'),
                items: [
                  for (final d in drivers)
                    DropdownMenuItem(
                      value: d.id,
                      child: Text('${d.fullName} • ${d.licenseType}'),
                    ),
                ],
                onChanged: (value) => setState(() => _selectedDriverId = value),
                validator: (v) => v == null ? 'Select a driver' : null,
              );
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _originController,
            decoration: const InputDecoration(
              labelText: 'Origin *',
              hintText: 'e.g. Jakarta Hub',
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Origin is required' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _destinationController,
            decoration: const InputDecoration(
              labelText: 'Destination *',
              hintText: 'e.g. Bandung Warehouse',
            ),
            validator: (v) => (v == null || v.trim().isEmpty)
                ? 'Destination is required'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _scheduledAtController,
            decoration: InputDecoration(
              labelText: 'Scheduled Departure *',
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
          const SizedBox(height: 12),
          TextFormField(
            controller: _startOdoController,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Start Odometer (km)',
              hintText: 'Optional; defaults to vehicle odometer',
            ),
            validator: (v) {
              if (v == null || v.trim().isEmpty) return null;
              final val = int.tryParse(v.trim());
              if (val == null || val < 0) return 'Must be >= 0';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _notesController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Notes (optional)',
              hintText: 'Cargo or dispatch instructions',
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
                : Text(widget.isEditing ? 'Save Changes' : 'Schedule Trip'),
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
    final time = pickedTime ?? const TimeOfDay(hour: 8, minute: 0);
    final dt = DateTime(
      pickedDate.year,
      pickedDate.month,
      pickedDate.day,
      time.hour,
      time.minute,
    );
    _scheduledAtController.text = _formatDateTime(dt);
  }

  String _formatDateTime(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $h:$min';
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedVehicleId == null || _selectedDriverId == null) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final scheduledIso = _scheduledAtController.text.trim().replaceFirst(
      ' ',
      'T',
    );
    final startOdo = _startOdoController.text.trim().isEmpty
        ? null
        : int.parse(_startOdoController.text.trim());

    final input = TripInput(
      vehicleId: _selectedVehicleId!,
      driverId: _selectedDriverId!,
      origin: _originController.text,
      destination: _destinationController.text,
      scheduledAt: scheduledIso,
      startOdometer: startOdo,
      notes: _notesController.text,
    );

    try {
      final repo = ref.read(tripRepositoryProvider);
      if (widget.isEditing) {
        await repo.updateTrip(widget.tripId!, input);
        invalidateTripData(ref, widget.tripId);
      } else {
        await repo.createTrip(input);
        invalidateTripData(ref);
      }
      if (mounted) context.pop();
    } catch (error) {
      setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
