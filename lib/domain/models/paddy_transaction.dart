enum TransactionType {
  buying('buying', 'Buying'),
  loading('loading', 'Loading');

  const TransactionType(this.code, this.label);
  final String code;
  final String label;

  static TransactionType fromCode(String? code) => switch (code) {
    'loading' => TransactionType.loading,
    _ => TransactionType.buying,
  };
}

class PaddyTransaction {
  const PaddyTransaction({
    required this.id,
    required this.type,
    required this.slipNumber,
    required this.date,
    required this.partyId,
    required this.varietyId,
    required this.bags,
    required this.grossWeightKg,
    this.tareWeightKg = 0.0,
    required this.netWeightKg,
    this.moisturePercent,
    this.moistureCutPercent = 0.0,
    this.dhaltaKgPerBag = 0.0,
    this.boriKgPerBag = 0.0,
    this.labourKgPerBag = 0.0,
    this.looseWeightKg = 0.0,
    required this.payableWeightKg,
    required this.ratePerKg,
    this.grainAmount = 0.0,
    this.labourCharge = 0.0,
    this.labourPercent = 0.0,
    this.weighingCharge = 0.0,
    this.freightCharge = 0.0,
    this.otherCharge = 0.0,
    required this.totalAmount,
    this.paidNowAmount = 0.0,
    this.paymentMode = 'Cash',
    this.vehicleNo = '',
    this.driverName = '',
    this.driverPhone = '',
    this.destination = '',
    this.notes = '',
    this.paymentDueDate,
    required this.createdAt,
  });

  final int id;
  final TransactionType type;
  final String slipNumber;
  final DateTime date;
  final int partyId;
  final int varietyId;
  final int bags;
  final double grossWeightKg;
  final double tareWeightKg;
  final double netWeightKg;
  final double? moisturePercent;
  final double moistureCutPercent;

  /// Per-bag weight cuts (Buying). Dhalta = extra allowance, Bori = jute bag
  /// weight (also counted in [tareWeightKg]), Labour = palledari taken in weight.
  final double dhaltaKgPerBag;
  final double boriKgPerBag;
  final double labourKgPerBag;

  /// Loose paddy left after filling full bags, weighed in one extra bori and
  /// included in [grossWeightKg]. Only bori + labour are cut from it, no dhalta.
  final double looseWeightKg;
  final double payableWeightKg;
  final double ratePerKg;
  final double grainAmount;
  final double labourCharge;

  /// Labour deducted as % of the grain amount (buying bill). [labourCharge]
  /// holds the rupee amount.
  final double labourPercent;
  final double weighingCharge;
  final double freightCharge;
  final double otherCharge;

  /// For Buying: amount payable to supplier (grainAmount - deductions or + charges per form).
  /// For Loading: billable amount to buyer/mill (grainAmount + freight/labour/other).
  final double totalAmount;

  /// Amount immediately settled on this slip (paid to supplier or received from buyer).
  final double paidNowAmount;
  final String paymentMode;
  final String vehicleNo;
  final String driverName;
  final String driverPhone;
  final String destination;
  final String notes;

  /// Date we promised to pay the farmer (Buying) / expect payment (Loading).
  final DateTime? paymentDueDate;
  final DateTime createdAt;

  /// Weight paid to the farmer: gross minus (dhalta + bori + labour) for every
  /// full bag, minus (bori + labour) once for the loose lot, then minus any
  /// extra % cut. E.g. 50 bags x 40.2 kg with 200g + 700g + 300g cuts
  /// = 2010 - 60 = 1950 kg (39 kg per bag). Add 12 kg loose: + 12 - 1 = 1961 kg.
  /// [grossKg] includes the loose weight.
  static double payableAfterBagCuts({
    required double grossKg,
    required int bags,
    double dhaltaKgPerBag = 0,
    double boriKgPerBag = 0,
    double labourKgPerBag = 0,
    double looseKg = 0,
    double extraCutPercent = 0,
  }) {
    final looseCut = looseKg > 0 ? boriKgPerBag + labourKgPerBag : 0.0;
    final afterBags = grossKg - bags * (dhaltaKgPerBag + boriKgPerBag + labourKgPerBag) - looseCut;
    if (afterBags <= 0) return 0.0;
    return afterBags * (1 - extraCutPercent.clamp(0.0, 50.0) / 100.0);
  }

