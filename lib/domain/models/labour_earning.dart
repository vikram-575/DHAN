import 'paddy_transaction.dart';

/// What labour earns on one variety: a % of its purchase amount.
class VarietyEarning {
  const VarietyEarning({
    required this.varietyId,
    required this.payableKg,
    required this.purchaseAmount,
    required this.percent,
    required this.slipCount,
  });

  final int varietyId;
  final double payableKg;

  /// Payable weight x rate, before the labour cut on the farmer's bill.
  final double purchaseAmount;
  final double percent;
  final int slipCount;

  double get quintals => payableKg / 100;
  double get avgRatePerKg => payableKg > 0 ? purchaseAmount / payableKg : 0;
  double get earned => purchaseAmount * percent / 100;
}

/// Labour earnings worked out from buying slips, split by variety. It is never
/// stored, so a changed or deleted slip changes the earning by itself.
class LabourEarning {
  const LabourEarning({required this.percent, required this.varieties});

  factory LabourEarning.fromSlips(Iterable<PaddyTransaction> slips, double percent) {
    final kg = <int, double>{}, amount = <int, double>{}, count = <int, int>{};
    for (final t in slips) {
      if (t.type != TransactionType.buying) continue;
      final base = t.grainAmount > 0 ? t.grainAmount : t.payableWeightKg * t.ratePerKg;
      kg[t.varietyId] = (kg[t.varietyId] ?? 0) + t.payableWeightKg;
      amount[t.varietyId] = (amount[t.varietyId] ?? 0) + base;
      count[t.varietyId] = (count[t.varietyId] ?? 0) + 1;
    }
    return LabourEarning(
      percent: percent,
      varieties: [
        for (final id in kg.keys)
          VarietyEarning(
            varietyId: id,
            payableKg: kg[id]!,
            purchaseAmount: amount[id]!,
            percent: percent,
            slipCount: count[id]!,
          ),
      ]..sort((a, b) => b.purchaseAmount.compareTo(a.purchaseAmount)),
    );
  }

  final double percent;
  final List<VarietyEarning> varieties;

  bool get isEmpty => varieties.isEmpty;
  double get purchaseAmount => varieties.fold(0, (s, v) => s + v.purchaseAmount);
  double get quintals => varieties.fold(0, (s, v) => s + v.quintals);
  double get earned => varieties.fold(0, (s, v) => s + v.earned);

  /// One earning per day that has buying slips.
  static Map<DateTime, LabourEarning> byDay(Iterable<PaddyTransaction> slips, double percent) {
    final days = <DateTime, List<PaddyTransaction>>{};
    for (final t in slips) {
      if (t.type != TransactionType.buying) continue;
      days.putIfAbsent(DateTime(t.date.year, t.date.month, t.date.day), () => []).add(t);
    }
    return days.map((d, list) => MapEntry(d, LabourEarning.fromSlips(list, percent)));
  }
}
