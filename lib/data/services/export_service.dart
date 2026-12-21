import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../domain/models/analytics.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/paddy_transaction.dart';
import '../../domain/models/party.dart';
import '../../ui/core/utils/formatters.dart';
import 'export_platform.dart';

class ExportService {
  const ExportService._();

  static String _csvCell(Object? value) {
    final str = (value ?? '').toString().replaceAll('"', '""');
    if (str.contains(',') || str.contains('"') || str.contains('\n')) {
      return '"$str"';
    }
    return str;
  }

  // --- JSON Backup & Restore ---

  static Future<void> shareJsonBackup(Map<String, Object?> payload) async {
    final name = 'dhan_backup_${AppFormat.fileTimestamp(DateTime.now())}.json';
    const encoder = JsonEncoder.withIndent('  ');
    final bytes = Uint8List.fromList(utf8.encode(encoder.convert(payload)));
    await saveAndShareBytes(
      bytes: bytes,
      filename: name,
      mimeType: 'application/json',
      subject: 'Dhan Manager Backup',
      text: 'Save this JSON backup file safely (Google Drive / WhatsApp / Storage).',
    );
  }

  static Future<Map<String, Object?>?> pickJsonBackup() async {
    final picked = await FilePicker.pickFile(
      dialogTitle: 'Select Dhan Manager Backup (.json)',
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (picked == null) return null;

    final bytes = await picked.readAsBytes();
    final content = utf8.decode(bytes);
    final decoded = jsonDecode(content);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Invalid backup format.');
    }
    if (!decoded.containsKey('parties') || !decoded.containsKey('transactions')) {
      throw const FormatException('Backup file is missing required Dhan Manager tables.');
    }
    return decoded;
  }

  // --- CSV Exports ---

  static Future<void> shareTransactionsCsv({
    required List<PaddyTransaction> transactions,
    required Map<int, String> partyNames,
    required Map<int, String> varietyNames,
    String filePrefix = 'dhan_records',
    String? subject,
    String? text,
  }) async {
    final buf = StringBuffer();
    buf.writeln(
      [
        'Date',
        'Type',
        'Slip No',
        'Party',
        'Variety',
        'Bags',
        'Gross (kg)',
        'Tare (kg)',
        'Net (kg)',
        'Net (qtl)',
        'Moisture (%)',
        'Cut (%)',
        'Payable Wt (kg)',
        'Rate (Rs/kg)',
        'Rate (Rs/qtl)',
        'Grain Amount',
        'Labour',
        'Weighing',
        'Freight',
        'Other',
        'Total Amount',
        'Paid/Received Now',
        'Payment Mode',
        'Vehicle No',
        'Driver',
        'Destination',
        'Notes',
        'Dhalta g/bag',
        'Bori g/bag',
        'Labour g/bag',
        'Payment Due Date',
        'Loose kg',
      ].map(_csvCell).join(','),
    );

    for (final tx in transactions) {
      buf.writeln(
        [
          AppFormat.date(tx.date),
          tx.type.label,
          tx.slipNumber,
          partyNames[tx.partyId] ?? '',
          varietyNames[tx.varietyId] ?? '',
          tx.bags,
          tx.grossWeightKg.toStringAsFixed(2),
          tx.tareWeightKg.toStringAsFixed(2),
          tx.netWeightKg.toStringAsFixed(2),
          tx.netWeightQuintal.toStringAsFixed(3),
          tx.moisturePercent?.toStringAsFixed(1) ?? '',
          tx.moistureCutPercent.toStringAsFixed(2),
          tx.payableWeightKg.toStringAsFixed(2),
          tx.ratePerKg.toStringAsFixed(2),
          tx.ratePerQuintal.toStringAsFixed(2),
          tx.grainAmount.toStringAsFixed(2),
          tx.labourCharge.toStringAsFixed(2),
          tx.weighingCharge.toStringAsFixed(2),
          tx.freightCharge.toStringAsFixed(2),
          tx.otherCharge.toStringAsFixed(2),
          tx.totalAmount.toStringAsFixed(2),
          tx.paidNowAmount.toStringAsFixed(2),
          tx.paymentMode,
          tx.vehicleNo,
          tx.driverName,
          tx.destination,
          tx.notes,
          (tx.dhaltaKgPerBag * 1000).round(),
          (tx.boriKgPerBag * 1000).round(),
          (tx.labourKgPerBag * 1000).round(),
          tx.paymentDueDate != null ? AppFormat.date(tx.paymentDueDate!) : '',
          tx.looseWeightKg > 0 ? tx.looseWeightKg.toStringAsFixed(2) : '',
        ].map(_csvCell).join(','),
      );
    }

    final filename = '${filePrefix}_${AppFormat.fileTimestamp(DateTime.now())}.csv';
    await saveAndShareBytes(
      bytes: Uint8List.fromList(utf8.encode(buf.toString())),
      filename: filename,
      mimeType: 'text/csv',
      subject: subject ?? 'Dhan Manager Records Export',
      text: text ?? '${transactions.length} paddy records exported as CSV.',
    );
  }

