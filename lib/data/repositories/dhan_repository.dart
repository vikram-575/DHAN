import '../../domain/models/analytics.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/labour.dart';
import '../../domain/models/paddy_transaction.dart';
import '../../domain/models/paddy_variety.dart';
import '../../domain/models/party.dart';
import '../../domain/models/payment.dart';
import '../../domain/models/stock_adjustment.dart';

class DhanSnapshot {
  const DhanSnapshot({
    required this.parties,
    required this.varieties,
    required this.transactions,
    required this.payments,
    required this.adjustments,
    required this.settings,
    this.labourers = const [],
    this.labourWages = const [],
    this.labourPayments = const [],
  });

  final List<Party> parties;
  final List<PaddyVariety> varieties;
  final List<PaddyTransaction> transactions;
  final List<PaymentRecord> payments;
  final List<StockAdjustment> adjustments;
  final AppSettings settings;
  final List<Labourer> labourers;
  final List<LabourWage> labourWages;
  final List<LabourPayment> labourPayments;
}

abstract class DhanRepository {
  Future<DhanSnapshot> loadSnapshot();

  Future<int> saveParty(Party party);
  Future<bool> deleteParty(int partyId);

  Future<int> saveVariety(PaddyVariety variety);
  Future<bool> deleteVariety(int varietyId);

  Future<int> saveTransaction(PaddyTransaction tx);
  Future<void> deleteTransaction(int id);

  Future<int> savePayment(PaymentRecord payment);
  Future<void> deletePayment(int id);

  Future<int> saveStockAdjustment(StockAdjustment adj);
  Future<void> deleteStockAdjustment(int id);

  Future<void> saveSettings(AppSettings settings);

  Future<int> saveLabourer(Labourer labourer);

  /// Returns false when the labourer has wages or payments (kept for records).
  Future<bool> deleteLabourer(int labourerId);
  Future<int> saveLabourWage(LabourWage wage);
  Future<void> deleteLabourWage(int id);
  Future<int> saveLabourPayment(LabourPayment payment);
  Future<void> deleteLabourPayment(int id);

  Future<Map<String, Object?>> exportAllData();
  Future<void> restoreAllData(Map<String, Object?> payload);
  Future<void> clearAllData({bool keepDefaultVarieties = true});

  // --- Pure Analytics Calculators ---

  static List<VarietyStockSummary> computeVarietyStocks({
    required List<PaddyVariety> varieties,
    required List<PaddyTransaction> transactions,
    required List<StockAdjustment> adjustments,
  }) {
    final map = <int, _VarAcc>{for (final v in varieties) v.id: _VarAcc(v)};

    for (final tx in transactions) {
      final acc = map[tx.varietyId];
      if (acc == null) continue;
      if (tx.type == TransactionType.buying) {
        acc.boughtKg += tx.netWeightKg;
        acc.boughtBags += tx.bags;
        acc.boughtAmount += tx.grainAmount;
        acc.boughtPayableKg += tx.payableWeightKg > 0 ? tx.payableWeightKg : tx.netWeightKg;
      } else {
        acc.loadedKg += tx.netWeightKg;
        acc.loadedBags += tx.bags;
        acc.loadedAmount += tx.grainAmount;
      }
    }

    for (final adj in adjustments) {
      final acc = map[adj.varietyId];
      if (acc == null) continue;
      acc.adjustedKg += adj.signedWeightKg;
      acc.adjustedBags += adj.signedBags;
      if (adj.type != AdjustmentType.shortage) {
        if (adj.ratePerKg > 0) {
          acc.addedAdjustedKg += adj.weightKg;
          acc.adjustedOpeningValue += adj.weightKg * adj.ratePerKg;
        }
      }
    }

    return map.values
        .map(
          (a) => VarietyStockSummary(
            variety: a.variety,
            boughtKg: a.boughtKg,
            boughtBags: a.boughtBags,
            boughtAmount: a.boughtAmount,
            boughtPayableKg: a.boughtPayableKg,
            loadedKg: a.loadedKg,
            loadedBags: a.loadedBags,
            loadedAmount: a.loadedAmount,
            adjustedKg: a.adjustedKg,
            adjustedBags: a.adjustedBags,
            addedAdjustedKg: a.addedAdjustedKg,
            adjustedOpeningValue: a.adjustedOpeningValue,
          ),
        )
        .toList();
  }

