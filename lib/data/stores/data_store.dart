/// Where the whole Dhan Manager data set is kept: the local server on this
/// computer (data/dhan_data.json) or Supabase in the cloud.
///
/// Every write carries the revision it was based on, so a device working on
/// an old copy can never overwrite another device's newer entries.
abstract class DataStore {
  /// Short name shown to the user, e.g. "this computer" or "Supabase cloud".
  String get label;

  /// Whose data this is (signed-in user id, or 'local'). When it changes,
  /// e.g. another person signs in on this device, everything is reloaded.
  String get scope;

  /// Latest saved data, or null when nothing has been saved yet.
  Future<StoreSnapshot?> read();

  /// Saves [data]. [baseRev] is the revision last read or written ('' when
  /// nothing was saved yet). Returns the new revision.
  /// Throws [StoreConflict] when another device saved in between.
  Future<String> write(Map<String, Object?> data, String baseRev);
}

class StoreSnapshot {
  const StoreSnapshot(this.data, this.rev);
  final Map<String, Object?> data;
  final String rev;
}

/// Another device saved first; this write was not applied.
class StoreConflict implements Exception {
  const StoreConflict();
  @override
  String toString() => 'Another device saved at the same moment, so this entry was NOT saved. '
      'Please check the latest data and save it again.';
}

/// The store cannot be reached or refused the request.
class StoreError implements Exception {
  const StoreError(this.message);
  final String message;
  @override
  String toString() => message;
}
