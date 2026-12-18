import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/state_views.dart';
import '../../trips/presentation/trip_providers.dart';
import '../../vehicles/domain/vehicle.dart';
import '../../vehicles/presentation/vehicle_providers.dart';
import '../domain/expense.dart';
import 'expense_providers.dart';

class ExpenseFormScreen extends ConsumerStatefulWidget {
  const ExpenseFormScreen({super.key, this.expenseId});

  final int? expenseId;

  bool get isEditing => expenseId != null;

  @override
  ConsumerState<ExpenseFormScreen> createState() => _ExpenseFormScreenState();
}

class _ExpenseFormScreenState extends ConsumerState<ExpenseFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _dateController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _receiptRefController = TextEditingController();

  ExpenseCategory _category = ExpenseCategory.toll;
  int? _selectedVehicleId;
  int? _selectedTripId;
  bool _initialized = false;
  bool _isSaving = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    if (!widget.isEditing) {
      _dateController.text = AppFormatters.formatDateInput(DateTime.now());
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _dateController.dispose();
    _descriptionController.dispose();
    _receiptRefController.dispose();
    super.dispose();
  }

  void _populateFromExpense(Expense expense) {
    if (_initialized) return;
    _initialized = true;
    _category = expense.category;
    _selectedVehicleId = expense.vehicleId;
    _selectedTripId = expense.tripId;
    _amountController.text = expense.amount == expense.amount.roundToDouble()
        ? '${expense.amount.toInt()}'
        : '${expense.amount}';
    _dateController.text = AppFormatters.shortDate(expense.expenseDate);
    _descriptionController.text = expense.description ?? '';
    _receiptRefController.text = expense.receiptRef ?? '';
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isEditing) {
      final expenseAsync = ref.watch(expenseDetailProvider(widget.expenseId!));
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Expense')),
        body: expenseAsync.when(
          loading: () => const AppLoadingView(message: 'Loading expense...'),
          error: (err, _) => AppErrorView(message: err.toString()),
          data: (expense) {
            if (expense == null) {
              return const AppEmptyView(
                title: 'Expense not found',
                subtitle: 'Cannot edit an expense that does not exist.',
              );
            }
            _populateFromExpense(expense);
            return _buildForm();
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Record Expense')),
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
          DropdownButtonFormField<ExpenseCategory>(
            initialValue: _category,
            decoration: const InputDecoration(labelText: 'Category *'),
            items: [
              for (final cat in ExpenseCategory.values)
                DropdownMenuItem(value: cat, child: Text(cat.label)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _category = value);
            },
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextFormField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Amount (Rp) *',
                    hintText: 'e.g. 150000',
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
                  controller: _dateController,
                  decoration: InputDecoration(
                    labelText: 'Expense Date *',
                    hintText: 'YYYY-MM-DD',
                    suffixIcon: IconButton(
                      tooltip: 'Pick date',
                      icon: const Icon(Icons.calendar_today_outlined),
                      onPressed: _pickDate,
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
            ],
          ),
          const SizedBox(height: 12),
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
              return DropdownButtonFormField<int?>(
                initialValue: selectable.any((v) => v.id == _selectedVehicleId)
                    ? _selectedVehicleId
                    : null,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Vehicle (optional)',
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('General / Not linked to a vehicle'),
                  ),
                  for (final v in selectable)
                    DropdownMenuItem<int?>(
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
                    if (value != null && _selectedTripId != null) {
                      final trips = tripsAsync.value ?? const [];
                      final matched = trips
                          .where((t) => t.id == _selectedTripId)
                          .firstOrNull;
                      if (matched != null && matched.vehicleId != value) {
                        _selectedTripId = null;
                      }
                    }
                  });
                },
              );
            },
          ),
          const SizedBox(height: 12),
          tripsAsync.when(
            loading: () => const SizedBox.shrink(),
            error: (_, _) => const SizedBox.shrink(),
            data: (trips) {
              final filteredTrips = _selectedVehicleId == null
                  ? trips
                  : trips
                        .where((t) => t.vehicleId == _selectedVehicleId)
                        .toList();
              return DropdownButtonFormField<int?>(
                initialValue: filteredTrips.any((t) => t.id == _selectedTripId)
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
                  for (final t in filteredTrips)
                    DropdownMenuItem<int?>(
                      value: t.id,
                      child: Text(
                        '${t.tripCode} • ${t.origin} → ${t.destination}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (value) {
                  setState(() {
                    _selectedTripId = value;
                    if (value != null && _selectedVehicleId == null) {
                      final selectedTrip = filteredTrips
                          .where((t) => t.id == value)
                          .firstOrNull;
                      if (selectedTrip != null) {
                        _selectedVehicleId = selectedTrip.vehicleId;
                      }
                    }
                  });
                },
              );
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _receiptRefController,
            decoration: const InputDecoration(
              labelText: 'Receipt / Reference No. (optional)',
              hintText: 'e.g. RCP-2026-014',
            ),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _descriptionController,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Description / Supporting Notes',
              hintText: 'Toll gate, parking receipt, or trip expense details',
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
                : Text(widget.isEditing ? 'Save Changes' : 'Save Expense'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(_dateController.text.trim()) ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 5),
    );
    if (picked != null) {
      _dateController.text = AppFormatters.formatDateInput(picked);
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });

    final input = ExpenseInput(
      vehicleId: _selectedVehicleId,
      tripId: _selectedTripId,
      category: _category,
      amount: double.parse(_amountController.text.trim()),
      expenseDate: _dateController.text.trim(),
      description: _descriptionController.text,
      receiptRef: _receiptRefController.text,
    );

    try {
      final repo = ref.read(expenseRepositoryProvider);
      if (widget.isEditing) {
        await repo.updateExpense(widget.expenseId!, input);
        invalidateExpenseData(ref, widget.expenseId);
      } else {
        await repo.createExpense(input);
        invalidateExpenseData(ref);
      }
      if (mounted) context.pop();
    } catch (error) {
      setState(() => _errorMessage = error.toString());
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