  /// Day-wise stock register of one variety with running opening/closing stock.
  /// Returned newest day first.
  static List<VarietyStockDay> buildVarietyStockRegister({
    required int varietyId,
    required List<PaddyTransaction> transactions,
    required List<StockAdjustment> adjustments,
    required Map<int, String> partyNames,
  }) {
    final entries = <VarietyStockEntry>[];
    final money = <DateTime, List<double>>{}; // day -> [amount, payableKg]
    DateTime dayOf(DateTime d) => DateTime(d.year, d.month, d.day);

    for (final tx in transactions) {
      if (tx.varietyId != varietyId) continue;
      final buy = tx.type == TransactionType.buying;
      entries.add(
        VarietyStockEntry(
          date: tx.date,
          label: partyNames[tx.partyId] ?? 'Unknown Party',
          detail: tx.slipNumber,
          signedKg: buy ? tx.netWeightKg : -tx.netWeightKg,
          signedBags: buy ? tx.bags : -tx.bags,
          ratePerKg: tx.ratePerKg,
          isBuying: buy,
          isLoading: !buy,
          transactionId: tx.id,
        ),
      );
      if (buy) {
        final m = money.putIfAbsent(dayOf(tx.date), () => [0, 0]);
        m[0] += tx.grainAmount;
        m[1] += tx.payableWeightKg > 0 ? tx.payableWeightKg : tx.netWeightKg;
      }
    }
    for (final a in adjustments) {
      if (a.varietyId != varietyId) continue;
      entries.add(
        VarietyStockEntry(
          date: a.date,
          label: a.type.label,
          detail: a.reason,
          signedKg: a.signedWeightKg,
          signedBags: a.signedBags,
          ratePerKg: a.ratePerKg,
          isBuying: false,
          isLoading: false,
          adjustmentId: a.id,
        ),
      );
    }
    entries.sort((a, b) => a.date.compareTo(b.date));

    final byDay = <DateTime, List<VarietyStockEntry>>{};
    for (final e in entries) {
      byDay.putIfAbsent(dayOf(e.date), () => []).add(e);
    }
    final days = byDay.keys.toList()..sort();

    var runKg = 0.0;
    var runBags = 0;
    final out = <VarietyStockDay>[];
    for (final d in days) {
      final list = byDay[d]!;
      double inKg = 0, outKg = 0, adjKg = 0;
      int inBags = 0, outBags = 0, adjBags = 0;
      for (final e in list) {
        if (e.isBuying) {
          inKg += e.signedKg;
          inBags += e.signedBags;
        } else if (e.isLoading) {
          outKg -= e.signedKg;
          outBags -= e.signedBags;
        } else {
          adjKg += e.signedKg;
          adjBags += e.signedBags;
        }
      }
      final m = money[d] ?? const [0.0, 0.0];
      final day = VarietyStockDay(
        day: d,
        openingKg: runKg,
        openingBags: runBags,
        inKg: inKg,
        inBags: inBags,
        outKg: outKg,
        outBags: outBags,
        adjustKg: adjKg,
        adjustBags: adjBags,
        purchaseAmount: m[0],
        purchasePayableKg: m[1],
        entries: List.unmodifiable(list.reversed),
      );
      runKg = day.closingKg;
      runBags = day.closingBags;
      out.add(day);
    }
    return out.reversed.toList();
  }

  static List<PartySummary> computePartySummaries({
    required List<Party> parties,
    required List<PaddyTransaction> transactions,
    required List<PaymentRecord> payments,
  }) {
    final map = <int, _PartyAcc>{for (final p in parties) p.id: _PartyAcc(p)};

    for (final tx in transactions) {
      final acc = map[tx.partyId];
      if (acc == null) continue;
      acc.txCount += 1;
      if (tx.type == TransactionType.buying) {
        acc.buyingKg += tx.netWeightKg;
        acc.buyingBags += tx.bags;
        acc.buyingTotal += tx.totalAmount;
        acc.totalPaidOut += tx.paidNowAmount;
      } else {
        acc.loadingKg += tx.netWeightKg;
        acc.loadingBags += tx.bags;
        acc.loadingTotal += tx.totalAmount;
        acc.totalReceivedIn += tx.paidNowAmount;
      }
    }

    for (final pay in payments) {
      final acc = map[pay.partyId];
      if (acc == null) continue;
      if (pay.direction == PaymentDirection.paid) {
        acc.totalPaidOut += pay.amount;
      } else {
        acc.totalReceivedIn += pay.amount;
      }
    }

    return map.values
        .map(
          (a) => PartySummary(
            party: a.party,
            buyingKg: a.buyingKg,
            buyingBags: a.buyingBags,
            buyingTotal: a.buyingTotal,
            loadingKg: a.loadingKg,
            loadingBags: a.loadingBags,
            loadingTotal: a.loadingTotal,
            totalPaidOut: a.totalPaidOut,
            totalReceivedIn: a.totalReceivedIn,
            transactionCount: a.txCount,
          ),
        )
        .toList();
  }

