# Dhan Manager (Paddy Record Management)

## Run on this computer (web)

1. Build once after code changes: `flutter build web --release --no-wasm-dry-run`
   (after adding a new package, delete `.dart_tool/flutter_build` first: an old cache can leave the package out)
2. Double-click `start_dhan.bat`, or run `python tool/dhan_server.py`, then open http://localhost:8080

**Data is kept in Supabase** (project `wktbkmzxbyzvgmpbrzzz`). The app opens with a sign-in
screen; only signed-in users can read their own data (row level security). Set up the tables
once with `supabase/migrations/20261223000000_dhan_store.sql`. Users are added in the Supabase
dashboard (Authentication -> Users); public sign-up is switched off.

**Live website:** `render.yaml` describes a free Render *static site* (compressed, never sleeps).
In Render choose New -> Blueprint, pick this repo and click Apply. It rebuilds on every push to `main`.

On the first sign-in, the data from `data/dhan_data.json` on this computer is copied to Supabase.
That file then stays as an old backup. To keep data only on this computer instead, build with
`--dart-define=SUPABASE_ANON_KEY=`.


An **offline-first Flutter Android application** for managing paddy (`dhan`) trading, godown stock, buying from farmers/suppliers, loading/dispatch to rice mills/buyers, customer khata/ledgers, payments, and daily average analytics.

- **Language:** English
- **Storage:** Local SQLite on device (100% offline, with JSON Backup/Restore & CSV/PDF sharing)
- **Primary Unit:** Kilogram (`kg`) with Bags (`Bora`) tracking (plus live Quintal `qtl` equivalents)

## Key Features

1. **Dashboard (`Home`)**
   - Total godown stock (kg, bags, qtl & estimated value)
   - Today's Buying & Loading summary
   - Total pending dues: **To Pay** (Suppliers/Farmers) vs **To Receive** (Buyers/Mills)
   - 7-day daily averages, Buying vs Loading bar chart, stock mix bar, and recent records
   - One-tap quick actions (`Buy Paddy`, `Load Dispatch`, `Payment`, `Party`)

2. **Buying & Loading (`Records`)**
   - Segmented views: **All | Buying | Loading**
   - Search by party, slip number, variety, or vehicle number
   - Filter by date range and paddy variety
   - **Buying Entry Form**: Slip #, date, farmer selector (with inline `+ New Party`), variety selector (with inline `+ Variety`), bags, gross/tare/net weight auto-calc, moisture % & weight cut %, rate input in **₹/kg or ₹/qtl**, labour/weighing/other deductions, paid now, payment mode (`Cash`, `UPI`, `Bank`, `Credit`)
   - **Loading / Dispatch Form**: Challan #, buyer/mill selector, live available stock check (with shortage confirmation warning), estimated margin/profit vs avg buying cost, freight/labour charges, truck/driver/destination details
   - **PDF Slip / Challan Generation & Share** + **Filtered CSV Export**

3. **Godown Stock (`Stock`)**
   - Variety-wise available kg, bags, qtl, weighted average buying rate, average loading rate, and estimated value
   - Add/edit/delete paddy varieties (default bag weight per variety)
   - Record **Opening Stock**, **Manual Additions / Excess**, and **Driage / Shortage Loss**

4. **Parties & Khata (`Parties`)**
   - Manage **Suppliers (Farmers)**, **Buyers (Mills)**, or **Both**
   - Search & filter by type or pending dues
   - Chronological **Account Statement (Khata)** with running balance
   - Record partial/full payments (`Paid Out` / `Received In`) via Cash, UPI, Bank, or Cheque
   - Share **PDF Party Ledger Statement**

5. **Daily Averages & Reports (`Reports`)**
   - Selectable periods: **Today**, **7 Days**, **30 Days**, **All Time**, or **Custom Date Range**
   - Active days, Avg Buying kg/bags per day, Avg Loading kg/bags per day
   - Weighted Average Buying & Loading rates (`₹/kg` & `₹/qtl`), moisture average, rate range, and estimated margin/profit
   - Buying vs Loading bar chart, Daily Avg Buying Rate trend line, and Day-by-Day register table
   - Export **Daily Summary CSV** & **Full Report PDF**

6. **Settings & Backup**
   - Firm/Mandi name, owner, phone, address (printed on PDF slips & statements)
   - Default bag weight (kg) and default tare/bardana weight per bag
   - **JSON Backup & Restore**, **Export All CSV**, **Load Sample Mandi Data**, and **Clear All Data**

## Project Structure

```text
lib/
├── main.dart
├── app.dart
├── domain/models/          # Party, PaddyVariety, PaddyTransaction, PaymentRecord, StockAdjustment, AppSettings, Analytics
├── data/
│   ├── services/           # SQLite schema/service, PDF/CSV/JSON ExportService, SampleDataSeeder
│   └── repositories/       # DhanRepository (CRUD + pure stock/ledger/daily-average calculators)
└── ui/
    ├── core/               # Theme, Indian ₹/kg/qtl formatters, reusable cards, CustomPainter charts, dialogs
    └── features/           # Dashboard, Records, Stock, Parties, Reports, Settings, Adaptive Shell
```

## Build & Run Commands

### 1. Run tests & static analysis
```powershell
flutter analyze
flutter test
```

### 2. Prerequisites for building the Android APK
`flutter doctor` currently reports that **Android SDK 36** is installed, but **Java Development Kit (JDK 17)** is missing from `JAVA_HOME` / `PATH`. Install JDK 17 (e.g. Eclipse Temurin 17 or Android Studio), then verify:
```powershell
flutter doctor
```

### 3. Run on a connected Android phone / emulator
```powershell
flutter run
```

### 4. Build an installable Android APK
```powershell
flutter build apk --release
```
Output APK path: `build/app/outputs/flutter-apk/app-release.apk`
