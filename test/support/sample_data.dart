// Demo data used only by tests.
import 'package:sqflite/sqflite.dart';

class SampleDataSeeder {
  const SampleDataSeeder._();

  static Future<void> seedDemoData(Database db) async {
    final now = DateTime.now();
    DateTime daysAgo(int d, {int hour = 10, int minute = 30}) {
      final dt = now.subtract(Duration(days: d));
      return DateTime(dt.year, dt.month, dt.day, hour, minute);
    }

    await db.transaction((txn) async {
      // Ensure varieties exist.
      final existingVars = await txn.query('varieties');
      int getOrCreateVarId(String name, double bagWt, String note) {
        for (final row in existingVars) {
          if ((row['name'] as String).toLowerCase() == name.toLowerCase()) {
            return (row['id'] as num).toInt();
          }
        }
        return -1;
      }

      Future<int> ensureVar(String name, double bagWt, String note) async {
        final found = getOrCreateVarId(name, bagWt, note);
        if (found != -1) return found;
        return txn.insert('varieties', {
          'name': name,
          'default_bag_weight_kg': bagWt,
          'notes': note,
          'is_active': 1,
        });
      }

      final v1121 = await ensureVar('Basmati 1121', 40.0, 'Premium long grain');
      final vPr126 = await ensureVar('PR-126', 50.0, 'Short duration non-basmati');
      final vSona = await ensureVar('Sona Masoori', 50.0, 'Medium grain');
      final vSharbati = await ensureVar('Sharbati', 50.0, 'Aromatic medium-long grain');

      // Sample parties (Farmers & Rice Mills).
      final pRamesh = await txn.insert('parties', {
        'name': 'Ramesh Kumar',
        'type': 'supplier',
        'phone': '9812345601',
        'village': 'Rampur Kalan',
        'opening_balance': 0.0,
        'notes': 'Regular farmer, clean dry lots',
        'created_at': daysAgo(14).toIso8601String(),
      });
      final pHarpreet = await txn.insert('parties', {
        'name': 'Harpreet Singh',
        'type': 'supplier',
        'phone': '9812345602',
        'village': 'Gharaunda',
        'opening_balance': 0.0,
        'notes': 'Supplies Basmati 1121',
        'created_at': daysAgo(12).toIso8601String(),
      });
      final pSuresh = await txn.insert('parties', {
        'name': 'Suresh Verma',
        'type': 'supplier',
        'phone': '9812345603',
        'village': 'Taraori',
        'opening_balance': -5000.0,
        'notes': 'Previous season balance ₹5,000 payable',
        'created_at': daysAgo(10).toIso8601String(),
      });
      final pShreeMill = await txn.insert('parties', {
        'name': 'Shree Ganesh Rice Mill',
        'type': 'buyer',
        'phone': '9876501100',
        'village': 'Karnal Industrial Area',
        'opening_balance': 25000.0,
        'notes': 'Bulk loader, 7-day payment cycle',
        'created_at': daysAgo(14).toIso8601String(),
      });
      final pAnnapurna = await txn.insert('parties', {
        'name': 'Annapurna Agro Foods',
        'type': 'buyer',
        'phone': '9876502200',
        'village': 'Kurukshetra',
        'opening_balance': 0.0,
        'notes': 'Buys PR-126 & Sona Masoori',
        'created_at': daysAgo(11).toIso8601String(),
      });

      // Opening stock adjustment.
      await txn.insert('stock_adjustments', {
        'variety_id': vSharbati,
        'type': 'opening',
        'date': daysAgo(10, hour: 8).toIso8601String(),
        'bags': 60,
        'weight_kg': 3000.0,
        'rate_per_kg': 27.50,
        'reason': 'Godown #1 Opening Balance',
        'created_at': daysAgo(10, hour: 8).toIso8601String(),
      });

      // Buying transactions across last 6 days.
      final buys = <Map<String, Object?>>[
        {
          'slip': 'BUY-0001',
          'date': daysAgo(5, hour: 10),
          'party': pRamesh,
          'variety': vPr126,
          'bags': 120,
          'gross': 6060.0,
          'tare': 60.0,
          'moist': 16.5,
          'cut': 0.0,
          'rate': 22.80,
          'labour': 1200.0,
          'weigh': 150.0,
          'paid': 90000.0,
          'mode': 'Bank',
          'veh': 'HR-05-AB-1122',
        },
        {
          'slip': 'BUY-0002',
          'date': daysAgo(4, hour: 11, minute: 15),
          'party': pHarpreet,
          'variety': v1121,
          'bags': 150,
          'gross': 6075.0,
          'tare': 75.0,
          'moist': 15.2,
          'cut': 0.0,
          'rate': 38.50,
          'labour': 1500.0,
          'weigh': 200.0,
          'paid': 150000.0,
          'mode': 'UPI',
          'veh': 'HR-05-CD-4410',
        },
        {
          'slip': 'BUY-0003',
          'date': daysAgo(3, hour: 9, minute: 45),
          'party': pSuresh,
          'variety': vSona,
          'bags': 90,
          'gross': 4545.0,
          'tare': 45.0,
          'moist': 17.8,
          'cut': 1.0,
          'rate': 24.40,
          'labour': 900.0,
          'weigh': 120.0,
          'paid': 60000.0,
          'mode': 'Cash',
          'veh': 'HR-06-XY-2311',
        },
        {
          'slip': 'BUY-0004',
          'date': daysAgo(2, hour: 12),
          'party': pRamesh,
          'variety': vPr126,
          'bags': 100,
          'gross': 5050.0,
          'tare': 50.0,
          'moist': 16.0,
          'cut': 0.0,
          'rate': 23.10,
          'labour': 1000.0,
          'weigh': 150.0,
          'paid': 114350.0,
          'mode': 'Bank',
          'veh': 'HR-05-AB-1122',
        },
        {
          'slip': 'BUY-0005',
          'date': daysAgo(1, hour: 10, minute: 20),
          'party': pHarpreet,
          'variety': v1121,
          'bags': 85,
          'gross': 3442.5,
          'tare': 42.5,
          'moist': 14.8,
          'cut': 0.0,
          'rate': 39.20,
          'labour': 850.0,
          'weigh': 100.0,
          'paid': 100000.0,
          'mode': 'UPI',
          'veh': 'HR-05-CD-4410',
        },
        {
          'slip': 'BUY-0006',
          'date': daysAgo(0, hour: 9, minute: 30),
          'party': pSuresh,
          'variety': vPr126,
          'bags': 70,
          'gross': 3535.0,
          'tare': 35.0,
          'moist': 15.6,
          'cut': 0.0,
          'rate': 23.40,
          'labour': 700.0,
          'weigh': 100.0,
          'paid': 45000.0,
          'mode': 'Cash',
          'veh': 'HR-06-XY-2311',
        },
      ];

      for (final b in buys) {
        // Standard mandi cuts per bag: 200g dhalta, 700g jute bori, 300g labour.
        const dhalta = 0.2, bori = 0.7, labourKg = 0.3;
        final gross = b['gross'] as double;
        final bags = b['bags'] as int;
        final tare = bags * bori;
        final net = gross - tare;
        final cut = b['cut'] as double;
        final payableWt = (gross - bags * (dhalta + bori + labourKg)) * (1 - cut / 100.0);
        final rate = b['rate'] as double;
        final grain = payableWt * rate;
        final labour = b['labour'] as double;
        final weigh = b['weigh'] as double;
        final total = grain - labour - weigh;
        final paidRaw = b['paid'] as double;
        final paid = paidRaw > total ? total : paidRaw;
        final dt = b['date'] as DateTime;
        await txn.insert('transactions', {
          'type': 'buying',
          'slip_number': b['slip'],
          'date': dt.toIso8601String(),
          'party_id': b['party'],
          'variety_id': b['variety'],
          'bags': b['bags'],
          'gross_weight_kg': gross,
          'tare_weight_kg': tare,
          'net_weight_kg': net,
          'moisture_percent': b['moist'],
          'moisture_cut_percent': cut,
          'dhalta_kg_per_bag': dhalta,
          'bori_kg_per_bag': bori,
          'labour_kg_per_bag': labourKg,
          'payable_weight_kg': payableWt,
          'rate_per_kg': rate,
          'grain_amount': grain,
          'labour_charge': labour,
          'weighing_charge': weigh,
          'freight_charge': 0.0,
          'other_charge': 0.0,
          'total_amount': total,
          'paid_now_amount': paid,
          'payment_mode': b['mode'],
          'vehicle_no': b['veh'],
          'driver_name': '',
          'driver_phone': '',
          'destination': '',
          'notes': 'Sample mandi purchase entry',
          'payment_due_date': paid < total ? dt.add(const Duration(days: 7)).toIso8601String() : null,
          'created_at': dt.toIso8601String(),
        });
      }

      // Loading / Dispatch transactions.
      final loads = <Map<String, Object?>>[
        {
          'slip': 'LOD-0001',
          'date': daysAgo(3, hour: 16),
          'party': pShreeMill,
          'variety': v1121,
          'bags': 100,
          'gross': 4050.0,
          'tare': 50.0,
          'rate': 41.20,
          'freight': 3200.0,
          'labour': 800.0,
          'paid': 120000.0,
          'mode': 'Bank',
          'veh': 'HR-45-T-9988',
          'driver': 'Rajinder Singh',
          'dphone': '9996600112',
          'dest': 'Karnal Sector-3 Mill',
        },
        {
          'slip': 'LOD-0002',
          'date': daysAgo(1, hour: 15, minute: 40),
          'party': pAnnapurna,
          'variety': vPr126,
          'bags': 140,
          'gross': 7070.0,
          'tare': 70.0,
          'rate': 24.90,
          'freight': 4500.0,
          'labour': 1100.0,
          'paid': 130000.0,
          'mode': 'Bank',
          'veh': 'HR-65-G-3344',
          'driver': 'Sonu Yadav',
          'dphone': '9996600223',
          'dest': 'Kurukshetra Plant',
        },
        {
          'slip': 'LOD-0003',
          'date': daysAgo(0, hour: 13, minute: 10),
          'party': pShreeMill,
          'variety': vSona,
          'bags': 50,
          'gross': 2525.0,
          'tare': 25.0,
          'rate': 26.60,
          'freight': 2200.0,
          'labour': 500.0,
          'paid': 50000.0,
          'mode': 'UPI',
          'veh': 'HR-45-T-9988',
          'driver': 'Rajinder Singh',
          'dphone': '9996600112',
          'dest': 'Karnal Sector-3 Mill',
        },
      ];

      for (final l in loads) {
        final gross = l['gross'] as double;
        final tare = l['tare'] as double;
        final net = gross - tare;
        final rate = l['rate'] as double;
        final grain = net * rate;
        final freight = l['freight'] as double;
        final labour = l['labour'] as double;
        final total = grain + freight + labour;
        final dt = l['date'] as DateTime;
        await txn.insert('transactions', {
          'type': 'loading',
          'slip_number': l['slip'],
          'date': dt.toIso8601String(),
          'party_id': l['party'],
          'variety_id': l['variety'],
          'bags': l['bags'],
          'gross_weight_kg': gross,
          'tare_weight_kg': tare,
          'net_weight_kg': net,
          'moisture_percent': null,
          'moisture_cut_percent': 0.0,
          'payable_weight_kg': net,
          'rate_per_kg': rate,
          'grain_amount': grain,
          'labour_charge': labour,
          'weighing_charge': 0.0,
          'freight_charge': freight,
          'other_charge': 0.0,
          'total_amount': total,
          'paid_now_amount': l['paid'],
          'payment_mode': l['mode'],
          'vehicle_no': l['veh'],
          'driver_name': l['driver'],
          'driver_phone': l['dphone'],
          'destination': l['dest'],
          'notes': 'Sample mill loading challan',
          'created_at': dt.toIso8601String(),
        });
      }

      // Separate payment settlements.
      await txn.insert('payments', {
        'party_id': pRamesh,
        'direction': 'paid',
        'amount': 25000.0,
        'date': daysAgo(2, hour: 17).toIso8601String(),
        'mode': 'UPI',
        'reference': 'UTR-9948271',
        'notes': 'Part payment against BUY-0001',
        'created_at': daysAgo(2, hour: 17).toIso8601String(),
      });
      await txn.insert('payments', {
        'party_id': pShreeMill,
        'direction': 'received',
        'amount': 40000.0,
        'date': daysAgo(1, hour: 18).toIso8601String(),
        'mode': 'Bank',
        'reference': 'NEFT-4482190',
        'notes': 'Received towards opening & LOD-0001',
        'created_at': daysAgo(1, hour: 18).toIso8601String(),
      });
    });
  }
}
