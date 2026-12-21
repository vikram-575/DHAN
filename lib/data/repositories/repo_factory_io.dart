import '../services/database_service.dart';
import 'dhan_repository.dart';
import 'sqlite_dhan_repository.dart';

DhanRepository createDefaultRepository() {
  return SqliteDhanRepository(databaseService: DatabaseService());
}
