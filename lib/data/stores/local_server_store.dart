import 'dart:convert';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'data_store.dart';

/// Data file on this computer, served by tool/dhan_server.py at /api/data.
class LocalServerStore implements DataStore {
  static const String _apiUrl = '/api/data';

  static const String _serverMissing =
      'Cannot reach the Dhan Manager data server. Start it with start_dhan.bat '
      '(or: python tool/dhan_server.py) and open http://localhost:8080';
  static const String _pinNeeded = 'PIN needed. Reload the page and enter the Dhan Manager PIN.';

  @override
  String get label => 'this computer';

  @override
  String get scope => 'local';

  @override
  Future<StoreSnapshot?> read() async {
    final web.Response res;
    try {
      res = await web.window.fetch(_apiUrl.toJS, web.RequestInit(cache: 'no-store')).toDart;
    } catch (_) {
      throw const StoreError(_serverMissing);
    }
    if (res.status == 401) throw const StoreError(_pinNeeded);
    if (res.status == 404) return null;
    if (res.status != 200) throw const StoreError(_serverMissing);
    final decoded = jsonDecode((await res.text().toDart).toDart);
    if (decoded is! Map<String, Object?>) throw const StoreError('Data file is damaged.');
    return StoreSnapshot(decoded, res.headers.get('X-Dhan-Rev') ?? '');
  }

  @override
  Future<String> write(Map<String, Object?> data, String baseRev) async {
    final web.Response res;
    try {
      res = await web.window
          .fetch(
            _apiUrl.toJS,
            web.RequestInit(
              method: 'PUT',
              body: jsonEncode(data).toJS,
              headers: {'Content-Type': 'application/json', 'X-Dhan-Rev': baseRev}.jsify()! as web.HeadersInit,
            ),
          )
          .toDart;
    } catch (_) {
      throw const StoreError(_serverMissing);
    }
    if (res.status == 409) throw const StoreConflict();
    if (res.status == 401) throw const StoreError(_pinNeeded);
    if (res.status != 200) {
      throw StoreError('Could not save data to this computer (error ${res.status}).');
    }
    return res.headers.get('X-Dhan-Rev') ?? baseRev;
  }
}