  double get balanceOnSlip => (totalAmount - paidNowAmount).clamp(0.0, double.infinity);
  double get ratePerQuintal => ratePerKg * 100.0;
  double get netWeightQuintal => netWeightKg / 100.0;
  double get avgKgPerBag => bags > 0 ? netWeightKg / bags : 0.0;
  /// Bori count: full bags plus one for the loose lot.
  int get boriCount => bags + (looseWeightKg > 0 ? 1 : 0);
  bool get hasLoose => looseWeightKg > 0;

  /// Average weight of a full bag (loose left out).
  double get grossKgPerBag => bags > 0 ? (grossWeightKg - looseWeightKg) / bags : 0.0;
  double get payableKgPerBag => bags > 0 ? payableWeightKg / bags : 0.0;
  double get dhaltaCutKg => bags * dhaltaKgPerBag;
  double get labourCutKg => boriCount * labourKgPerBag;
  bool get hasBagCuts => dhaltaKgPerBag > 0 || boriKgPerBag > 0 || labourKgPerBag > 0;

  PaddyTransaction copyWith({
    int? id,
    TransactionType? type,
    String? slipNumber,
    DateTime? date,
    int? partyId,
    int? varietyId,
    int? bags,
    double? grossWeightKg,
    double? tareWeightKg,
    double? netWeightKg,
    double? moisturePercent,
    double? moistureCutPercent,
    double? dhaltaKgPerBag,
    double? boriKgPerBag,
    double? labourKgPerBag,
    double? looseWeightKg,
    double? payableWeightKg,
    double? ratePerKg,
    double? grainAmount,
    double? labourCharge,
    double? labourPercent,
    double? weighingCharge,
    double? freightCharge,
    double? otherCharge,
    double? totalAmount,
    double? paidNowAmount,
    String? paymentMode,
    String? vehicleNo,
    String? driverName,
    String? driverPhone,
    String? destination,
    String? notes,
    DateTime? paymentDueDate,
    bool clearPaymentDueDate = false,
    DateTime? createdAt,
  }) {
    return PaddyTransaction(
      id: id ?? this.id,
      type: type ?? this.type,
      slipNumber: slipNumber ?? this.slipNumber,
      date: date ?? this.date,
      partyId: partyId ?? this.partyId,
      varietyId: varietyId ?? this.varietyId,
      bags: bags ?? this.bags,
      grossWeightKg: grossWeightKg ?? this.grossWeightKg,
      tareWeightKg: tareWeightKg ?? this.tareWeightKg,
      netWeightKg: netWeightKg ?? this.netWeightKg,
      moisturePercent: moisturePercent ?? this.moisturePercent,
      moistureCutPercent: moistureCutPercent ?? this.moistureCutPercent,
      dhaltaKgPerBag: dhaltaKgPerBag ?? this.dhaltaKgPerBag,
      boriKgPerBag: boriKgPerBag ?? this.boriKgPerBag,
      labourKgPerBag: labourKgPerBag ?? this.labourKgPerBag,
      looseWeightKg: looseWeightKg ?? this.looseWeightKg,
      payableWeightKg: payableWeightKg ?? this.payableWeightKg,
      ratePerKg: ratePerKg ?? this.ratePerKg,
      grainAmount: grainAmount ?? this.grainAmount,
      labourCharge: labourCharge ?? this.labourCharge,
      labourPercent: labourPercent ?? this.labourPercent,
      weighingCharge: weighingCharge ?? this.weighingCharge,
      freightCharge: freightCharge ?? this.freightCharge,
      otherCharge: otherCharge ?? this.otherCharge,
      totalAmount: totalAmount ?? this.totalAmount,
      paidNowAmount: paidNowAmount ?? this.paidNowAmount,
      paymentMode: paymentMode ?? this.paymentMode,
      vehicleNo: vehicleNo ?? this.vehicleNo,
      driverName: driverName ?? this.driverName,
      driverPhone: driverPhone ?? this.driverPhone,
      destination: destination ?? this.destination,
      notes: notes ?? this.notes,
      paymentDueDate: clearPaymentDueDate ? null : (paymentDueDate ?? this.paymentDueDate),
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId) 'id': id,
    'type': type.code,
    'slip_number': slipNumber.trim(),
    'date': date.toIso8601String(),
    'party_id': partyId,
    'variety_id': varietyId,
    'bags': bags,
    'gross_weight_kg': grossWeightKg,
    'tare_weight_kg': tareWeightKg,
    'net_weight_kg': netWeightKg,
    'moisture_percent': moisturePercent,
    'moisture_cut_percent': moistureCutPercent,
    'dhalta_kg_per_bag': dhaltaKgPerBag,
    'bori_kg_per_bag': boriKgPerBag,
    'labour_kg_per_bag': labourKgPerBag,
    'loose_weight_kg': looseWeightKg,
    'payable_weight_kg': payableWeightKg,
    'rate_per_kg': ratePerKg,
    'grain_amount': grainAmount,
    'labour_charge': labourCharge,
    'labour_percent': labourPercent,
    'weighing_charge': weighingCharge,
    'freight_charge': freightCharge,
    'other_charge': otherCharge,
    'total_amount': totalAmount,
    'paid_now_amount': paidNowAmount,
    'payment_mode': paymentMode,
    'vehicle_no': vehicleNo.trim(),
    'driver_name': driverName.trim(),
    'driver_phone': driverPhone.trim(),
    'destination': destination.trim(),
    'notes': notes.trim(),
    'payment_due_date': paymentDueDate?.toIso8601String(),
    'created_at': createdAt.toIso8601String(),
  };

