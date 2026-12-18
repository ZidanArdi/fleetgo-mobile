# Entity Relationship Diagram (ERD) — FleetGo

> **Status:** Final (Sesuai Implementasi Skema SQLite v5)  
> **Database Engine:** SQLite (`fleetgo.db`, `PRAGMA foreign_keys = ON`)  
> **Pendekatan:** Offline-First Lokal (Tanpa Backend / Cloud Sync)

## 1. Ringkasan Entitas & Tabel

| Tabel | Modul | Fungsi Utama | Soft Delete |
|---|---|---|---|
| `users` | `auth` | Akun lokal, password hash (`salt:sha256`), peran (`admin`, `manager`, `driver`) | `deleted_at` |
| `vehicles` | `vehicles` | Master kendaraan, nomor polisi unik, kapasitas, status, odometer, pajak | `deleted_at` |
| `drivers` | `drivers` | Master pengemudi, relasi opsional 1:1 ke `users`, nomor/masa berlaku SIM | `deleted_at` |
| `trips` | `trips` | Penugasan kendaraan & pengemudi, rute, jadwal, odometer awal/akhir, status | `deleted_at` |
| `maintenance_records` | `maintenance` | Riwayat & jadwal perawatan kendaraan, bengkel, biaya, status | `deleted_at` |
| `fuel_transactions` | `fuel` | Transaksi pengisian BBM, liter, harga/liter, total biaya, odometer | `deleted_at` |
| `expenses` | `expenses` | Pengeluaran operasional (`fuel`, `maintenance`, `toll`, `parking`, `trip_operations`, `other`) | `deleted_at` |

## 2. Diagram Relasi Antar Entitas

```text
users (1) ────────── 0..1 (drivers)
                            │
                            │ 1..N (RESTRICT)
                            ▼
vehicles (1) ─────── 1..N (trips) ◄─────── 0..N (fuel_transactions)
   │                        │                       ▲
   │ 1..N (RESTRICT)        │ 0..N (SET NULL)       │
   ├──► maintenance_records │                       │
   ├──► fuel_transactions ──┘───────────────────────┘
   └──► expenses (0..N, ON DELETE SET NULL; opsional ke vehicles & trips)
```

## 3. Skema Tabel Aktual (SQLite v5)

### 3.1 `users`
- `id` `INTEGER PRIMARY KEY AUTOINCREMENT`
- `full_name` `TEXT NOT NULL`
- `email` `TEXT NOT NULL UNIQUE`
- `password_hash` `TEXT NOT NULL` (format `salt_hex:sha256_hex`)
- `role` `TEXT NOT NULL CHECK (role IN ('admin', 'manager', 'driver'))`
- `is_active` `INTEGER NOT NULL DEFAULT 1`
- `created_at`, `updated_at` `TEXT NOT NULL`, `deleted_at` `TEXT`

### 3.2 `vehicles`
- `id` `INTEGER PRIMARY KEY AUTOINCREMENT`
- `plate_number` `TEXT NOT NULL UNIQUE`
- `brand`, `model` `TEXT NOT NULL`
- `year` `INTEGER NOT NULL`
- `type` `TEXT NOT NULL`
- `capacity` `REAL NOT NULL DEFAULT 0`, `capacity_unit` `TEXT NOT NULL DEFAULT 'kg'`
- `status` `TEXT NOT NULL CHECK (status IN ('available', 'in_use', 'maintenance', 'inactive'))`
- `odometer_km` `INTEGER NOT NULL DEFAULT 0`
- `tax_expiry_date` `TEXT`, `notes` `TEXT`
- `created_at`, `updated_at` `TEXT NOT NULL`, `deleted_at` `TEXT`

### 3.3 `drivers`
- `id` `INTEGER PRIMARY KEY AUTOINCREMENT`
- `user_id` `INTEGER UNIQUE` (`FOREIGN KEY (user_id) REFERENCES users (id) ON DELETE SET NULL`)
- `full_name`, `phone` `TEXT NOT NULL`
- `address` `TEXT NOT NULL DEFAULT ''`
- `license_number` `TEXT NOT NULL UNIQUE`
- `license_type` `TEXT NOT NULL DEFAULT 'SIM B1'`
- `license_expiry` `TEXT NOT NULL`
- `status` `TEXT NOT NULL CHECK (status IN ('available', 'on_trip', 'off_duty', 'inactive'))`
- `created_at`, `updated_at` `TEXT NOT NULL`, `deleted_at` `TEXT`

