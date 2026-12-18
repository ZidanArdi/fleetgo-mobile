import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_shell_scaffold.dart';
import '../../../core/widgets/state_views.dart';
import '../../drivers/presentation/driver_providers.dart';
import '../../vehicles/presentation/vehicle_providers.dart';
import '../data/report_pdf_exporter.dart';
import '../domain/report_models.dart';
import 'report_providers.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  bool _isExporting = false;

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(reportFilterProvider);
    final reportAsync = ref.watch(operationalReportProvider);

    return AppShellScaffold(
      currentModule: AppModule.reports,
      actions: [
        IconButton(
          tooltip: 'Export PDF',
          icon: _isExporting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.picture_as_pdf_outlined),
          onPressed: (_isExporting || reportAsync.value == null)
              ? null
              : () => _exportPdf(reportAsync.value!),
        ),
        IconButton(
          tooltip: 'Refresh Report',
          icon: const Icon(Icons.refresh),
          onPressed: () => ref.invalidate(operationalReportProvider),
        ),
      ],
      body: Column(
        children: [
          Container(
            color: AppColors.surface,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final type in ReportType.values) ...[
                        ChoiceChip(
                          label: Text(type.label.replaceFirst(' Report', '')),
                          selected: filter.type == type,
                          onSelected: (_) => ref
                              .read(reportFilterProvider.notifier)
                              .setType(type),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      if (filter.type.supportsDateFilter) ...[
                        ActionChip(
                          avatar: const Icon(Icons.date_range, size: 16),
                          label: Text(
                            filter.startDate.isEmpty
                                ? 'From Date'
                                : 'From: ${filter.startDate}',
                          ),
                          onPressed: () => _pickDate(isStart: true),
                        ),
                        const SizedBox(width: 8),
                        ActionChip(
                          avatar: const Icon(Icons.event, size: 16),
                          label: Text(
                            filter.endDate.isEmpty
                                ? 'To Date'
                                : 'To: ${filter.endDate}',
                          ),
                          onPressed: () => _pickDate(isStart: false),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (filter.type.supportsVehicleFilter ||
                          filter.type.supportsDriverFilter)
                        ActionChip(
                          avatar: const Icon(Icons.tune, size: 16),
                          label: Text(
                            (filter.vehicleId != null ||
                                    filter.driverId != null)
                                ? 'Entity Filtered'
                                : 'Entity Filter',
                          ),
                          onPressed: () => _showEntityFilterSheet(filter),
                        ),
                      if (filter.startDate.isNotEmpty ||
                          filter.endDate.isNotEmpty ||
                          filter.vehicleId != null ||
                          filter.driverId != null) ...[
                        const SizedBox(width: 8),
                        TextButton(
                          onPressed: () => ref
                              .read(reportFilterProvider.notifier)
                              .clearFilters(),
                          child: const Text('Reset'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: AppColors.border),
          Expanded(
            child: reportAsync.when(
              loading: () =>
                  const AppLoadingView(message: 'Generating SQLite report...'),
              error: (err, _) => AppErrorView(
                message: err.toString(),
                onRetry: () => ref.invalidate(operationalReportProvider),
              ),
              data: (report) => RefreshIndicator(
                color: AppColors.emerald,
                onRefresh: () => ref.refresh(operationalReportProvider.future),
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      color: AppColors.navy,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    report.title,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${report.filterSummary} • Offline SQLite',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 42),
                              ),
                              onPressed: _isExporting
                                  ? null
                                  : () => _exportPdf(report),
                              icon: const Icon(
                                Icons.picture_as_pdf_outlined,
                                size: 18,
                              ),
                              label: const Text('PDF'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final metric in report.summaryMetrics)
                          SizedBox(
                            width: 165,
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(12),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      metric.label,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      metric.value,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.navy,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (report.chartSeries.isNotEmpty) ...[
                      const SizedBox(height: 14),
                      _ReportBarChartCard(
                        title: report.chartTitle,
                        series: report.chartSeries,
                      ),
                    ],
                    const SizedBox(height: 14),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Records (${report.recordCount})',
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            const SizedBox(height: 10),
                            if (report.rows.isEmpty)
                              const Padding(
                                padding: EdgeInsets.symmetric(vertical: 16),
                                child: Text(
                                  'No records matched the selected filter.',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              )
                            else
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: DataTable(
                                  headingRowColor: WidgetStateProperty.all(
                                    AppColors.background,
                                  ),
                                  columns: [
                                    for (final col in report.columns)
                                      DataColumn(
                                        label: Text(
                                          col,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.navy,
                                          ),
                                        ),
                                      ),
                                  ],
                                  rows: [
                                    for (final row in report.rows)
                                      DataRow(
                                        cells: [
                                          for (final cell in row)
                                            DataCell(Text(cell)),
                                        ],
                                      ),
                                  ],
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
        ],
      ),
    );
  }

  Future<void> _pickDate({required bool isStart}) async {
    final filter = ref.read(reportFilterProvider);
    final current = isStart ? filter.startDate : filter.endDate;
    final initial = DateTime.tryParse(current) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    final formatted = AppFormatters.formatDateInput(picked);
    if (isStart) {
      ref.read(reportFilterProvider.notifier).setStartDate(formatted);
    } else {
      ref.read(reportFilterProvider.notifier).setEndDate(formatted);
    }
  }

  Future<void> _showEntityFilterSheet(ReportFilter filter) async {
    final vehicles = filter.type.supportsVehicleFilter
        ? await ref
              .read(vehicleRepositoryProvider)
              .fetchVehicles(includeArchived: true)
        : const [];
    final drivers = filter.type.supportsDriverFilter
        ? await ref
              .read(driverRepositoryProvider)
              .fetchDrivers(includeArchived: true)
        : const [];
    if (!mounted) return;

    var selectedVehicleId = filter.vehicleId;
    var selectedDriverId = filter.driverId;

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) => Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Filter Report', style: Theme.of(ctx).textTheme.titleMedium),
              if (filter.type.supportsVehicleFilter) ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<int?>(
                  initialValue: selectedVehicleId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Vehicle'),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('All vehicles'),
                    ),
                    for (final v in vehicles)
                      DropdownMenuItem<int?>(
                        value: v.id,
                        child: Text(
                          '${v.plateNumber} • ${v.brand} ${v.model}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (val) =>
                      setSheetState(() => selectedVehicleId = val),
                ),
              ],
              if (filter.type.supportsDriverFilter) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<int?>(
                  initialValue: selectedDriverId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Driver'),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('All drivers'),
                    ),
                    for (final d in drivers)
                      DropdownMenuItem<int?>(
                        value: d.id,
                        child: Text(
                          d.fullName,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                  onChanged: (val) =>
                      setSheetState(() => selectedDriverId = val),
                ),
              ],
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () {
                  ref
                      .read(reportFilterProvider.notifier)
                      .setVehicleId(selectedVehicleId);
                  ref
                      .read(reportFilterProvider.notifier)
                      .setDriverId(selectedDriverId);
                  Navigator.of(ctx).pop();
                },
                child: const Text('Apply Filter'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _exportPdf(OperationalReport report) async {
    setState(() => _isExporting = true);
    try {
      final bytes = await ReportPdfExporter.buildPdfBytes(report);
      await Printing.layoutPdf(
        name:
            'FleetGo_${report.type.value}_${AppFormatters.formatDateInput(DateTime.now())}.pdf',
        onLayout: (_) async => bytes,
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: AppColors.danger,
            content: Text('PDF export failed: $error'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }
}

class _ReportBarChartCard extends StatelessWidget {
  const _ReportBarChartCard({required this.title, required this.series});

  final String title;
  final List<ReportChartPoint> series;

  @override
  Widget build(BuildContext context) {
    final maxValue = series.fold<double>(
      0,
      (prev, item) => math.max(prev, item.value),
    );
    final effectiveMaxY = maxValue <= 0 ? 4.0 : maxValue * 1.2;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 16),
            SizedBox(
              height: 190,
              child: BarChart(
                BarChartData(
                  maxY: effectiveMaxY,
                  alignment: BarChartAlignment.spaceAround,
                  gridData: const FlGridData(
                    show: true,
                    drawVerticalLine: false,
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(),
                    rightTitles: const AxisTitles(),
                    leftTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 44,
                        getTitlesWidget: (value, meta) => Text(
                          _compactNumber(value),
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        reservedSize: 32,
                        getTitlesWidget: (value, meta) {
                          final idx = value.toInt();
                          if (idx < 0 || idx >= series.length) {
                            return const SizedBox.shrink();
                          }
                          final label = series[idx].label;
                          final short = label.length > 10
                              ? '${label.substring(0, 9)}…'
                              : label;
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              short,
                              style: const TextStyle(
                                fontSize: 10,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  barGroups: [
                    for (var i = 0; i < series.length; i++)
                      BarChartGroupData(
                        x: i,
                        barRods: [
                          BarChartRodData(
                            toY: series[i].value,
                            color: i.isEven
                                ? AppColors.emerald
                                : AppColors.navy,
                            width: 20,
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(6),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _compactNumber(double value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(0)}k';
    }
    return value.toInt().toString();
  }
}
