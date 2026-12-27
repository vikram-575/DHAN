import 'package:intl/intl.dart';

class AppFormat {
  const AppFormat._();

  static final NumberFormat _inr = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 0,
  );

  static final NumberFormat _inrDec = NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: 2,
  );

  static final NumberFormat _num = NumberFormat('#,##,##0.#', 'en_IN');
  static final NumberFormat _num2 = NumberFormat('#,##,##0.00', 'en_IN');
  static final NumberFormat _intFmt = NumberFormat('#,##,##0', 'en_IN');

  static final DateFormat _dateShort = DateFormat('dd MMM yyyy');
  static final DateFormat _dateDayMonth = DateFormat('dd MMM');
  static final DateFormat _dateTime = DateFormat('dd MMM yyyy, hh:mm a');
  static final DateFormat _dateFile = DateFormat('yyyyMMdd_HHmm');

  static String currency(double amount, {bool decimals = false}) {
    final cleaned = amount.abs() < 0.005 ? 0.0 : amount;
    return decimals ? _inrDec.format(cleaned) : _inr.format(cleaned);
  }

  /// Plain ASCII currency for PDF Helvetica font compatibility (avoids missing ₹ glyph).
  static String pdfCurrency(double amount, {bool decimals = true}) {
    final cleaned = amount.abs() < 0.005 ? 0.0 : amount;
    return 'Rs. ${decimals ? _num2.format(cleaned) : _intFmt.format(cleaned)}';
  }

  static String compactCurrency(double amount) {
    final abs = amount.abs();
    final sign = amount < 0 ? '-' : '';
    if (abs >= 10000000) {
      return '$sign₹${(abs / 10000000).toStringAsFixed(2)} Cr';
    }
    if (abs >= 100000) {
      return '$sign₹${(abs / 100000).toStringAsFixed(2)} L';
    }
    if (abs >= 1000) {
      return '$sign₹${(abs / 1000).toStringAsFixed(1)}k';
    }
    return currency(amount);
  }

  static String kg(double weightKg, {bool withUnit = true}) {
    final txt = _num.format(weightKg.abs() < 0.01 ? 0 : weightKg);
    return withUnit ? '$txt kg' : txt;
  }

  static String qtl(double weightKg, {bool withUnit = true}) {
    final txt = _num2.format((weightKg / 100.0).abs() < 0.001 ? 0 : weightKg / 100.0);
    return withUnit ? '$txt qtl' : txt;
  }

  /// 40 -> "40", 35.2 -> "35.2": never rounds a bag weight to whole kilos.
  static String bagWeight(double kg) => kg.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

  /// 1.2 -> "1.2%"
  static String percent(double p) => '${bagWeight(p)}%';

  static String bags(int count, {bool withUnit = true}) {
    final txt = _intFmt.format(count);
    if (!withUnit) return txt;
    return count == 1 ? '$txt bag' : '$txt bags';
  }

  static String rateKg(double ratePerKg) => '₹${ratePerKg.toStringAsFixed(2)}/kg';
  static String rateQtl(double ratePerKg) => '₹${(ratePerKg * 100).toStringAsFixed(0)}/qtl';

  static String date(DateTime dt) => _dateShort.format(dt);
  static String dayMonth(DateTime dt) => _dateDayMonth.format(dt);
  static String dateTime(DateTime dt) => _dateTime.format(dt);
  static String fileTimestamp(DateTime dt) => _dateFile.format(dt);

  static String relativeDay(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(target).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return _dateShort.format(dt);
  }

  static double parseDouble(String raw, {double fallback = 0.0}) {
    final cleaned = raw.trim().replaceAll(',', '');
    return double.tryParse(cleaned) ?? fallback;
  }

  /// Indian mobile check: empty is allowed; otherwise 10 digits starting 6-9
  /// (an optional +91 / 0 prefix and spaces are ignored).
  static String? mobileError(String? raw) {
    final digits = (raw ?? '').replaceAll(RegExp(r'[\s-]'), '');
    if (digits.isEmpty) return null;
    final m = RegExp(r'^(?:\+91|0)?([6-9]\d{9})$').firstMatch(digits);
    return m == null ? 'Enter a 10-digit mobile number' : null;
  }

  static int parseInt(String raw, {int fallback = 0}) {
    final cleaned = raw.trim().replaceAll(',', '');
    return int.tryParse(cleaned) ?? fallback;
  }
}
