import 'package:supabase_flutter/supabase_flutter.dart';

import 'data_store.dart';

/// Data in Supabase: one row per signed-in owner in table `dhan_store`,
/// written only through the `save_dhan_data` function, which checks the
/// revision (see supabase/migrations).
class SupabaseStore implements DataStore {
  SupabaseStore(this._client);
  final SupabaseClient _client;

  @override
  String get label => 'Supabase cloud';

  @override
  String get scope => _client.auth.currentUser?.id ?? '';

  @override
  Future<StoreSnapshot?> read() async {
    if (_client.auth.currentSession == null) throw const StoreError('Please sign in.');
    try {
      final row = await _client.from('dhan_store').select('data, rev').maybeSingle();
      if (row == null) return null;
      final data = row['data'];
      if (data is! Map) throw const StoreError('Cloud data is damaged.');
      return StoreSnapshot(Map<String, Object?>.from(data), '${row['rev']}');
    } on PostgrestException catch (e) {
      throw StoreError(_explain(e));
    } on AuthException catch (e) {
      throw StoreError('Sign-in problem: ${e.message}');
    } on StoreError {
      rethrow;
    } catch (e) {
      throw StoreError('Cannot reach Supabase. Check the internet connection. ($e)');
    }
  }

  @override
  Future<String> write(Map<String, Object?> data, String baseRev) async {
    try {
      final rev = await _client.rpc<dynamic>(
        'save_dhan_data',
        params: {'p_data': data, 'p_base_rev': int.tryParse(baseRev) ?? 0},
      );
      return '$rev';
    } on PostgrestException catch (e) {
      if (e.message.contains('DHAN_CONFLICT') || e.code == '40001') throw const StoreConflict();
      throw StoreError(_explain(e));
    } on AuthException catch (e) {
      throw StoreError('Sign-in problem: ${e.message}');
    } catch (e) {
      throw StoreError('Could not save to Supabase. Check the internet connection. ($e)');
    }
  }

  static String _explain(PostgrestException e) {
    if (e.code == 'PGRST205' || e.code == '42P01' || e.message.contains('dhan_store')) {
      return 'The Dhan Manager tables are not set up in Supabase yet. '
          'Run supabase/migrations/20261223000000_dhan_store.sql in the Supabase SQL Editor.';
    }
    if (e.code == 'PGRST202' || e.message.contains('save_dhan_data')) {
      return 'The save_dhan_data function is missing in Supabase. Run the setup SQL again.';
    }
    return 'Supabase error: ${e.message}';
  }
}
