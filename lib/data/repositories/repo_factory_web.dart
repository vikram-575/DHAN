import 'package:supabase_flutter/supabase_flutter.dart';

import '../../config/cloud_config.dart';
import '../stores/local_server_store.dart';
import '../stores/supabase_store.dart';
import 'dhan_repository.dart';
import 'web_dhan_repository.dart';

DhanRepository createDefaultRepository() {
  if (CloudConfig.enabled) {
    // Cloud: first sign-in copies the data from this computer, if any.
    return WebDhanRepository(store: SupabaseStore(Supabase.instance.client), importFrom: LocalServerStore());
  }
  return WebDhanRepository(store: LocalServerStore());
}
