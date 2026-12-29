import 'wage_part.dart';

/// A labourer (or a labour gang/team entered under one name).
class Labourer {
  const Labourer({
    required this.id,
    required this.name,
    this.phone = '',
    this.village = '',
    this.openingDue = 0.0,
    this.notes = '',
    this.isActive = true,
    required this.createdAt,
  });

  final int id;
  final String name;
  final String phone;
  final String village;

  /// Old wages we still owe this labourer when starting with the app.
  final double openingDue;
  final String notes;
  final bool isActive;
  final DateTime createdAt;

  Labourer copyWith({
    int? id,
    String? name,
    String? phone,
    String? village,
    double? openingDue,
    String? notes,
    bool? isActive,
    DateTime? createdAt,
  }) {
    return Labourer(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      village: village ?? this.village,
      openingDue: openingDue ?? this.openingDue,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId) 'id': id,
    'name': name.trim(),
    'phone': phone.trim(),
    'village': village.trim(),
    'opening_due': openingDue,
    'notes': notes.trim(),
    'is_active': isActive ? 1 : 0,
    'created_at': createdAt.toIso8601String(),
  };

  factory Labourer.fromMap(Map<String, Object?> map) => Labourer(
    id: (map['id'] as num).toInt(),
    name: (map['name'] as String?) ?? '',
    phone: (map['phone'] as String?) ?? '',
    village: (map['village'] as String?) ?? '',
    openingDue: (map['opening_due'] as num?)?.toDouble() ?? 0.0,
    notes: (map['notes'] as String?) ?? '',
    isActive: ((map['is_active'] as num?)?.toInt() ?? 1) == 1,
    createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ?? DateTime.now(),
  );
}

/// One day's wage for one labourer: paid in the price of paddy, e.g.
/// 1.5 kg of paddy per quintal they weighed.
class LabourWage {
  const LabourWage({
    required this.id,
    required this.labourerId,
    required this.date,
    required this.quintals,
    required this.kgPerQuintal,
    required this.paddyRatePerKg,
    required this.amount,
    this.parts = const [],
    this.notes = '',
    required this.createdAt,
  });

  final int id;
  final int labourerId;
  final DateTime date;

  /// Quintals of paddy this labourer weighed that day.
  final double quintals;

  /// Wage in kg of paddy for each quintal weighed (e.g. 1.5).
  final double kgPerQuintal;

  /// Paddy price used to turn the kg wage into rupees.
  final double paddyRatePerKg;

  /// Wage in rupees.
  final double amount;

  /// How the whole gang's wage was made up; empty on wages saved before this existed.
  final List<WagePart> parts;
  final String notes;
  final DateTime createdAt;

  /// Wage expressed in kg of paddy.
  double get wageKg => quintals * kgPerQuintal;

  /// quintals x kg per quintal x paddy rate. E.g. 100 qtl x 1.5 kg x Rs 22 = Rs 3,300.
  static double calculate({
    required double quintals,
    required double kgPerQuintal,
    required double paddyRatePerKg,
  }) {
    if (quintals <= 0 || kgPerQuintal <= 0 || paddyRatePerKg <= 0) return 0.0;
    return quintals * kgPerQuintal * paddyRatePerKg;
  }

  /// One labourer's equal share of a wage made of [parts]. The paddy numbers are
  /// averaged so that quintals x kg x rate still gives the paddy share.
  factory LabourWage.share({
    required List<WagePart> parts,
    required int among,
    required int labourerId,
    required DateTime date,
    required DateTime createdAt,
    String notes = '',
  }) {
    var qtl = 0.0, kg = 0.0, paddy = 0.0, total = 0.0;
    for (final p in parts) {
      total += p.amount;
      if (p.type != WagePartType.paddy) continue;
      qtl += p.quantity;
      kg += p.quantity * p.kgPerQuintal;
      paddy += p.amount;
    }
    return LabourWage(
      id: 0,
      labourerId: labourerId,
      date: date,
      quintals: qtl / among,
      kgPerQuintal: qtl > 0 ? kg / qtl : 0,
      paddyRatePerKg: kg > 0 ? paddy / kg : 0,
      amount: total / among,
      parts: parts,
      notes: notes,
      createdAt: createdAt,
    );
  }

