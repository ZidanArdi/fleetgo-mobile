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
        tax_expiry_date TEXT,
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
        odometer_km INTEGER NOT NULL DEFAULT 0,
        workshop TEXT,
        next_service_date TEXT,
        cost REAL NOT NULL DEFAULT 0,
        status TEXT NOT NULL CHECK (status IN ('scheduled', 'in_progress', 'completed', 'cancelled')),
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
        fuel_type TEXT NOT NULL DEFAULT 'Diesel',
        liters REAL NOT NULL,
        price_per_liter REAL NOT NULL DEFAULT 0,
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
        receipt_ref TEXT,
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
    await db.execute(
      'CREATE INDEX idx_maintenance_vehicle_id ON maintenance_records (vehicle_id)',
    );
    await db.execute(
      'CREATE INDEX idx_maintenance_status ON maintenance_records (status)',
    );
    await db.execute(
      'CREATE INDEX idx_fuel_vehicle_id ON fuel_transactions (vehicle_id)',
    );
    await db.execute(
      'CREATE INDEX idx_expenses_category ON expenses (category)',
    );
    await db.execute(
      'CREATE INDEX idx_expenses_vehicle_id ON expenses (vehicle_id)',
    );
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
    if (oldVersion < 4) {
      await _migrateToV4(db);
    }
    if (oldVersion < 5) {
      await _migrateToV5(db);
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
        tax_expiry_date TEXT,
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

  static Future<void> _migrateToV4(Database db) async {
    final maintenanceTables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'maintenance_records'",
    );
    if (maintenanceTables.isNotEmpty) {
      await db.execute('''
        CREATE TABLE maintenance_records_v4 (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          vehicle_id INTEGER NOT NULL,
          service_type TEXT NOT NULL,
          description TEXT,
          service_date TEXT NOT NULL,
          odometer_km INTEGER NOT NULL DEFAULT 0,
          workshop TEXT,
          next_service_date TEXT,
          cost REAL NOT NULL DEFAULT 0,
          status TEXT NOT NULL CHECK (status IN ('scheduled', 'in_progress', 'completed', 'cancelled')),
          created_at TEXT NOT NULL,
          updated_at TEXT NOT NULL,
          deleted_at TEXT,
          FOREIGN KEY (vehicle_id) REFERENCES vehicles (id) ON DELETE RESTRICT
        )
      ''');
      await db.execute('''
        INSERT INTO maintenance_records_v4 (
          id, vehicle_id, service_type, description, service_date,
          odometer_km, workshop, next_service_date, cost, status,
          created_at, updated_at, deleted_at
        )
        SELECT
          m.id,
          m.vehicle_id,
          m.service_type,
          m.description,
          m.service_date,
          COALESCE((SELECT v.odometer_km FROM vehicles v WHERE v.id = m.vehicle_id), 0),
          NULL,
          NULL,
          m.cost,
          m.status,
          m.created_at,
          m.updated_at,
          m.deleted_at
        FROM maintenance_records m
      ''');
      await db.execute('DROP TABLE maintenance_records');
      await db.execute(
        'ALTER TABLE maintenance_records_v4 RENAME TO maintenance_records',
      );
      await db.execute(
        'CREATE INDEX idx_maintenance_vehicle_id ON maintenance_records (vehicle_id)',
      );
      await db.execute(
        'CREATE INDEX idx_maintenance_status ON maintenance_records (status)',
      );
    }

    final fuelTables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'fuel_transactions'",
    );
    if (fuelTables.isNotEmpty) {
      await db.execute(
        "ALTER TABLE fuel_transactions ADD COLUMN fuel_type TEXT NOT NULL DEFAULT 'Diesel'",
      );
      await db.execute(
        'ALTER TABLE fuel_transactions ADD COLUMN price_per_liter REAL NOT NULL DEFAULT 0',
      );
      await db.execute('''
        UPDATE fuel_transactions
        SET price_per_liter = CASE WHEN liters > 0 THEN total_cost / liters ELSE 0 END
        WHERE price_per_liter = 0
      ''');
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_fuel_vehicle_id ON fuel_transactions (vehicle_id)',
      );
    }

    final expenseTables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'expenses'",
    );
    if (expenseTables.isNotEmpty) {
      await db.execute('ALTER TABLE expenses ADD COLUMN receipt_ref TEXT');
      await db.execute(
        "UPDATE expenses SET category = 'toll' WHERE LOWER(category) IN ('toll & parking', 'toll')",
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_expenses_category ON expenses (category)',
      );
      await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_expenses_vehicle_id ON expenses (vehicle_id)',
      );
    }
  }

  static Future<void> _migrateToV5(Database db) async {
    final vehicleTables = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'vehicles'",
    );
    if (vehicleTables.isEmpty) return;
    final cols = await db.rawQuery('PRAGMA table_info(vehicles)');
    final hasTaxCol = cols.any((c) => c['name'] == 'tax_expiry_date');
    if (!hasTaxCol) {
      await db.execute('ALTER TABLE vehicles ADD COLUMN tax_expiry_date TEXT');
    }
  }
}