  factory PaddyTransaction.fromMap(Map<String, Object?> map) => PaddyTransaction(
    id: (map['id'] as num).toInt(),
    type: TransactionType.fromCode(map['type'] as String?),
    slipNumber: (map['slip_number'] as String?) ?? '',
    date: DateTime.tryParse((map['date'] as String?) ?? '') ?? DateTime.now(),
    partyId: (map['party_id'] as num).toInt(),
    varietyId: (map['variety_id'] as num).toInt(),
    bags: (map['bags'] as num?)?.toInt() ?? 0,
    grossWeightKg: (map['gross_weight_kg'] as num?)?.toDouble() ?? 0.0,
    tareWeightKg: (map['tare_weight_kg'] as num?)?.toDouble() ?? 0.0,
    netWeightKg: (map['net_weight_kg'] as num?)?.toDouble() ?? 0.0,
    moisturePercent: (map['moisture_percent'] as num?)?.toDouble(),
    moistureCutPercent: (map['moisture_cut_percent'] as num?)?.toDouble() ?? 0.0,
    dhaltaKgPerBag: (map['dhalta_kg_per_bag'] as num?)?.toDouble() ?? 0.0,
    boriKgPerBag: (map['bori_kg_per_bag'] as num?)?.toDouble() ?? 0.0,
    labourKgPerBag: (map['labour_kg_per_bag'] as num?)?.toDouble() ?? 0.0,
    looseWeightKg: (map['loose_weight_kg'] as num?)?.toDouble() ?? 0.0,
    payableWeightKg: (map['payable_weight_kg'] as num?)?.toDouble() ?? 0.0,
    ratePerKg: (map['rate_per_kg'] as num?)?.toDouble() ?? 0.0,
    grainAmount: (map['grain_amount'] as num?)?.toDouble() ?? 0.0,
    labourCharge: (map['labour_charge'] as num?)?.toDouble() ?? 0.0,
    labourPercent: (map['labour_percent'] as num?)?.toDouble() ?? 0.0,
    weighingCharge: (map['weighing_charge'] as num?)?.toDouble() ?? 0.0,
    freightCharge: (map['freight_charge'] as num?)?.toDouble() ?? 0.0,
    otherCharge: (map['other_charge'] as num?)?.toDouble() ?? 0.0,
    totalAmount: (map['total_amount'] as num?)?.toDouble() ?? 0.0,
    paidNowAmount: (map['paid_now_amount'] as num?)?.toDouble() ?? 0.0,
    paymentMode: (map['payment_mode'] as String?) ?? 'Cash',
    vehicleNo: (map['vehicle_no'] as String?) ?? '',
    driverName: (map['driver_name'] as String?) ?? '',
    driverPhone: (map['driver_phone'] as String?) ?? '',
    destination: (map['destination'] as String?) ?? '',
    notes: (map['notes'] as String?) ?? '',
    paymentDueDate: DateTime.tryParse((map['payment_due_date'] as String?) ?? ''),
    createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ?? DateTime.now(),
  );
}
