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

/// One day's wage for one labourer: their share of the day's labour earning.
///
/// The stored numbers are kept so that quintals x kgPerQuintal x rate = amount.
/// A % of the purchase amount is the same as that many kg of paddy per quintal,
/// so [kgPerQuintal] holds the % (e.g. 1.2).
class LabourWage {
  const LabourWage({
    required this.id,
    required this.labourerId,
    required this.date,
    required this.quintals,
    required this.kgPerQuintal,
    required this.paddyRatePerKg,
    required this.amount,
    this.notes = '',
    required this.createdAt,
  });

  final int id;
  final int labourerId;
  final DateTime date;

  /// This labourer's share of the quintals bought that day.
  final double quintals;

  /// The labour % (same as kg of paddy per quintal).
  final double kgPerQuintal;

  /// Average purchase rate of the day.
  final double paddyRatePerKg;

  /// Wage in rupees.
  final double amount;
  final String notes;
  final DateTime createdAt;

  double get percent => kgPerQuintal;

  /// The purchase amount this wage is a % of.
  double get purchaseAmount => percent > 0 ? amount * 100 / percent : 0;

  LabourWage copyWith({int? id}) => LabourWage(
    id: id ?? this.id,
    labourerId: labourerId,
    date: date,
    quintals: quintals,
    kgPerQuintal: kgPerQuintal,
    paddyRatePerKg: paddyRatePerKg,
    amount: amount,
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
