import 'dart:convert';

import 'paddy_transaction.dart';

enum WagePartType { paddy, loading, other }

/// One line of a day's labour wage, for the whole gang (before splitting):
/// paddy of one variety, loading paid per bori, or any other amount.
class WagePart {
  const WagePart({
    required this.type,
    this.varietyId,
    this.label = '',
    this.quantity = 0,
    this.kgPerQuintal = 0,
    this.rate = 0,
    this.otherAmount = 0,
  });

  final WagePartType type;
  final int? varietyId;

  /// Variety name as it was when saved, or what the other amount is for.
  final String label;

  /// Quintals for paddy, bori for loading.
  final double quantity;
  final double kgPerQuintal;

  /// Paddy price per kg, or rupees per bori.
  final double rate;
  final double otherAmount;

  double get amount => switch (type) {
    WagePartType.paddy => quantity * kgPerQuintal * rate,
    WagePartType.loading => quantity * rate,
    WagePartType.other => otherAmount,
  };

  Map<String, Object?> toMap() => {
    'type': type.name,
    'variety_id': varietyId,
    'label': label,
    'quantity': quantity,
    'kg_per_quintal': kgPerQuintal,
    'rate': rate,
    'other_amount': otherAmount,
  };

  static double _num(Object? v) => (v as num?)?.toDouble() ?? 0;

  static String encode(List<WagePart> parts) =>
      parts.isEmpty ? '' : jsonEncode([for (final p in parts) p.toMap()]);

  /// Wages saved before parts existed have none; damaged text is ignored too,
  /// because the wage amount itself is stored separately.
  static List<WagePart> decode(Object? raw) {
    if (raw is! String || raw.isEmpty) return const [];
    try {
      return [
        for (final m in (jsonDecode(raw) as List).cast<Map<String, dynamic>>())
          WagePart(
            type: WagePartType.values.byName(m['type'] as String),
            varietyId: (m['variety_id'] as num?)?.toInt(),
            label: (m['label'] as String?) ?? '',
            quantity: _num(m['quantity']),
            kgPerQuintal: _num(m['kg_per_quintal']),
            rate: _num(m['rate']),
            otherAmount: _num(m['other_amount']),
          ),
      ];
    } catch (_) {
      return const [];
    }
  }

  /// What was bought and loaded on [day], one line per variety,
  /// biggest first. Paddy uses the
  /// weight on the scale and that variety's average rate; loading only knows
  /// the number of bori.
  static List<WagePart> fromSlips(DateTime day, Iterable<PaddyTransaction> slips) {
    final kg = <int, double>{}, value = <int, double>{}, bori = <int, double>{};
    for (final t in slips) {
      if (t.date.year != day.year || t.date.month != day.month || t.date.day != day.day) continue;
      if (t.type == TransactionType.buying) {
        kg[t.varietyId] = (kg[t.varietyId] ?? 0) + t.grossWeightKg;
        value[t.varietyId] = (value[t.varietyId] ?? 0) + t.grossWeightKg * t.ratePerKg;
      } else {
        bori[t.varietyId] = (bori[t.varietyId] ?? 0) + t.bags;
      }
    }
    return [
      for (final e in kg.entries)
        if (e.value > 0)
          WagePart(
            type: WagePartType.paddy,
            varietyId: e.key,
            quantity: e.value / 100,
            rate: value[e.key]! / e.value,
          ),
      for (final e in bori.entries)
        if (e.value > 0) WagePart(type: WagePartType.loading, varietyId: e.key, quantity: e.value),
    ]..sort((a, b) => b.quantity.compareTo(a.quantity));
  }
}
