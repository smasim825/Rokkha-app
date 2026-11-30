import 'package:intl/intl.dart';

/// Shared formatting rules from Rokkha API_DOCUMENTATION.md.
class Formatters {
  Formatters._();

  static const Map<String, String> _bnDigits = {
    '0': '০',
    '1': '১',
    '2': '২',
    '3': '৩',
    '4': '৪',
    '5': '৫',
    '6': '৬',
    '7': '৭',
    '8': '৮',
    '9': '৯',
  };

  static String toBnNum(Object value) {
    final s = value.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final ch = s[i];
      buf.write(_bnDigits[ch] ?? ch);
    }
    return buf.toString();
  }

  static String numStr(Object value, bool isBn) =>
      isBn ? toBnNum(value) : value.toString();

  /// Probability display rule:
  /// If model probability > 0.95 (95%), display as "more than 95%".
  /// If < 0.01 (1%), display as "<1%".
  static String probability(double? p, bool isBn) {
    if (p == null) return isBn ? 'তথ্য নেই' : 'No data';
    if (p > 0.95) return isBn ? '৯৫%-এর বেশি' : 'more than 95%';
    if (p < 0.01) return isBn ? '<১%' : '<1%';
    final pct = (p * 100).round();
    return isBn ? '${toBnNum(pct)}%' : '$pct%';
  }

  /// Today in Asia/Dhaka (UTC+6) as YYYY-MM-DD.
  static String dhakaToday() {
    final nowUtc = DateTime.now().toUtc();
    final dhaka = nowUtc.add(const Duration(hours: 6));
    return DateFormat('yyyy-MM-dd').format(dhaka);
  }

  static String addDays(String isoDate, int days) {
    final parsed = DateTime.tryParse('${isoDate}T00:00:00Z');
    if (parsed == null) return isoDate;
    final next = parsed.add(Duration(days: days));
    return DateFormat('yyyy-MM-dd').format(next);
  }

  static String formatDisplayDate(String isoDate, bool isBn) {
    final parsed = DateTime.tryParse('${isoDate}T00:00:00');
    if (parsed == null) return isoDate;
    final formatted = DateFormat('d MMM yyyy').format(parsed);
    return isBn ? toBnNum(formatted) : formatted;
  }

  static String formatBdt(num? amount, bool isBn) {
    if (amount == null) return isBn ? 'তথ্য নেই' : 'N/A';
    final formatted = NumberFormat('#,##0').format(amount.round());
    return isBn ? '৳${toBnNum(formatted)}' : 'BDT $formatted';
  }

  static String formatDistanceKm(double km, bool isBn) {
    final s = km < 10 ? km.toStringAsFixed(1) : km.round().toString();
    return isBn ? '${toBnNum(s)} কিমি' : '$s km';
  }
}