  LabourWage copyWith({int? id}) => LabourWage(
    id: id ?? this.id,
    labourerId: labourerId,
    date: date,
    quintals: quintals,
    kgPerQuintal: kgPerQuintal,
    paddyRatePerKg: paddyRatePerKg,
    amount: amount,
    parts: parts,
    notes: notes,
    createdAt: createdAt,
  );

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId) 'id': id,
    'labourer_id': labourerId,
    'date': date.toIso8601String(),
    'quintals': quintals,
    'kg_per_quintal': kgPerQuintal,
    'paddy_rate_per_kg': paddyRatePerKg,
    'amount': amount,
    'details': WagePart.encode(parts),
    'notes': notes.trim(),
    'created_at': createdAt.toIso8601String(),
  };

  factory LabourWage.fromMap(Map<String, Object?> map) => LabourWage(
    id: (map['id'] as num).toInt(),
    labourerId: (map['labourer_id'] as num).toInt(),
    date: DateTime.tryParse((map['date'] as String?) ?? '') ?? DateTime.now(),
    quintals: (map['quintals'] as num?)?.toDouble() ?? 0.0,
    kgPerQuintal: (map['kg_per_quintal'] as num?)?.toDouble() ?? 0.0,
    paddyRatePerKg: (map['paddy_rate_per_kg'] as num?)?.toDouble() ?? 0.0,
    amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
    parts: WagePart.decode(map['details']),
    notes: (map['notes'] as String?) ?? '',
    createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ?? DateTime.now(),
  );
}

/// Money paid to a labourer.
class LabourPayment {
  const LabourPayment({
    required this.id,
    required this.labourerId,
    required this.date,
    required this.amount,
    this.mode = 'Cash',
    this.notes = '',
    required this.createdAt,
  });

  final int id;
  final int labourerId;
  final DateTime date;
  final double amount;
  final String mode;
  final String notes;
  final DateTime createdAt;

  LabourPayment copyWith({int? id}) => LabourPayment(
    id: id ?? this.id,
    labourerId: labourerId,
    date: date,
    amount: amount,
    mode: mode,
    notes: notes,
    createdAt: createdAt,
  );

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId) 'id': id,
    'labourer_id': labourerId,
    'date': date.toIso8601String(),
    'amount': amount,
    'mode': mode,
    'notes': notes.trim(),
    'created_at': createdAt.toIso8601String(),
  };

  factory LabourPayment.fromMap(Map<String, Object?> map) => LabourPayment(
    id: (map['id'] as num).toInt(),
    labourerId: (map['labourer_id'] as num).toInt(),
    date: DateTime.tryParse((map['date'] as String?) ?? '') ?? DateTime.now(),
    amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
    mode: (map['mode'] as String?) ?? 'Cash',
    notes: (map['notes'] as String?) ?? '',
    createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ?? DateTime.now(),
  );
}

/// Totals for one labourer.
class LabourerSummary {
  const LabourerSummary({
    required this.labourer,
    required this.totalQuintals,
    required this.totalWages,
    required this.totalPaid,
    required this.workDays,
    this.lastWorkDate,
  });

  final Labourer labourer;
  final double totalQuintals;
  final double totalWages;
  final double totalPaid;
  final int workDays;
  final DateTime? lastWorkDate;

  /// Amount we still owe (positive) or advance given (negative).
  double get due => labourer.openingDue + totalWages - totalPaid;
}

/// Paddy weighed on one day, to suggest that day's labour wage.
class DailyWeighing {
  const DailyWeighing({
    required this.date,
    required this.buyingKg,
    required this.buyingAmountBase,
    required this.loadingKg,
    required this.slipCount,
  });

  final DateTime date;

  /// Gross kg weighed on buying slips (bags as weighed on the kanta).
  final double buyingKg;

  /// Sum of gross kg x rate, for a weighted average buying rate.
  final double buyingAmountBase;
  final double loadingKg;
  final int slipCount;

  double get buyingQuintals => buyingKg / 100.0;
  double get loadingQuintals => loadingKg / 100.0;
  double get avgBuyingRatePerKg => buyingKg > 0 ? buyingAmountBase / buyingKg : 0.0;
}
