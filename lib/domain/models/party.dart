enum PartyType {
  supplier('supplier', 'Farmer / Supplier'),
  buyer('buyer', 'Buyer / Mill'),
  both('both', 'Supplier & Buyer');

  const PartyType(this.code, this.label);
  final String code;
  final String label;

  static PartyType fromCode(String? code) => switch (code) {
    'buyer' => PartyType.buyer,
    'both' => PartyType.both,
    _ => PartyType.supplier,
  };
}

class Party {
  const Party({
    required this.id,
    required this.name,
    required this.type,
    this.phone = '',
    this.village = '',
    this.openingBalance = 0.0,
    this.notes = '',
    required this.createdAt,
  });

  final int id;
  final String name;
  final PartyType type;
  final String phone;
  final String village;

  /// Positive = Party owes us (To Receive).
  /// Negative = We owe party (To Pay).
  final double openingBalance;
  final String notes;
  final DateTime createdAt;

  Party copyWith({
    int? id,
    String? name,
    PartyType? type,
    String? phone,
    String? village,
    double? openingBalance,
    String? notes,
    DateTime? createdAt,
  }) {
    return Party(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      phone: phone ?? this.phone,
      village: village ?? this.village,
      openingBalance: openingBalance ?? this.openingBalance,
      notes: notes ?? this.notes,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId) 'id': id,
    'name': name.trim(),
    'type': type.code,
    'phone': phone.trim(),
    'village': village.trim(),
    'opening_balance': openingBalance,
    'notes': notes.trim(),
    'created_at': createdAt.toIso8601String(),
  };

  factory Party.fromMap(Map<String, Object?> map) => Party(
    id: (map['id'] as num).toInt(),
    name: (map['name'] as String?) ?? '',
    type: PartyType.fromCode(map['type'] as String?),
    phone: (map['phone'] as String?) ?? '',
    village: (map['village'] as String?) ?? '',
    openingBalance: (map['opening_balance'] as num?)?.toDouble() ?? 0.0,
    notes: (map['notes'] as String?) ?? '',
    createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ?? DateTime.now(),
  );
}
