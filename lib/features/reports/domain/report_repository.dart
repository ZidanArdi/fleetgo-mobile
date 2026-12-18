import 'report_models.dart';

abstract interface class ReportRepository {
  Future<OperationalReport> generateReport(ReportFilter filter);
}
