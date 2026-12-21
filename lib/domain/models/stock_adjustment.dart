enum AdjustmentType {
  opening('opening', 'Opening Stock', 1),
  addition('addition', 'Manual Addition / Excess', 1),
  shortage('shortage', 'Driage / Shortage Loss', -1);

  const AdjustmentType(this.code, this.label, this.sign);
  final String code;
  final String label;
  final int sign;

  static AdjustmentType fromCode(String? code) => switch (code) {
    'addition' => AdjustmentType.addition,
    'shortage' => AdjustmentType.shortage,
    _ => AdjustmentType.opening,
  };
}

class StockAdjustment {
  const StockAdjustment({
    required this.id,
    required this.varietyId,
    required this.type,
    required this.date,
    required this.bags,
    required this.weightKg,
    this.ratePerKg = 0.0,
    this.reason = '',
    required this.createdAt,
  });

  final int id;
  final int varietyId;
  final AdjustmentType type;
  final DateTime date;
  final int bags;
  final double weightKg;
  final double ratePerKg;
  final String reason;
  final DateTime createdAt;

  int get signedBags => bags * type.sign;
  double get signedWeightKg => weightKg * type.sign;

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId) 'id': id,
    'variety_id': varietyId,
    'type': type.code,
    'date': date.toIso8601String(),
    'bags': bags,
    'weight_kg': weightKg,
    'rate_per_kg': ratePerKg,
    'reason': reason.trim(),
    'created_at': createdAt.toIso8601String(),
  };

  factory StockAdjustment.fromMap(Map<String, Object?> map) => StockAdjustment(
    id: (map['id'] as num).toInt(),
    varietyId: (map['variety_id'] as num).toInt(),
    type: AdjustmentType.fromCode(map['type'] as String?),
    date: DateTime.tryParse((map['date'] as String?) ?? '') ?? DateTime.now(),
    bags: (map['bags'] as num?)?.toInt() ?? 0,
    weightKg: (map['weight_kg'] as num?)?.toDouble() ?? 0.0,
    ratePerKg: (map['rate_per_kg'] as num?)?.toDouble() ?? 0.0,
    reason: (map['reason'] as String?) ?? '',
    createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ?? DateTime.now(),
  );
}
