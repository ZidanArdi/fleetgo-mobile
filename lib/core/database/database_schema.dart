import 'package:sqflite/sqflite.dart';

class DatabaseSchema {
  const DatabaseSchema._();

  static Future<void> createTables(Database db) async {
    await db.execute('''
      CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        full_name TEXT NOT NULL,
        email TEXT NOT NULL UNIQUE,
        password_hash TEXT NOT NULL,
        role TEXT NOT NULL CHECK (role IN ('admin', 'manager', 'driver')),
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE vehicles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plate_number TEXT NOT NULL UNIQUE,
        brand TEXT NOT NULL,
        model TEXT NOT NULL,
        year INTEGER NOT NULL,
        type TEXT NOT NULL,
        capacity REAL NOT NULL DEFAULT 0,
        capacity_unit TEXT NOT NULL DEFAULT 'kg',
        status TEXT NOT NULL CHECK (status IN ('available', 'in_use', 'maintenance', 'inactive')),
        odometer_km INTEGER NOT NULL DEFAULT 0,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE drivers (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER UNIQUE,
        full_name TEXT NOT NULL,
        phone TEXT NOT NULL,
        address TEXT NOT NULL DEFAULT '',
        license_number TEXT NOT NULL UNIQUE,
        license_type TEXT NOT NULL DEFAULT 'SIM B1',
        license_expiry TEXT NOT NULL,
        status TEXT NOT NULL CHECK (status IN ('available', 'on_trip', 'off_duty', 'inactive')),
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE trips (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        trip_code TEXT NOT NULL UNIQUE,
        vehicle_id INTEGER NOT NULL,
        driver_id INTEGER NOT NULL,
        origin TEXT NOT NULL,
        destination TEXT NOT NULL,
        scheduled_at TEXT NOT NULL,
        started_at TEXT,
        completed_at TEXT,
        start_odometer INTEGER,
        end_odometer INTEGER,
        status TEXT NOT NULL CHECK (status IN ('scheduled', 'in_progress', 'completed', 'cancelled')),
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        FOREIGN KEY (vehicle_id) REFERENCES vehicles (id) ON DELETE RESTRICT,
        FOREIGN KEY (driver_id) REFERENCES drivers (id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE maintenance_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vehicle_id INTEGER NOT NULL,
        service_type TEXT NOT NULL,
        description TEXT,
        service_date TEXT NOT NULL,
        cost REAL NOT NULL DEFAULT 0,
        status TEXT NOT NULL CHECK (status IN ('scheduled', 'in_progress', 'completed')),
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        FOREIGN KEY (vehicle_id) REFERENCES vehicles (id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE fuel_transactions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vehicle_id INTEGER NOT NULL,
        trip_id INTEGER,
        liters REAL NOT NULL,
        total_cost REAL NOT NULL,
        odometer_km INTEGER NOT NULL,
        filled_at TEXT NOT NULL,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        FOREIGN KEY (vehicle_id) REFERENCES vehicles (id) ON DELETE RESTRICT,
        FOREIGN KEY (trip_id) REFERENCES trips (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE expenses (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vehicle_id INTEGER,
        trip_id INTEGER,
        category TEXT NOT NULL,
        amount REAL NOT NULL,
        expense_date TEXT NOT NULL,
        description TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        FOREIGN KEY (vehicle_id) REFERENCES vehicles (id) ON DELETE SET NULL,
        FOREIGN KEY (trip_id) REFERENCES trips (id) ON DELETE SET NULL
      )
    ''');

    await db.execute('CREATE INDEX idx_users_email ON users (email)');
    await db.execute('CREATE INDEX idx_vehicles_status ON vehicles (status)');
    await db.execute('CREATE INDEX idx_trips_status ON trips (status)');
    await db.execute('CREATE INDEX idx_trips_driver_id ON trips (driver_id)');
  }

  static Future<void> migrate(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      await _migrateToV2(db);
    }
    if (oldVersion < 3) {
      await _migrateToV3(db);
    }
  }

  static Future<void> _migrateToV2(Database db) async {
    await db.execute('''
      CREATE TABLE vehicles_v2 (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plate_number TEXT NOT NULL UNIQUE,
        brand TEXT NOT NULL,
        model TEXT NOT NULL,
        year INTEGER NOT NULL,
        type TEXT NOT NULL,
        capacity REAL NOT NULL DEFAULT 0,
        capacity_unit TEXT NOT NULL DEFAULT 'kg',
        status TEXT NOT NULL CHECK (status IN ('available', 'in_use', 'maintenance', 'inactive')),
        odometer_km INTEGER NOT NULL DEFAULT 0,
        notes TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT
      )
    ''');
    await db.execute('''
      INSERT INTO vehicles_v2 (
        id, plate_number, brand, model, year, type,
        capacity, capacity_unit, status, odometer_km, notes,
        created_at, updated_at, deleted_at
      )
      SELECT
        id, plate_number, brand, model, year, type,
        0, 'kg',
        CASE WHEN status = 'retired' THEN 'inactive' ELSE status END,
        odometer_km, NULL,
        created_at, updated_at, deleted_at
      FROM vehicles
    ''');
    await db.execute('DROP TABLE vehicles');
    await db.execute('ALTER TABLE vehicles_v2 RENAME TO vehicles');
    await db.execute('CREATE INDEX idx_vehicles_status ON vehicles (status)');

    await db.execute('''
      CREATE TABLE drivers_v2 (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        user_id INTEGER UNIQUE,
        full_name TEXT NOT NULL,
        phone TEXT NOT NULL,
        address TEXT NOT NULL DEFAULT '',
        license_number TEXT NOT NULL UNIQUE,
        license_type TEXT NOT NULL DEFAULT 'SIM B1',
        license_expiry TEXT NOT NULL,
        status TEXT NOT NULL CHECK (status IN ('available', 'on_trip', 'off_duty', 'inactive')),
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        deleted_at TEXT,
        FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE SET NULL
      )
    ''');
    await db.execute('''
      INSERT INTO drivers_v2 (
        id, user_id, full_name, phone, address,
        license_number, license_type, license_expiry, status,
        created_at, updated_at, deleted_at
      )
      SELECT
        id, user_id, full_name, phone, '',
        license_number, 'SIM B1', license_expiry, status,
        created_at, updated_at, deleted_at
      FROM drivers
    ''');
    await db.execute('DROP TABLE drivers');
    await db.execute('ALTER TABLE drivers_v2 RENAME TO drivers');
  }

  static Future<void> _migrateToV3(Database db) async {
    final tables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'trips'",
    );
    if (tables.isEmpty) return;
    await db.execute('ALTER TABLE trips ADD COLUMN start_odometer INTEGER');
    await db.execute('ALTER TABLE trips ADD COLUMN end_odometer INTEGER');
  }
}
