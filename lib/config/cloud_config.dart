import 'package:flutter/foundation.dart';

/// Supabase project used to keep Dhan Manager data in the cloud.
///
/// To keep data only on this computer (data/dhan_data.json via
/// tool/dhan_server.py), build with --dart-define=SUPABASE_ANON_KEY=
///
/// The anon ("publishable") key is meant to be inside the app: it cannot read
/// anything by itself. Data is protected by sign-in and row level security
/// (see supabase/migrations). Never put the service_role key here.
class CloudConfig {
  const CloudConfig._();

  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: 'https://wktbkmzxbyzvgmpbrzzz.supabase.co',
  );

  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: 'sb_publishable_62XDqjIbxuSG78uzCpsQSg_qe1e84WN',
  );

  /// Web app only; the Android build keeps its own on-phone database.
  static bool get enabled => kIsWeb && supabaseUrl.isNotEmpty && supabaseAnonKey.isNotEmpty;
}
