import 'paddy_transaction.dart';
import 'paddy_variety.dart';
import 'party.dart';
import 'payment.dart';

class VarietyStockSummary {
  const VarietyStockSummary({
    required this.variety,
    required this.boughtKg,
    required this.boughtBags,
    required this.boughtAmount,
    this.boughtPayableKg = 0,
    required this.loadedKg,
    required this.loadedBags,
    required this.loadedAmount,
    required this.adjustedKg,
    required this.adjustedBags,
    required this.addedAdjustedKg,
    required this.adjustedOpeningValue,
  });

  final PaddyVariety variety;
  final double boughtKg;
  final int boughtBags;
  final double boughtAmount;

  /// Weight paid to farmers (after dhalta/bori/labour cuts).
  final double boughtPayableKg;
  final double loadedKg;
  final int loadedBags;
  final double loadedAmount;
  final double adjustedKg;
  final int adjustedBags;
  final double addedAdjustedKg;
  final double adjustedOpeningValue;

  double get availableKg => boughtKg + adjustedKg - loadedKg;
  int get availableBags => boughtBags + adjustedBags - loadedBags;

  double get avgBuyingRatePerKg {
    final totalInKg = boughtKg + addedAdjustedKg;
    final totalInValue = boughtAmount + adjustedOpeningValue;
    if (totalInKg <= 0) return 0.0;
    return totalInValue / totalInKg;
  }

  /// Purchase quintals used for the average: paid weight of buying slips plus
  /// opening stock entered with a rate.
  double get purchaseQuintals => (boughtPayableKg + addedAdjustedKg) / 100;
  double get purchaseAmount => boughtAmount + adjustedOpeningValue;

  /// Average purchase rate = total purchase amount ÷ total purchase quintals.
  double get avgPurchaseRatePerQuintal => purchaseQuintals > 0 ? purchaseAmount / purchaseQuintals : 0.0;
  double get availableQuintals => availableKg / 100;
  double get loadedQuintals => loadedKg / 100;

  double get avgLoadingRatePerKg => loadedKg > 0 ? loadedAmount / loadedKg : 0.0;
  double get estimatedStockValue => availableKg > 0 ? availableKg * avgBuyingRatePerKg : 0.0;
  double get avgMarginPerKg =>
      (avgBuyingRatePerKg > 0 && avgLoadingRatePerKg > 0)
          ? avgLoadingRatePerKg - avgBuyingRatePerKg
          : 0.0;
  double get realizedProfit =>
      (loadedKg > 0 && avgBuyingRatePerKg > 0)
          ? loadedAmount - (loadedKg * avgBuyingRatePerKg)
          : 0.0;
}

class PartySummary {
  const PartySummary({
    required this.party,
    required this.buyingKg,
    required this.buyingBags,
    required this.buyingTotal,
    required this.loadingKg,
    required this.loadingBags,
    required this.loadingTotal,
    required this.totalPaidOut,
    required this.totalReceivedIn,
    required this.transactionCount,
  });

  final Party party;
  final double buyingKg;
  final int buyingBags;
  final double buyingTotal;
  final double loadingKg;
  final int loadingBags;
  final double loadingTotal;
  final double totalPaidOut;
  final double totalReceivedIn;
  final int transactionCount;

  /// Signed balance:
  /// Positive (+) = Party owes us (To Receive).
  /// Negative (-) = We owe party (To Pay).
  double get netBalance =>
      party.openingBalance + loadingTotal - totalReceivedIn - buyingTotal + totalPaidOut;

  /// Slips, payments or an old balance: such a party must not be deleted.
  bool get hasRecords =>
      transactionCount > 0 || totalPaidOut != 0 || totalReceivedIn != 0 || party.openingBalance != 0;

  double get totalTradedKg => buyingKg + loadingKg;
  int get totalTradedBags => buyingBags + loadingBags;
}

class LedgerEntry {
  const LedgerEntry({
    required this.date,
    required this.title,
    required this.subtitle,
    required this.debit,
    required this.credit,
    required this.runningBalance,
    this.transaction,
    this.payment,
    this.isOpening = false,
  });

  final DateTime date;
  final String title;
  final String subtitle;

  /// Increases what party owes us (Loading bill, or Payment paid to supplier).
  final double debit;

  /// Increases what we owe party (Buying bill, or Payment received from buyer).
  final double credit;

  /// Running signed balance (+ = To Receive, - = To Pay).
  final double runningBalance;
  final PaddyTransaction? transaction;
  final PaymentRecord? payment;
  final bool isOpening;
}

class DailyMetric {
  const DailyMetric({
    required this.day,
    required this.buyingKg,
    required this.buyingBags,
    required this.buyingAmount,
    required this.buyingWeightedRateKg,
    required this.loadingKg,
    required this.loadingBags,
    required this.loadingAmount,
    required this.loadingWeightedRateKg,
    required this.avgMoisture,
    required this.buyingSlips,
    required this.loadingSlips,
  });

  final DateTime day;
  final double buyingKg;
  final int buyingBags;
  final double buyingAmount;
  final double buyingWeightedRateKg;
  final double loadingKg;
  final int loadingBags;
  final double loadingAmount;
  final double loadingWeightedRateKg;
  final double? avgMoisture;
  final int buyingSlips;
  final int loadingSlips;

  double get netFlowKg => buyingKg - loadingKg;
  double get marginPerKg =>
      (buyingWeightedRateKg > 0 && loadingWeightedRateKg > 0)
          ? loadingWeightedRateKg - buyingWeightedRateKg
          : 0.0;
}