  /// Shares any simple table as CSV (used for farmer list and labour register).
  static Future<void> shareTableCsv({
    required List<String> headers,
    required List<List<Object?>> rows,
    required String filePrefix,
    String? subject,
  }) async {
    final buf = StringBuffer()..writeln(headers.map(_csvCell).join(','));
    for (final r in rows) {
      buf.writeln(r.map(_csvCell).join(','));
    }
    await saveAndShareBytes(
      bytes: Uint8List.fromList(utf8.encode(buf.toString())),
      filename: '${filePrefix}_${AppFormat.fileTimestamp(DateTime.now())}.csv',
      mimeType: 'text/csv',
      subject: subject,
      text: subject,
    );
  }

  /// Shares a simple titled table as a printable A4 PDF.
  static Future<void> shareTablePdf({
    required String title,
    required String subtitle,
    required List<String> headers,
    required List<List<String>> rows,
    required AppSettings settings,
    required String filePrefix,
    List<String> footerLines = const [],
    Map<int, pw.Alignment>? cellAlignments,
  }) async {
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Text(settings.businessName, style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
          if (settings.address.isNotEmpty) pw.Text(settings.address, style: const pw.TextStyle(fontSize: 9)),
          if (settings.phone.isNotEmpty) pw.Text('Ph: ${settings.phone}', style: const pw.TextStyle(fontSize: 9)),
          pw.SizedBox(height: 10),
          pw.Text(title, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
          pw.Text(subtitle, style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          pw.SizedBox(height: 10),
          pw.TableHelper.fromTextArray(
            headers: headers,
            data: rows,
            headerStyle: pw.TextStyle(fontSize: 9, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 9),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            cellAlignments: cellAlignments,
            cellPadding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
          ),
          if (footerLines.isNotEmpty) ...[
            pw.SizedBox(height: 10),
            for (final l in footerLines) pw.Text(l, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          ],
        ],
      ),
    );
    await saveAndShareBytes(
      bytes: await doc.save(),
      filename: '${filePrefix}_${AppFormat.fileTimestamp(DateTime.now())}.pdf',
      mimeType: 'application/pdf',
      subject: title,
      text: '${settings.businessName} - $title',
    );
  }

  static Future<void> shareDailySummaryCsv(
    PeriodSummary summary, {
    required String periodLabel,
  }) async {
    final buf = StringBuffer();
    buf.writeln(
      [
        'Date',
        'Buy Slips',
        'Buy Bags',
        'Buy Weight (kg)',
        'Buy Avg Rate (Rs/kg)',
        'Buy Value',
        'Load Slips',
        'Load Bags',
        'Load Weight (kg)',
        'Load Avg Rate (Rs/kg)',
        'Load Value',
        'Net Flow (kg)',
        'Avg Moisture (%)',
      ].map(_csvCell).join(','),
    );

    for (final d in summary.dailyMetrics) {
      buf.writeln(
        [
          AppFormat.date(d.day),
          d.buyingSlips,
          d.buyingBags,
          d.buyingKg.toStringAsFixed(2),
          d.buyingWeightedRateKg.toStringAsFixed(2),
          d.buyingAmount.toStringAsFixed(2),
          d.loadingSlips,
          d.loadingBags,
          d.loadingKg.toStringAsFixed(2),
          d.loadingWeightedRateKg.toStringAsFixed(2),
          d.loadingAmount.toStringAsFixed(2),
          d.netFlowKg.toStringAsFixed(2),
          d.avgMoisture?.toStringAsFixed(1) ?? '',
        ].map(_csvCell).join(','),
      );
    }

    final filename = 'dhan_daily_average_${AppFormat.fileTimestamp(DateTime.now())}.csv';
    await saveAndShareBytes(
      bytes: Uint8List.fromList(utf8.encode(buf.toString())),
      filename: filename,
      mimeType: 'text/csv',
      subject: 'Daily Average Report ($periodLabel)',
      text: 'Dhan Manager daily average summary CSV for $periodLabel.',
    );
  }

  // --- PDF Generators ---

  static Future<void> shareTransactionSlipPdf({
    required PaddyTransaction tx,
    required Party party,
    required String varietyName,
    required AppSettings settings,
  }) async {
    final doc = pw.Document();
    final isBuy = tx.type == TransactionType.buying;
    final accent = isBuy ? PdfColor.fromInt(0xFF1B5E3F) : PdfColor.fromInt(0xFF176682);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a5,
        margin: const pw.EdgeInsets.all(24),
        build: (context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Container(
              padding: const pw.EdgeInsets.all(12),
              decoration: pw.BoxDecoration(
                color: accent,
                borderRadius: pw.BorderRadius.circular(6),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        settings.businessName,
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 15, fontWeight: pw.FontWeight.bold),
                      ),
                      if (settings.address.isNotEmpty)
                        pw.Text(settings.address, style: const pw.TextStyle(color: PdfColors.white, fontSize: 9)),
                      if (settings.phone.isNotEmpty)
                        pw.Text('Ph: ${settings.phone}', style: const pw.TextStyle(color: PdfColors.white, fontSize: 9)),
                    ],
                  ),
                  pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.end,
                    children: [
                      pw.Text(
                        isBuy ? 'PURCHASE SLIP' : 'LOADING CHALLAN',
                        style: pw.TextStyle(color: PdfColors.white, fontSize: 11, fontWeight: pw.FontWeight.bold),
                      ),
                      pw.Text(tx.slipNumber, style: const pw.TextStyle(color: PdfColors.white, fontSize: 10)),
                      pw.Text(AppFormat.date(tx.date), style: const pw.TextStyle(color: PdfColors.white, fontSize: 9)),
                    ],
                  ),
                ],
              ),
            ),
            pw.SizedBox(height: 14),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(isBuy ? 'Supplier / Farmer' : 'Buyer / Rice Mill',
                        style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    pw.Text(party.name, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                    if (party.village.isNotEmpty) pw.Text(party.village, style: const pw.TextStyle(fontSize: 9)),
                    if (party.phone.isNotEmpty) pw.Text('Ph: ${party.phone}', style: const pw.TextStyle(fontSize: 9)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text('Variety', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700)),
                    pw.Text(varietyName, style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                    if (tx.vehicleNo.isNotEmpty)
                      pw.Text('Vehicle: ${tx.vehicleNo}', style: const pw.TextStyle(fontSize: 9)),
                    if (tx.destination.isNotEmpty)
                      pw.Text('To: ${tx.destination}', style: const pw.TextStyle(fontSize: 9)),
                  ],
                ),
              ],
            ),
            pw.SizedBox(height: 14),
            pw.Divider(color: PdfColors.grey400),
            pw.SizedBox(height: 8),
            _pdfRow('Bags (Bora)', '${tx.bags} bags'),
            if (tx.hasLoose) _pdfRow('Loose Weight', '+ ${tx.looseWeightKg.toStringAsFixed(2)} kg (1 extra bori, no dhalta)'),
            _pdfRow('Gross Weight',
                '${tx.grossWeightKg.toStringAsFixed(2)} kg${tx.bags > 0 ? '  (${tx.grossKgPerBag.toStringAsFixed(3)} kg/bag)' : ''}'),
            if (isBuy && tx.hasBagCuts) ...[
              if (tx.dhaltaKgPerBag > 0)
                _pdfRow('Dhalta (${_g(tx.dhaltaKgPerBag)} x ${tx.bags})', '- ${tx.dhaltaCutKg.toStringAsFixed(2)} kg'),
              if (tx.boriKgPerBag > 0)
                _pdfRow('Jute Bori (${_g(tx.boriKgPerBag)} x ${tx.boriCount})', '- ${tx.tareWeightKg.toStringAsFixed(2)} kg'),
              if (tx.labourKgPerBag > 0)
                _pdfRow('Labour (${_g(tx.labourKgPerBag)} x ${tx.boriCount})', '- ${tx.labourCutKg.toStringAsFixed(2)} kg'),
              if (tx.moisturePercent != null)
                _pdfRow('Moisture', '${tx.moisturePercent!.toStringAsFixed(1)}%'),
              if (tx.moistureCutPercent > 0)
                _pdfRow('Extra Weight Cut', '${tx.moistureCutPercent.toStringAsFixed(1)}%'),
              _pdfRow('Payable Weight',
                  '${tx.payableWeightKg.toStringAsFixed(2)} kg  (${tx.payableKgPerBag.toStringAsFixed(3)} kg/bag)',
                  bold: true),
            ] else ...[
              _pdfRow('Tare / Bardana Deduction', '- ${tx.tareWeightKg.toStringAsFixed(2)} kg'),
              _pdfRow('Net Weight', '${tx.netWeightKg.toStringAsFixed(2)} kg (${tx.netWeightQuintal.toStringAsFixed(2)} qtl)', bold: true),
              if (tx.moisturePercent != null)
                _pdfRow('Moisture', '${tx.moisturePercent!.toStringAsFixed(1)}%'),
              if (tx.moistureCutPercent > 0)
                _pdfRow('Moisture Cut (${tx.moistureCutPercent.toStringAsFixed(1)}%)',
                    'Payable Wt: ${tx.payableWeightKg.toStringAsFixed(2)} kg'),
            ],
            _pdfRow('Rate', 'Rs. ${tx.ratePerKg.toStringAsFixed(2)}/kg  (Rs. ${tx.ratePerQuintal.toStringAsFixed(0)}/qtl)'),
            pw.SizedBox(height: 6),
            pw.Divider(color: PdfColors.grey300),
            pw.SizedBox(height: 6),
            _pdfRow('Grain Amount', AppFormat.pdfCurrency(tx.grainAmount)),
            if (tx.labourCharge > 0)
              _pdfRow(
                  isBuy
                      ? (tx.labourPercent > 0
                          ? 'Labour ${_pct(tx.labourPercent)}% of amount (Less)'
                          : 'Labour / Hamali (Less)')
                      : 'Loading Labour (Add)',
                  '${isBuy ? '-' : '+'} ${AppFormat.pdfCurrency(tx.labourCharge)}'),
            if (tx.weighingCharge > 0)
              _pdfRow(isBuy ? 'Weighing / Kanta (Less)' : 'Weighing (Add)',
                  '${isBuy ? '-' : '+'} ${AppFormat.pdfCurrency(tx.weighingCharge)}'),
            if (tx.freightCharge > 0)
              _pdfRow('Freight / Truck Rent', '+ ${AppFormat.pdfCurrency(tx.freightCharge)}'),
            if (tx.otherCharge > 0)
              _pdfRow('Other Charges', '${isBuy ? '-' : '+'} ${AppFormat.pdfCurrency(tx.otherCharge)}'),
            pw.SizedBox(height: 8),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: pw.BoxDecoration(
                color: PdfColors.grey200,
                borderRadius: pw.BorderRadius.circular(4),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: [
                  pw.Text('TOTAL AMOUNT', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 11)),
                  pw.Text(AppFormat.pdfCurrency(tx.totalAmount),
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 13, color: accent)),
                ],
              ),
            ),
            pw.SizedBox(height: 8),
            _pdfRow(isBuy ? 'Paid Now (${tx.paymentMode})' : 'Received Now (${tx.paymentMode})',
                AppFormat.pdfCurrency(tx.paidNowAmount)),
            _pdfRow('Balance on Slip', AppFormat.pdfCurrency(tx.balanceOnSlip), bold: true),
            if (tx.paymentDueDate != null && tx.balanceOnSlip > 0)
              _pdfRow(isBuy ? 'Payment Due By' : 'Payment Expected By', AppFormat.date(tx.paymentDueDate!), bold: true),
            if (tx.driverName.isNotEmpty || tx.driverPhone.isNotEmpty) ...[
              pw.SizedBox(height: 10),
              pw.Text(
                'Driver: ${tx.driverName} ${tx.driverPhone.isNotEmpty ? "(${tx.driverPhone})" : ""}',
                style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800),
              ),
            ],
            if (tx.notes.isNotEmpty) ...[
              pw.SizedBox(height: 6),
              pw.Text('Notes: ${tx.notes}', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
            ],
            pw.Spacer(),
            pw.Divider(color: PdfColors.grey300),
            pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Generated by Dhan Manager', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey600)),
                pw.Text('Authorized Signature', style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey800)),
              ],
            ),
          ],
        ),
      ),
    );

    final safeSlip = tx.slipNumber.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    await saveAndShareBytes(
      bytes: await doc.save(),
      filename: 'slip_$safeSlip.pdf',
      mimeType: 'application/pdf',
      subject: '${tx.type.label} Slip ${tx.slipNumber}',
      text: '${settings.businessName} - ${tx.type.label} Slip ${tx.slipNumber}',
    );
  }

  static Future<void> sharePartyStatementPdf({
    required PartySummary summary,
    required List<LedgerEntry> entries,
    required AppSettings settings,
  }) async {
    final doc = pw.Document();
    final party = summary.party;
    final bal = summary.netBalance;

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(settings.businessName, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                  if (settings.address.isNotEmpty) pw.Text(settings.address, style: const pw.TextStyle(fontSize: 9)),
                  if (settings.phone.isNotEmpty) pw.Text('Ph: ${settings.phone}', style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text('PARTY LEDGER STATEMENT', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Date: ${AppFormat.date(DateTime.now())}', style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(4),
              border: pw.Border.all(color: PdfColors.grey300),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(party.name, style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold)),
                    pw.Text('${party.type.label}${party.village.isNotEmpty ? " • ${party.village}" : ""}',
                        style: const pw.TextStyle(fontSize: 9)),
                    if (party.phone.isNotEmpty) pw.Text('Ph: ${party.phone}', style: const pw.TextStyle(fontSize: 9)),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      bal > 0
                          ? 'NET TO RECEIVE'
                          : bal < 0
                              ? 'NET TO PAY'
                              : 'SETTLED',
                      style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
                    ),
                    pw.Text(AppFormat.pdfCurrency(bal.abs()),
                        style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold)),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Particulars', 'Debit (Dr)', 'Credit (Cr)', 'Balance'],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF1B5E3F)),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            columnWidths: {
              0: const pw.FixedColumnWidth(68),
              1: const pw.FlexColumnWidth(2.6),
              2: const pw.FixedColumnWidth(80),
              3: const pw.FixedColumnWidth(80),
              4: const pw.FixedColumnWidth(90),
            },
            data: entries.map((e) {
              final balLabel = e.runningBalance == 0
                  ? 'Rs. 0.00'
                  : '${AppFormat.pdfCurrency(e.runningBalance.abs())} ${e.runningBalance > 0 ? "Dr" : "Cr"}';
              return [
                AppFormat.date(e.date),
                '${e.title}\n${e.subtitle}',
                e.debit > 0 ? AppFormat.pdfCurrency(e.debit) : '-',
                e.credit > 0 ? AppFormat.pdfCurrency(e.credit) : '-',
                balLabel,
              ];
            }).toList(),
          ),
        ],
      ),
    );

    final safeName = party.name.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_');
    await saveAndShareBytes(
      bytes: await doc.save(),
      filename: 'statement_${safeName}_${AppFormat.fileTimestamp(DateTime.now())}.pdf',
      mimeType: 'application/pdf',
      subject: 'Ledger Statement - ${party.name}',
      text: '${settings.businessName} - Account Statement for ${party.name}',
    );
  }

  static Future<void> sharePeriodReportPdf({
    required PeriodSummary summary,
    required List<VarietyStockSummary> stocks,
    required AppSettings settings,
    required String periodLabel,
  }) async {
    final doc = pw.Document();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(settings.businessName, style: pw.TextStyle(fontSize: 18, fontWeight: pw.FontWeight.bold)),
                  pw.Text('Paddy Buying, Loading & Daily Average Report', style: const pw.TextStyle(fontSize: 10)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(periodLabel, style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
                  pw.Text('${AppFormat.date(summary.start)} - ${AppFormat.date(summary.end)}',
                      style: const pw.TextStyle(fontSize: 9)),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: ['Metric', 'Buying', 'Loading / Dispatch'],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF1B5E3F)),
            cellStyle: const pw.TextStyle(fontSize: 9),
            data: [
              ['Total Weight', '${summary.totalBuyingKg.toStringAsFixed(1)} kg', '${summary.totalLoadingKg.toStringAsFixed(1)} kg'],
              ['Total Bags', '${summary.totalBuyingBags} bags', '${summary.totalLoadingBags} bags'],
              ['Total Value', AppFormat.pdfCurrency(summary.totalBuyingAmount), AppFormat.pdfCurrency(summary.totalLoadingAmount)],
              ['Daily Average Weight', '${summary.avgDailyBuyingKg.toStringAsFixed(1)} kg/day', '${summary.avgDailyLoadingKg.toStringAsFixed(1)} kg/day'],
              ['Weighted Avg Rate', 'Rs. ${summary.avgBuyingRatePerKg.toStringAsFixed(2)}/kg', 'Rs. ${summary.avgLoadingRatePerKg.toStringAsFixed(2)}/kg'],
              ['Avg Margin / Est. Profit', 'Rs. ${summary.avgMarginPerKg.toStringAsFixed(2)}/kg', AppFormat.pdfCurrency(summary.estimatedGrossProfit)],
            ],
          ),
          pw.SizedBox(height: 16),
          pw.Text('Current Godown Stock by Variety', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Variety', 'Available kg', 'Bags', 'Avg Buy Rate', 'Est. Value'],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 9, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF176682)),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            data: stocks
                .map((s) => [
                      s.variety.name,
                      s.availableKg.toStringAsFixed(1),
                      '${s.availableBags}',
                      'Rs. ${s.avgBuyingRatePerKg.toStringAsFixed(2)}/kg',
                      AppFormat.pdfCurrency(s.estimatedStockValue),
                    ])
                .toList(),
          ),
          pw.SizedBox(height: 16),
          pw.Text('Day-by-Day Register', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headers: ['Date', 'Buy kg', 'Buy Avg/kg', 'Load kg', 'Load Avg/kg', 'Net kg'],
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 8.5, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFF1B5E3F)),
            cellStyle: const pw.TextStyle(fontSize: 8),
            data: summary.dailyMetrics.reversed
                .map((d) => [
                      AppFormat.date(d.day),
                      d.buyingKg.toStringAsFixed(1),
                      d.buyingWeightedRateKg > 0 ? 'Rs. ${d.buyingWeightedRateKg.toStringAsFixed(2)}' : '-',
                      d.loadingKg.toStringAsFixed(1),
                      d.loadingWeightedRateKg > 0 ? 'Rs. ${d.loadingWeightedRateKg.toStringAsFixed(2)}' : '-',
                      d.netFlowKg.toStringAsFixed(1),
                    ])
                .toList(),
          ),
        ],
      ),
    );

    await saveAndShareBytes(
      bytes: await doc.save(),
      filename: 'dhan_report_${AppFormat.fileTimestamp(DateTime.now())}.pdf',
      mimeType: 'application/pdf',
      subject: 'Paddy Report - $periodLabel',
      text: '${settings.businessName} - Daily Average & Stock Report ($periodLabel)',
    );
  }

  static String _g(double kg) => '${(kg * 1000).round()}g';

  static pw.Widget _pdfRow(String label, String value, {bool bold = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2.5),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: pw.TextStyle(fontSize: 9.5, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
          pw.Text(value, style: pw.TextStyle(fontSize: 9.5, fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal)),
        ],
      ),
    );
  }
}

String _pct(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '');