  static List<LabourerSummary> computeLabourerSummaries({
    required List<Labourer> labourers,
    required List<LabourWage> wages,
    required List<LabourPayment> payments,
  }) {
    return labourers.map((l) {
      final w = wages.where((x) => x.labourerId == l.id).toList();
      final paid = payments.where((x) => x.labourerId == l.id).fold<double>(0, (s, x) => s + x.amount);
      final days = w.map((x) => DateTime(x.date.year, x.date.month, x.date.day)).toSet();
      DateTime? last;
      for (final x in w) {
        if (last == null || x.date.isAfter(last)) last = x.date;
      }
      return LabourerSummary(
        labourer: l,
        totalQuintals: w.fold(0.0, (s, x) => s + x.quintals),
        totalWages: w.fold(0.0, (s, x) => s + x.amount),
        totalPaid: paid,
        workDays: days.length,
        lastWorkDate: last,
      );
    }).toList();
  }

  /// Paddy weighed on [day] from buying and loading slips (gross kanta weight).
  static DailyWeighing computeDailyWeighing({required DateTime day, required List<PaddyTransaction> transactions}) {
    var buyKg = 0.0, base = 0.0, loadKg = 0.0;
    var count = 0;
    for (final t in transactions) {
      if (t.date.year != day.year || t.date.month != day.month || t.date.day != day.day) continue;
      count += 1;
      if (t.type == TransactionType.buying) {
        buyKg += t.grossWeightKg;
        base += t.grossWeightKg * t.ratePerKg;
      } else {
        loadKg += t.grossWeightKg;
      }
    }
    return DailyWeighing(
      date: DateTime(day.year, day.month, day.day),
      buyingKg: buyKg,
      buyingAmountBase: base,
      loadingKg: loadKg,
      slipCount: count,
    );
  }

  /// For every party with an outstanding balance, finds the slips that are
  /// still unpaid (payments are assumed to clear the oldest slips first) and
  /// returns the earliest promised payment date among them. Slips without a
  /// due date are ignored for the date, so parties with no dated slips are left out.
  static List<PaymentDue> computePaymentDues({
    required List<PartySummary> summaries,
    required List<PaddyTransaction> transactions,
  }) {
    final result = <PaymentDue>[];
    for (final s in summaries) {
      final balance = s.netBalance;
      if (balance.abs() < 0.5) continue;
      final isPayable = balance < 0;
      final wantType = isPayable ? TransactionType.buying : TransactionType.loading;
      final slips = transactions.where((t) => t.partyId == s.party.id && t.type == wantType).toList()
        ..sort((a, b) {
          final c = b.date.compareTo(a.date);
          return c != 0 ? c : b.id.compareTo(a.id);
        });

      var remaining = balance.abs();
      DateTime? earliest;
      var unpaid = 0;
      for (final t in slips) {
        if (remaining <= 0.5) break;
        final slipDue = t.balanceOnSlip;
        if (slipDue <= 0) continue;
        unpaid += 1;
        remaining -= slipDue;
        final d = t.paymentDueDate;
        if (d != null && (earliest == null || d.isBefore(earliest))) earliest = d;
      }
      if (earliest == null) continue;
      result.add(
        PaymentDue(
          party: s.party,
          amountDue: balance.abs(),
          dueDate: earliest,
          unpaidSlipCount: unpaid,
          isPayable: isPayable,
        ),
      );
    }
    result.sort((a, b) => a.dueDate.compareTo(b.dueDate));
    return result;
  }