### 3.4 `trips`
- `id` `INTEGER PRIMARY KEY AUTOINCREMENT`
- `trip_code` `TEXT NOT NULL UNIQUE`
- `vehicle_id` `INTEGER NOT NULL` (`FOREIGN KEY ... ON DELETE RESTRICT`)
- `driver_id` `INTEGER NOT NULL` (`FOREIGN KEY ... ON DELETE RESTRICT`)
- `origin`, `destination`, `scheduled_at` `TEXT NOT NULL`
- `started_at`, `completed_at` `TEXT`
- `start_odometer`, `end_odometer` `INTEGER`
- `status` `TEXT NOT NULL CHECK (status IN ('scheduled', 'in_progress', 'completed', 'cancelled'))`
- `notes` `TEXT`
- `created_at`, `updated_at` `TEXT NOT NULL`, `deleted_at` `TEXT`

### 3.5 `maintenance_records`
- `id` `INTEGER PRIMARY KEY AUTOINCREMENT`
- `vehicle_id` `INTEGER NOT NULL` (`FOREIGN KEY ... ON DELETE RESTRICT`)
- `service_type`, `service_date` `TEXT NOT NULL`
- `description`, `workshop`, `next_service_date` `TEXT`
- `odometer_km` `INTEGER NOT NULL DEFAULT 0`
- `cost` `REAL NOT NULL DEFAULT 0`
- `status` `TEXT NOT NULL CHECK (status IN ('scheduled', 'in_progress', 'completed', 'cancelled'))`
- `created_at`, `updated_at` `TEXT NOT NULL`, `deleted_at` `TEXT`

### 3.6 `fuel_transactions`
- `id` `INTEGER PRIMARY KEY AUTOINCREMENT`
- `vehicle_id` `INTEGER NOT NULL` (`FOREIGN KEY ... ON DELETE RESTRICT`)
- `trip_id` `INTEGER` (`FOREIGN KEY ... ON DELETE SET NULL`)
- `fuel_type` `TEXT NOT NULL DEFAULT 'Diesel'`
- `liters` `REAL NOT NULL`, `price_per_liter` `REAL NOT NULL DEFAULT 0`, `total_cost` `REAL NOT NULL`
- `odometer_km` `INTEGER NOT NULL`
- `filled_at` `TEXT NOT NULL`, `notes` `TEXT`
- `created_at`, `updated_at` `TEXT NOT NULL`, `deleted_at` `TEXT`

### 3.7 `expenses`
- `id` `INTEGER PRIMARY KEY AUTOINCREMENT`
- `vehicle_id` `INTEGER` (`FOREIGN KEY ... ON DELETE SET NULL`)
- `trip_id` `INTEGER` (`FOREIGN KEY ... ON DELETE SET NULL`)
- `category`, `expense_date` `TEXT NOT NULL`
- `amount` `REAL NOT NULL`
- `description`, `receipt_ref` `TEXT`
- `created_at`, `updated_at` `TEXT NOT NULL`, `deleted_at` `TEXT`

## 4. Indeks & Strategi Migrasi

- **Indeks:** `idx_users_email`, `idx_vehicles_status`, `idx_trips_status`, `idx_trips_driver_id`, `idx_maintenance_vehicle_id`, `idx_maintenance_status`, `idx_fuel_vehicle_id`, `idx_expenses_category`, `idx_expenses_vehicle_id`.
- **Migrasi:**
  - `v1 → v2`: penambahan kolom kapasitas/catatan pada `vehicles`, pembaruan status `retired` → `inactive`, dan penambahan `address`/`license_type` pada `drivers`.
  - `v2 → v3`: penambahan `start_odometer` dan `end_odometer` pada `trips`.
  - `v3 → v4`: pembaruan `maintenance_records` (`odometer_km`, `workshop`, `next_service_date`), `fuel_transactions` (`fuel_type`, `price_per_liter`), `expenses` (`receipt_ref`), dan indeks modul biaya.
  - `v4 → v5`: penambahan `tax_expiry_date` pada `vehicles`.
- **Kebijakan Hapus:** Master data (`vehicles`, `drivers`) menggunakan arsip/soft delete (`deleted_at`) dan menolak arsip apabila masih memiliki trip aktif/terjadwal atau perawatan `in_progress`.
