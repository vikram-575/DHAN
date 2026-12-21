enum PaymentDirection {
  paid('paid', 'Paid to Supplier'),
  received('received', 'Received from Buyer');

  const PaymentDirection(this.code, this.label);
  final String code;
  final String label;

  static PaymentDirection fromCode(String? code) => switch (code) {
    'received' => PaymentDirection.received,
    _ => PaymentDirection.paid,
  };
}

class PaymentRecord {
  const PaymentRecord({
    required this.id,
    required this.partyId,
    required this.direction,
    required this.amount,
    required this.date,
    this.mode = 'Cash',
    this.reference = '',
    this.notes = '',
    required this.createdAt,
  });

  final int id;
  final int partyId;
  final PaymentDirection direction;
  final double amount;
  final DateTime date;
  final String mode;
  final String reference;
  final String notes;
  final DateTime createdAt;

  Map<String, Object?> toMap({bool includeId = true}) => {
    if (includeId) 'id': id,
    'party_id': partyId,
    'direction': direction.code,
    'amount': amount,
    'date': date.toIso8601String(),
    'mode': mode,
    'reference': reference.trim(),
    'notes': notes.trim(),
    'created_at': createdAt.toIso8601String(),
  };

  factory PaymentRecord.fromMap(Map<String, Object?> map) => PaymentRecord(
    id: (map['id'] as num).toInt(),
    partyId: (map['party_id'] as num).toInt(),
    direction: PaymentDirection.fromCode(map['direction'] as String?),
    amount: (map['amount'] as num?)?.toDouble() ?? 0.0,
    date: DateTime.tryParse((map['date'] as String?) ?? '') ?? DateTime.now(),
    mode: (map['mode'] as String?) ?? 'Cash',
    reference: (map['reference'] as String?) ?? '',
    notes: (map['notes'] as String?) ?? '',
    createdAt: DateTime.tryParse((map['created_at'] as String?) ?? '') ?? DateTime.now(),
  );
}
