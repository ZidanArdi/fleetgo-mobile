import 'database_factory_stub.dart'
    if (dart.library.js_interop) 'database_factory_web.dart'
    if (dart.library.io) 'database_factory_io.dart';

/// Configures the platform-appropriate SQLite [databaseFactory] before any
/// database is opened.
void initializeDatabaseFactory() => initPlatformDatabaseFactory();
