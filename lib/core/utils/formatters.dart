import 'package:intl/intl.dart';

class AppFormatters {
  const AppFormatters._();

  static final NumberFormat _currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  static final NumberFormat _numberFormat = NumberFormat.decimalPattern(
    'id_ID',
  );

  static String currency(num amount) => _currencyFormat.format(amount);

  static String number(num value, {int decimalDigits = 1}) {
    if (value == value.roundToDouble()) {
      return _numberFormat.format(value.toInt());
    }
    return value.toStringAsFixed(decimalDigits);
  }

  static String shortDate(String iso) {
    if (iso.length >= 10) return iso.substring(0, 10);
    return iso;
  }

  static String shortDateTime(String iso) {
    if (iso.length >= 16) {
      return iso.substring(0, 16).replaceFirst('T', ' ');
    }
    return iso;
  }

  static String formatDateInput(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static String formatDateTimeInput(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '${formatDateInput(dt)} $h:$min';
  }
}
