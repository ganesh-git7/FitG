import 'schema_v1.dart';

class DbMigrations {
  static const int currentVersion = 1;

  /// Statements to run when upgrading TO the given version.
  /// Add `2: [...]` here when the schema changes, and bump [currentVersion].
  static final Map<int, List<String>> upgrades = {};

  static List<String> get createStatements => schemaV1;
}
