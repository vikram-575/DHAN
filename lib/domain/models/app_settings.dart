class AppSettings {
  const AppSettings({
    this.businessName = 'DHAN Paddy Trading Co.',
    this.ownerName = '',
    this.phone = '',
    this.address = '',
    this.defaultBagWeightKg = 50.0,
    this.defaultBardanaKgPerBag = 0.7,
    this.defaultDhaltaKgPerBag = 0.2,
    this.defaultLabourKgPerBag = 0.3,
    this.defaultPaymentDays = 15,
    this.labourKgPerQuintal = 1.5,
    this.buyingLabourPercent = 1.5,
  });

  final String businessName;
  final String ownerName;
  final String phone;
  final String address;
  final double defaultBagWeightKg;
  /// Jute bori (bag) weight cut per bag, kg.
  final double defaultBardanaKgPerBag;

  /// Dhalta (extra allowance) cut per bag, kg.
  final double defaultDhaltaKgPerBag;

  /// Labour (palledari) cut per bag taken in weight, kg.
  final double defaultLabourKgPerBag;

  /// Default days after purchase by which the farmer is paid.
  final int defaultPaymentDays;

  /// Labour wage: kg of paddy (at the day's price) per quintal weighed.
  final double labourKgPerQuintal;

  /// % of the farmer's amount deducted on every buying bill for labour.
  final double buyingLabourPercent;

  double get totalCutKgPerBag => defaultBardanaKgPerBag + defaultDhaltaKgPerBag + defaultLabourKgPerBag;

  AppSettings copyWith({
    String? businessName,
    String? ownerName,
    String? phone,
    String? address,
    double? defaultBagWeightKg,
    double? defaultBardanaKgPerBag,
    double? defaultDhaltaKgPerBag,
    double? defaultLabourKgPerBag,
    int? defaultPaymentDays,
    double? labourKgPerQuintal,
    double? buyingLabourPercent,
  }) {
    return AppSettings(
      businessName: businessName ?? this.businessName,
      ownerName: ownerName ?? this.ownerName,
      phone: phone ?? this.phone,
      address: address ?? this.address,
      defaultBagWeightKg: defaultBagWeightKg ?? this.defaultBagWeightKg,
      defaultBardanaKgPerBag: defaultBardanaKgPerBag ?? this.defaultBardanaKgPerBag,
      defaultDhaltaKgPerBag: defaultDhaltaKgPerBag ?? this.defaultDhaltaKgPerBag,
      defaultLabourKgPerBag: defaultLabourKgPerBag ?? this.defaultLabourKgPerBag,
      defaultPaymentDays: defaultPaymentDays ?? this.defaultPaymentDays,
      labourKgPerQuintal: labourKgPerQuintal ?? this.labourKgPerQuintal,
      buyingLabourPercent: buyingLabourPercent ?? this.buyingLabourPercent,
    );
  }

  Map<String, String> toKeyValueMap() => {
    'business_name': businessName.trim(),
    'owner_name': ownerName.trim(),
    'phone': phone.trim(),
    'address': address.trim(),
    'default_bag_weight_kg': defaultBagWeightKg.toString(),
    'default_bardana_kg_per_bag': defaultBardanaKgPerBag.toString(),
    'default_dhalta_kg_per_bag': defaultDhaltaKgPerBag.toString(),
    'default_labour_kg_per_bag': defaultLabourKgPerBag.toString(),
    'default_payment_days': defaultPaymentDays.toString(),
    'labour_kg_per_quintal': labourKgPerQuintal.toString(),
    'buying_labour_percent': buyingLabourPercent.toString(),
  };

  factory AppSettings.fromKeyValueMap(Map<String, String> map) => AppSettings(
    businessName: map['business_name']?.trim().isNotEmpty == true
        ? map['business_name']!
        : 'DHAN Paddy Trading Co.',
    ownerName: map['owner_name'] ?? '',
    phone: map['phone'] ?? '',
    address: map['address'] ?? '',
    defaultBagWeightKg: double.tryParse(map['default_bag_weight_kg'] ?? '') ?? 50.0,
    defaultBardanaKgPerBag: double.tryParse(map['default_bardana_kg_per_bag'] ?? '') ?? 0.7,
    defaultDhaltaKgPerBag: double.tryParse(map['default_dhalta_kg_per_bag'] ?? '') ?? 0.2,
    defaultLabourKgPerBag: double.tryParse(map['default_labour_kg_per_bag'] ?? '') ?? 0.3,
    defaultPaymentDays: int.tryParse(map['default_payment_days'] ?? '') ?? 15,
    labourKgPerQuintal: double.tryParse(map['labour_kg_per_quintal'] ?? '') ?? 1.5,
    buyingLabourPercent: double.tryParse(map['buying_labour_percent'] ?? '') ?? 1.5,
  );
}