  static List<LedgerEntry> buildPartyLedger({
    required Party party,
    required List<PaddyTransaction> transactions,
    required List<PaymentRecord> payments,
    required Map<int, String> varietyNames,
  }) {
    final raw = <_RawLedgerItem>[];

    for (final tx in transactions.where((t) => t.partyId == party.id)) {
      final vName = varietyNames[tx.varietyId] ?? 'Paddy';
      if (tx.type == TransactionType.buying) {
        raw.add(
          _RawLedgerItem(
            date: tx.date,
            order: tx.id,
            title: 'Buy • ${tx.slipNumber}',
            subtitle:
                '$vName • ${tx.bags} bags • ${tx.netWeightKg.toStringAsFixed(1)} kg @ ₹${tx.ratePerKg.toStringAsFixed(2)}/kg',
            debit: 0.0,
            credit: tx.totalAmount,
            tx: tx,
          ),
        );
        if (tx.paidNowAmount > 0) {
          raw.add(
            _RawLedgerItem(
              date: tx.date.add(const Duration(seconds: 1)),
              order: tx.id,
              title: 'Paid on ${tx.slipNumber}',
              subtitle: tx.paymentMode,
              debit: tx.paidNowAmount,
              credit: 0.0,
              tx: tx,
            ),
          );
        }
      } else {
        raw.add(
          _RawLedgerItem(
            date: tx.date,
            order: tx.id,
            title: 'Load • ${tx.slipNumber}',
            subtitle:
                '$vName • ${tx.bags} bags • ${tx.netWeightKg.toStringAsFixed(1)} kg @ ₹${tx.ratePerKg.toStringAsFixed(2)}/kg',
            debit: tx.totalAmount,
            credit: 0.0,
            tx: tx,
          ),
        );
        if (tx.paidNowAmount > 0) {
          raw.add(
            _RawLedgerItem(
              date: tx.date.add(const Duration(seconds: 1)),
              order: tx.id,
              title: 'Received on ${tx.slipNumber}',
              subtitle: tx.paymentMode,
              debit: 0.0,
              credit: tx.paidNowAmount,
              tx: tx,
            ),
          );
        }
      }
    }

    for (final pay in payments.where((p) => p.partyId == party.id)) {
      if (pay.direction == PaymentDirection.paid) {
        raw.add(
          _RawLedgerItem(
            date: pay.date,
            order: pay.id,
            title: 'Payment Paid',
            subtitle: [pay.mode, pay.reference, pay.notes].where((s) => s.trim().isNotEmpty).join(' • '),
            debit: pay.amount,
            credit: 0.0,
            payment: pay,
          ),
        );
      } else {
        raw.add(
          _RawLedgerItem(
            date: pay.date,
            order: pay.id,
            title: 'Payment Received',
            subtitle: [pay.mode, pay.reference, pay.notes].where((s) => s.trim().isNotEmpty).join(' • '),
            debit: 0.0,
            credit: pay.amount,
            payment: pay,
          ),
        );
      }
    }

    raw.sort((a, b) {
      final cmp = a.date.compareTo(b.date);
      if (cmp != 0) return cmp;
      return a.order.compareTo(b.order);
    });

    final entries = <LedgerEntry>[];
    var balance = party.openingBalance;
    if (party.openingBalance != 0) {
      entries.add(
        LedgerEntry(
          date: party.createdAt,
          title: 'Opening Balance',
          subtitle: party.openingBalance > 0 ? 'Receivable' : 'Payable',
          debit: party.openingBalance > 0 ? party.openingBalance : 0.0,
          credit: party.openingBalance < 0 ? party.openingBalance.abs() : 0.0,
          runningBalance: balance,
          isOpening: true,
        ),
      );
    }

    for (final item in raw) {
      balance += item.debit - item.credit;
      entries.add(
        LedgerEntry(
          date: item.date,
          title: item.title,
          subtitle: item.subtitle,
          debit: item.debit,
          credit: item.credit,
          runningBalance: balance,
          transaction: item.tx,
          payment: item.payment,
        ),
      );
    }

    return entries;
  }

