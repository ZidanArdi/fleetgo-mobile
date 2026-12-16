import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/driver.dart';
import 'driver_providers.dart';

class DriverFormScreen extends ConsumerStatefulWidget {
  const DriverFormScreen({super.key, this.driverId});

  final int? driverId;

  bool get isEditing => driverId != null;

  @override
  ConsumerState<DriverFormScreen> createState() => _DriverFormScreenState();
}

class _DriverFormScreenState extends ConsumerState<DriverFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressController = TextEditingController();
  final _licenseNumberController = TextEditingController();
  final _licenseExpiryController = TextEditingController();

  String _licenseType = 'SIM B1';
  DriverStatus _status = DriverStatus.available;
  int? _selectedUserId;
  bool _initialized = false;
  bool _isSaving = false;
  String? _errorMessage;

  static const _licenseTypes = ['SIM A', 'SIM B1', 'SIM B2', 'SIM C'];

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _licenseNumberController.dispose();
    _licenseExpiryController.dispose();
    super.dispose();
  }

  void _populateFromDriver(Driver driver) {
    if (_initialized) return;
    _initialized = true;
    _nameController.text = driver.fullName;
    _phoneController.text = driver.phone;
    _addressController.text = driver.address;
    _licenseNumberController.text = driver.licenseNumber;
    _licenseExpiryController.text = driver.licenseExpiry;
    _licenseType = _licenseTypes.contains(driver.licenseType)
        ? driver.licenseType
        : 'SIM B1';
    _status = driver.status;
    _selectedUserId = driver.userId;
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isEditing) {
      final driverAsync = ref.watch(driverDetailProvider(widget.driverId!));
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Driver')),
        body: driverAsync.when(
          loading: () => const AppLoadingView(message: 'Loading driver...'),
          error: (err, _) => AppErrorView(message: err.toString()),
          data: (driver) {
            if (driver == null) {
              return const AppEmptyView(
                title: 'Driver not found',
                subtitle: 'Cannot edit a driver that does not exist.',
              );
            }
            _populateFromDriver(driver);
            return _buildForm(currentDriverUserId: driver.userId);
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Add Driver')),
      body: _buildForm(),
    );
  }

  Widget _buildForm({int? currentDriverUserId}) {
    final userOptionsAsync = ref.watch(
      linkableDriverUsersProvider(currentDriverUserId),
    );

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
            controller: _nameController,
            decoration: const InputDecoration(
              labelText: 'Full Name *',
              hintText: 'e.g. Budi Santoso',
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Name is required' : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Phone Number *',
              hintText: 'e.g. 081234567890',
            ),
            validator: (v) {
              final text = v?.trim() ?? '';
              if (text.length < 8) return 'Enter a valid phone number';
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _addressController,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Address *',
              hintText: 'Driver residential address',
            ),
            validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Address is required' : null,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: _licenseType,
                  decoration: const InputDecoration(
                    labelText: 'License Type *',
                  ),
                  items: [
                    for (final type in _licenseTypes)
                      DropdownMenuItem(value: type, child: Text(type)),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _licenseType = value);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: TextFormField(
                  controller: _licenseNumberController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'License Number *',
                    hintText: 'e.g. SIM-B1-001928',
                  ),
                  validator: (v) {
                    final text = v?.trim() ?? '';
                    if (text.length < 5) return 'Min 5 characters';
                    return null;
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
                  controller: _licenseExpiryController,
                  decoration: InputDecoration(
                    labelText: 'License Expiry *',
                    hintText: 'YYYY-MM-DD',
                    suffixIcon: IconButton(
                      tooltip: 'Pick date',
                      icon: const Icon(Icons.calendar_today_outlined),
                      onPressed: _pickExpiryDate,
                    ),
                  ),
                  validator: (v) {
                    final date = DateTime.tryParse(v?.trim() ?? '');
                    if (date == null) return 'Use YYYY-MM-DD';
                    final now = DateTime.now();
                    final today = DateTime(now.year, now.month, now.day);
                    if (_status != DriverStatus.inactive &&
                        date.isBefore(today)) {
                      return 'License is expired';
                    }
                    return null;
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<DriverStatus>(
                  initialValue: _status,
                  decoration: const InputDecoration(labelText: 'Status *'),
                  items: [
                    for (final status in DriverStatus.values)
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
          userOptionsAsync.when(
            loading: () => const LinearProgressIndicator(),
            error: (_, _) => const SizedBox.shrink(),
            data: (options) {
              return DropdownButtonFormField<int?>(
                initialValue: options.any((o) => o.id == _selectedUserId)
                    ? _selectedUserId
                    : null,
                decoration: const InputDecoration(
                  labelText: 'Linked User Account (optional)',
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('No linked user account'),
                  ),
                  for (final option in options)
                    DropdownMenuItem<int?>(
                      value: option.id,
                      child: Text('${option.fullName} (${option.email})'),
                    ),
                ],
                onChanged: (value) => setState(() => _selectedUserId = value),
              );
            },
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
                : Text(widget.isEditing ? 'Save Changes' : 'Create Driver'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickExpiryDate() async {
    final now = DateTime.now();
    final initial =
        DateTime.tryParse(_licenseExpiryController.text.trim()) ??
        now.add(const Duration(days: 365));
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 15),
    );
    if (picked != null) {
      final y = picked.year.toString().padLeft(4, '0');
      final m = picked.month.toString().padLeft(2, '0');
      final d = picked.day.toString().padLeft(2, '0');
      _licenseExpiryController.text = '$y-$m-$d';
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final input = DriverInput(
      userId: _selectedUserId,
      fullName: _nameController.text,
      phone: _phoneController.text,
      address: _addressController.text,
      licenseNumber: _licenseNumberController.text,
      licenseType: _licenseType,
      licenseExpiry: _licenseExpiryController.text.trim(),
      status: _status,
    );

    try {
      final repo = ref.read(driverRepositoryProvider);
      if (widget.isEditing) {
        await repo.updateDriver(widget.driverId!, input);
        invalidateDriverData(ref, widget.driverId);
      } else {
        await repo.createDriver(input);
        invalidateDriverData(ref);
      }
      if (mounted) context.pop();
    } catch (error) {
      setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
