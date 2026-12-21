class PaddyVariety {
  const PaddyVariety({
    required this.id,
    required this.name,
    this.defaultBagWeightKg = 50.0,
    this.notes = '',
    this.isActive = true,
  });

  final int id;
  final String name;
  final double defaultBagWeightKg;
  final String notes;
  final bool isActive;

  PaddyVariety copyWith({
    int? id,
    String? name,
    double? defaultBagWeightKg,
    String? notes,
    bool? isActive,
  }) {
    return PaddyVariety(
      id: id ?? this.id,
      name: name ?? this.name,
      defaultBagWeightKg: defaultBagWeightKg ?? this.defaultBagWeightKg,
      notes: notes ?? this.notes,
      isActive: isActive ?? this.isActive,
    );
  }

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId) 'id': id,
    'name': name.trim(),
    'default_bag_weight_kg': defaultBagWeightKg,
    'notes': notes.trim(),
    'is_active': isActive ? 1 : 0,
  };

  factory PaddyVariety.fromMap(Map<String, Object?> map) => PaddyVariety(
    id: (map['id'] as num).toInt(),
    name: (map['name'] as String?) ?? '',
    defaultBagWeightKg: (map['default_bag_weight_kg'] as num?)?.toDouble() ?? 50.0,
    notes: (map['notes'] as String?) ?? '',
    isActive: ((map['is_active'] as num?)?.toInt() ?? 1) == 1,
  );
}