  /// Weighted average buying rate of each variety, per day and for the whole
  /// period [start]..[end] (dates inclusive). Rows are sorted newest day first,
  /// then by variety name; the period totals are sorted by quantity bought.
  static ({List<VarietyBuyingRate> daily, List<VarietyBuyingRate> period}) computeVarietyBuyingRates({
    required List<PaddyTransaction> transactions,
    required Map<int, String> varietyNames,
    required DateTime start,
    required DateTime end,
  }) {
    final startDay = DateTime(start.year, start.month, start.day);
    final endDay = DateTime(end.year, end.month, end.day);
    final daily = <(DateTime, int), _RateAcc>{};
    final period = <int, _RateAcc>{};

    for (final tx in transactions) {
      if (tx.type != TransactionType.buying) continue;
      final d = DateTime(tx.date.year, tx.date.month, tx.date.day);
      if (d.isBefore(startDay) || d.isAfter(endDay)) continue;
      final name = varietyNames[tx.varietyId] ?? 'Unknown Variety';
      // Old slips without a payable weight fall back to net weight.
      final kg = tx.payableWeightKg > 0 ? tx.payableWeightKg : tx.netWeightKg;
      final grain = tx.grainAmount > 0 ? tx.grainAmount : kg * tx.ratePerKg;
      daily.putIfAbsent((d, tx.varietyId), () => _RateAcc(tx.varietyId, name, d)).add(tx, kg, grain);
      period.putIfAbsent(tx.varietyId, () => _RateAcc(tx.varietyId, name, null)).add(tx, kg, grain);
    }

    final dailyRows = daily.values.map((a) => a.build()).toList()
      ..sort((a, b) {
        final c = b.day!.compareTo(a.day!);
        return c != 0 ? c : a.varietyName.toLowerCase().compareTo(b.varietyName.toLowerCase());
      });
    final periodRows = period.values.map((a) => a.build()).toList()..sort((a, b) => b.payableKg.compareTo(a.payableKg));
    return (daily: dailyRows, period: periodRows);
  }

  static PeriodSummary computePeriodSummary({
    required List<PaddyTransaction> transactions,
    required DateTime start,
    required DateTime end,
  }) {
    final startDay = DateTime(start.year, start.month, start.day);
    final endDay = DateTime(end.year, end.month, end.day);

    final byDay = <DateTime, _DayAcc>{};
    var totalBuyKg = 0.0;
    var totalBuyBags = 0;
    var totalBuyGrain = 0.0;
    var totalBuyAmount = 0.0;
    var totalLoadKg = 0.0;
    var totalLoadBags = 0;
    var totalLoadGrain = 0.0;
    var totalLoadAmount = 0.0;
    var buyCount = 0;
    var loadCount = 0;

    var moistSum = 0.0;
    var moistCount = 0;
    var minBuyRate = double.infinity;
    var maxBuyRate = 0.0;

    for (final tx in transactions) {
      final d = DateTime(tx.date.year, tx.date.month, tx.date.day);
      if (d.isBefore(startDay) || d.isAfter(endDay)) continue;

      final acc = byDay.putIfAbsent(d, () => _DayAcc(d));
      if (tx.type == TransactionType.buying) {
        acc.buyKg += tx.netWeightKg;
        acc.buyBags += tx.bags;
        acc.buyGrain += tx.grainAmount;
        acc.buyAmount += tx.totalAmount;
        acc.buySlips += 1;
        totalBuyKg += tx.netWeightKg;
        totalBuyBags += tx.bags;
        totalBuyGrain += tx.grainAmount;
        totalBuyAmount += tx.totalAmount;
        buyCount += 1;
        if (tx.moisturePercent != null && tx.moisturePercent! > 0) {
          acc.moistSum += tx.moisturePercent!;
          acc.moistCount += 1;
          moistSum += tx.moisturePercent!;
          moistCount += 1;
        }
        if (tx.ratePerKg > 0) {
          if (tx.ratePerKg < minBuyRate) minBuyRate = tx.ratePerKg;
          if (tx.ratePerKg > maxBuyRate) maxBuyRate = tx.ratePerKg;
        }
      } else {
        acc.loadKg += tx.netWeightKg;
        acc.loadBags += tx.bags;
        acc.loadGrain += tx.grainAmount;
        acc.loadAmount += tx.totalAmount;
        acc.loadSlips += 1;
        totalLoadKg += tx.netWeightKg;
        totalLoadBags += tx.bags;
        totalLoadGrain += tx.grainAmount;
        totalLoadAmount += tx.totalAmount;
        loadCount += 1;
      }
    }

    final sortedDays = byDay.values.toList()..sort((a, b) => a.day.compareTo(b.day));

    final dailyMetrics = sortedDays
        .map(
          (a) => DailyMetric(
            day: a.day,
            buyingKg: a.buyKg,
            buyingBags: a.buyBags,
            buyingAmount: a.buyAmount,
            buyingWeightedRateKg: a.buyKg > 0 ? a.buyGrain / a.buyKg : 0.0,
            loadingKg: a.loadKg,
            loadingBags: a.loadBags,
            loadingAmount: a.loadAmount,
            loadingWeightedRateKg: a.loadKg > 0 ? a.loadGrain / a.loadKg : 0.0,
            avgMoisture: a.moistCount > 0 ? a.moistSum / a.moistCount : null,
            buyingSlips: a.buySlips,
            loadingSlips: a.loadSlips,
          ),
        )
        .toList();

    final calendarDays = endDay.difference(startDay).inDays + 1;
    return PeriodSummary(
      start: startDay,
      end: endDay,
      activeDays: dailyMetrics.length,
      calendarDays: calendarDays < 1 ? 1 : calendarDays,
      totalBuyingKg: totalBuyKg,
      totalBuyingBags: totalBuyBags,
      totalBuyingAmount: totalBuyAmount,
      totalLoadingKg: totalLoadKg,
      totalLoadingBags: totalLoadBags,
      totalLoadingAmount: totalLoadAmount,
      avgBuyingRatePerKg: totalBuyKg > 0 ? totalBuyGrain / totalBuyKg : 0.0,
      avgLoadingRatePerKg: totalLoadKg > 0 ? totalLoadGrain / totalLoadKg : 0.0,
      avgMoisturePercent: moistCount > 0 ? moistSum / moistCount : null,
      minBuyingRatePerKg: minBuyRate == double.infinity ? 0.0 : minBuyRate,
      maxBuyingRatePerKg: maxBuyRate,
      dailyMetrics: dailyMetrics,
      buyingCount: buyCount,
      loadingCount: loadCount,
    );
  }
}

