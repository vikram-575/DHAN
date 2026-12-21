import 'dhan_repository.dart';
import 'web_dhan_repository.dart';

DhanRepository createDefaultRepository() {
  return WebDhanRepository();
}