class PeriodSummary {
  const PeriodSummary({
    required this.start,
    required this.end,
    required this.activeDays,
    required this.calendarDays,
    required this.totalBuyingKg,
    required this.totalBuyingBags,
    required this.totalBuyingAmount,
    required this.totalLoadingKg,
    required this.totalLoadingBags,
    required this.totalLoadingAmount,
    required this.avgBuyingRatePerKg,
    required this.avgLoadingRatePerKg,
    required this.avgMoisturePercent,
    required this.minBuyingRatePerKg,
    required this.maxBuyingRatePerKg,
    required this.dailyMetrics,
    required this.buyingCount,
    required this.loadingCount,
  });

  final DateTime start;
  final DateTime end;
  final int activeDays;
  final int calendarDays;
  final double totalBuyingKg;
  final int totalBuyingBags;
  final double totalBuyingAmount;
  final double totalLoadingKg;
  final int totalLoadingBags;
  final double totalLoadingAmount;
  final double avgBuyingRatePerKg;
  final double avgLoadingRatePerKg;
  final double? avgMoisturePercent;
  final double minBuyingRatePerKg;
  final double maxBuyingRatePerKg;
  final List<DailyMetric> dailyMetrics;
  final int buyingCount;
  final int loadingCount;

  int get divisorDays => activeDays > 0 ? activeDays : 1;
  double get avgDailyBuyingKg => activeDays > 0 ? totalBuyingKg / activeDays : 0.0;
  double get avgDailyBuyingBags => activeDays > 0 ? totalBuyingBags / activeDays : 0.0;
  double get avgDailyLoadingKg => activeDays > 0 ? totalLoadingKg / activeDays : 0.0;
  double get avgDailyLoadingBags => activeDays > 0 ? totalLoadingBags / activeDays : 0.0;
  double get avgMarginPerKg =>
      (avgBuyingRatePerKg > 0 && avgLoadingRatePerKg > 0)
          ? avgLoadingRatePerKg - avgBuyingRatePerKg
          : 0.0;
  double get estimatedGrossProfit =>
      (totalLoadingKg > 0 && avgBuyingRatePerKg > 0)
          ? totalLoadingAmount - (totalLoadingKg * avgBuyingRatePerKg)
          : 0.0;
}

/// A party we still owe money to (or who owes us), with the earliest promised
/// payment date among the slips that are still unpaid.
class PaymentDue {
  const PaymentDue({
    required this.party,
    required this.amountDue,
    required this.dueDate,
    required this.unpaidSlipCount,
    required this.isPayable,
  });

  final Party party;
  final double amountDue;
  final DateTime dueDate;
  final int unpaidSlipCount;

  /// true = we pay the party (farmer); false = party pays us (mill/buyer).
  final bool isPayable;

  int daysLeft(DateTime today) {
    final t = DateTime(today.year, today.month, today.day);
    final d = DateTime(dueDate.year, dueDate.month, dueDate.day);
    return d.difference(t).inDays;
  }
}

/// Buying of one variety, either on one day ([day] set) or over a whole period.
/// The average rate is weighted by the weight paid for:
/// total grain amount / total payable kg.
class VarietyBuyingRate {
  const VarietyBuyingRate({
    required this.varietyId,
    required this.varietyName,
    this.day,
    required this.slips,
    required this.bags,
    required this.payableKg,
    required this.grainAmount,
    required this.minRatePerKg,
    required this.maxRatePerKg,
  });

  final int varietyId;
  final String varietyName;
  final DateTime? day;
  final int slips;
  final int bags;
  final double payableKg;
  final double grainAmount;
  final double minRatePerKg;
  final double maxRatePerKg;

  double get avgRatePerKg => payableKg > 0 ? grainAmount / payableKg : 0.0;
  double get avgRatePerQuintal => avgRatePerKg * 100;
  double get quintals => payableKg / 100;
  bool get hasRateSpread => maxRatePerKg - minRatePerKg > 0.0001;
}

/// One movement in a variety's stock register.
class VarietyStockEntry {
  const VarietyStockEntry({
    required this.date,
    required this.label,
    required this.detail,
    required this.signedKg,
    required this.signedBags,
    required this.ratePerKg,
    required this.isBuying,
    required this.isLoading,
    this.transactionId,
    this.adjustmentId,
  });

  /// The slip or adjustment this line came from, so it can be opened and edited.
  final int? transactionId;
  final int? adjustmentId;
  final DateTime date;
  final String label; // party name or adjustment type
  final String detail; // slip no. or reason
  final double signedKg; // + in, - out
  final int signedBags;
  final double ratePerKg;
  final bool isBuying;
  final bool isLoading;
}

/// One day in a variety's stock register: opening + in - out ± adjust = closing.
class VarietyStockDay {
  const VarietyStockDay({
    required this.day,
    required this.openingKg,
    required this.openingBags,
    required this.inKg,
    required this.inBags,
    required this.outKg,
    required this.outBags,
    required this.adjustKg,
    required this.adjustBags,
    required this.purchaseAmount,
    required this.purchasePayableKg,
    required this.entries,
  });

  final DateTime day;
  final double openingKg;
  final int openingBags;
  final double inKg;
  final int inBags;
  final double outKg;
  final int outBags;
  final double adjustKg;
  final int adjustBags;
  final double purchaseAmount;
  final double purchasePayableKg;
  final List<VarietyStockEntry> entries;

  double get closingKg => openingKg + inKg - outKg + adjustKg;
  int get closingBags => openingBags + inBags - outBags + adjustBags;

  /// Day's average purchase rate = purchase amount ÷ purchase quintals.
  double get avgPurchasePerQuintal => purchasePayableKg > 0 ? purchaseAmount / (purchasePayableKg / 100) : 0.0;
}