class _VarAcc {
  _VarAcc(this.variety);
  final PaddyVariety variety;
  double boughtKg = 0;
  int boughtBags = 0;
  double boughtAmount = 0;
  double boughtPayableKg = 0;
  double loadedKg = 0;
  int loadedBags = 0;
  double loadedAmount = 0;
  double adjustedKg = 0;
  int adjustedBags = 0;
  double addedAdjustedKg = 0;
  double adjustedOpeningValue = 0;
}

class _RateAcc {
  _RateAcc(this.varietyId, this.name, this.day);
  final int varietyId;
  final String name;
  final DateTime? day;
  int slips = 0;
  int bags = 0;
  double kg = 0;
  double grain = 0;
  double minRate = double.infinity;
  double maxRate = 0;

  void add(PaddyTransaction tx, double payableKg, double grainAmount) {
    slips += 1;
    bags += tx.bags;
    kg += payableKg;
    grain += grainAmount;
    if (tx.ratePerKg > 0) {
      if (tx.ratePerKg < minRate) minRate = tx.ratePerKg;
      if (tx.ratePerKg > maxRate) maxRate = tx.ratePerKg;
    }
  }

  VarietyBuyingRate build() => VarietyBuyingRate(
    varietyId: varietyId,
    varietyName: name,
    day: day,
    slips: slips,
    bags: bags,
    payableKg: kg,
    grainAmount: grain,
    minRatePerKg: minRate.isFinite ? minRate : 0,
    maxRatePerKg: maxRate,
  );
}

class _PartyAcc {
  _PartyAcc(this.party);
  final Party party;
  double buyingKg = 0;
  int buyingBags = 0;
  double buyingTotal = 0;
  double loadingKg = 0;
  int loadingBags = 0;
  double loadingTotal = 0;
  double totalPaidOut = 0;
  double totalReceivedIn = 0;
  int txCount = 0;
}

class _RawLedgerItem {
  _RawLedgerItem({
    required this.date,
    required this.order,
    required this.title,
    required this.subtitle,
    required this.debit,
    required this.credit,
    this.tx,
    this.payment,
  });

  final DateTime date;
  final int order;
  final String title;
  final String subtitle;
  final double debit;
  final double credit;
  final PaddyTransaction? tx;
  final PaymentRecord? payment;
}

class _DayAcc {
  _DayAcc(this.day);
  final DateTime day;
  double buyKg = 0;
  int buyBags = 0;
  double buyGrain = 0;
  double buyAmount = 0;
  int buySlips = 0;
  double loadKg = 0;
  int loadBags = 0;
  double loadGrain = 0;
  double loadAmount = 0;
  int loadSlips = 0;
  double moistSum = 0;
  int moistCount = 0;
}
