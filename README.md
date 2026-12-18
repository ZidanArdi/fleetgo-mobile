# FleetGo

**FleetGo — Fleet & Logistics Management System** adalah aplikasi mobile berbasis **Flutter** dan **Dart** dengan pendekatan *offline-first* menggunakan basis data lokal **SQLite** (`sqflite`).

Seluruh data operasional (pengguna, kendaraan, pengemudi, perjalanan, perawatan, bahan bakar, pengeluaran, laporan PDF, dan pengingat lokal) disimpan serta diproses sepenuhnya secara lokal pada perangkat **tanpa backend, REST API, Firebase, cloud database, atau pelacakan GPS real-time**.

## Identitas Proyek

- **Project Name:** FleetGo (`fleetgo`)
- **Application Name:** Fleet & Logistics Management System
- **Organization:** `com.zidanardi`
- **Target Platform Utama:** Android (minSdk/targetSdk mengikuti konfigurasi Flutter)
- **Arsitektur:** Feature-First + Layered Architecture (`data/`, `domain/`, `presentation/`)
- **Database:** SQLite (`fleetgo.db`, versi skema `5`)
- **State Management & Routing:** Riverpod (`flutter_riverpod`) + `go_router`

## Fitur Utama

1. **Autentikasi Lokal & Role Access Control (`auth`):**
   - Hash password SHA-256 dengan *per-user random salt* 16 byte (`PasswordHasher`).
   - Penyimpanan session lokal melalui `SharedPreferences` (`fleetgo_session_user_id`).
   - Pembatasan akses di level router (`GoRouter.redirect`), provider, dan UI untuk peran **Admin**, **Manager**, dan **Driver**.
2. **Dashboard Analitik (`dashboard`):**
   - Ringkasan jumlah kendaraan per status, perjalanan aktif/terjadwal/selesai/batal, pengemudi, perawatan, bahan bakar, dan pengeluaran dari query SQLite dengan filter periode (`All Time`, `Last 30 Days`, `Last 7 Days`).
3. **Vehicle & Driver Management (`vehicles`, `drivers`):**
   - CRUD kendaraan dan pengemudi, validasi nomor polisi & nomor/masa berlaku SIM, pencarian & filter status, serta arsip (*soft delete* via `deleted_at`) yang melindungi riwayat transaksi.
4. **Trip Management & Assignment (`trips`):**
   - Penjadwalan trip, pencegahan konflik kendaraan/pengemudi aktif, penolakan kendaraan `Maintenance`/`Inactive`, validasi odometer (`end_odometer >= start_odometer`), dan sinkronisasi status kendaraan/pengemudi secara atomik dalam transaksi SQLite.
5. **Maintenance, Fuel & Expense Management (`maintenance`, `fuel`, `expenses`):**
   - Pencatatan servis dan sinkronisasi otomatis status `maintenance` kendaraan.
   - Pencatatan pengisian BBM dengan perhitungan otomatis `total_cost = liters * price_per_liter` serta sinkronisasi odometer kendaraan.
   - Pencatatan pengeluaran operasional (`Fuel`, `Maintenance`, `Toll`, `Parking`, `Trip Operations`, `Other`) dengan referensi opsional ke kendaraan dan trip.
6. **Reports & PDF Export (`reports`) + Local Notifications (`notifications`):**
   - 6 jenis laporan SQLite (`Vehicles`, `Trips`, `Drivers`, `Maintenance`, `Fuel`, `Expenses`) lengkap dengan filter tanggal/entitas, grafik `fl_chart`, dan ekspor PDF (`pdf` + `printing`).
   - Pengingat lokal (*on-device*) untuk jadwal servis, pajak kendaraan, masa berlaku SIM, dan perjalanan terjadwal menggunakan `flutter_local_notifications`.

## Akun Demo & Prosedur Reset Data Demo

Seluruh data awal pada `DatabaseSeeder` bersifat **sintetis** (tidak menggunakan data pribadi nyata).

| Peran | Email | Password | Hak Akses |
|---|---|---|---|
| **Admin** | `admin@fleetgo.local` | `Admin123!` | Akses penuh seluruh modul operasional & laporan |
| **Manager** | `manager@fleetgo.local` | `Manager123!` | Monitoring kendaraan & pengemudi (*read-only*), kelola trip, lihat laporan |
| **Driver** | `driver@fleetgo.local` | `Driver123!` | Dashboard ringkas, melihat trip yang ditugaskan, mulai/selesaikan trip, profil |

### Cara Reset Data Demo
1. **Melalui Aplikasi (Admin):** Masuk sebagai `admin@fleetgo.local`, buka halaman **Profile** (klik chip peran di kanan atas atau menu navigasi), tekan **Reset Demo Data**, lalu konfirmasi. Seluruh tabel SQLite akan dibersihkan dan diisi ulang dengan dataset demo awal.
2. **Melalui Instalasi Ulang / Clear Storage:** Hapus data aplikasi (*Clear Storage*) pada perangkat Android atau hapus file `fleetgo.db`, lalu buka kembali aplikasi agar `DatabaseSeeder.seedIfEmpty` membuat ulang database demo.

## Panduan Instalasi & Pengujian

### Prasyarat
- Flutter SDK (Dart `^3.13.4`)
- Android SDK / Emulator atau perangkat Android fisik untuk uji target mobile

### Menjalankan Aplikasi
```bash
flutter pub get
flutter run
```

### Analisis, Pengujian & Build Android Release
```bash
flutter analyze
flutter test
flutter build apk --release
```

## Struktur Direktori

```text
lib/
├── main.dart
├── app.dart
├── core/
│   ├── constants/
│   ├── database/
│   ├── router/
│   ├── theme/
│   ├── utils/
│   └── widgets/
└── features/
    ├── auth/
    ├── dashboard/
    ├── drivers/
    ├── expenses/
    ├── fuel/
    ├── maintenance/
    ├── notifications/
    ├── reports/
    ├── trips/
    └── vehicles/
```

## Dokumentasi Proyek

- [Software Requirements Specification (SRS)](docs/SRS.md)
- [Entity Relationship Diagram (ERD)](docs/ERD.md)
- [Use Case Specification](docs/USE_CASE.md)
- [Development Plan](docs/DEVELOPMENT_PLAN.md)
- [Sprint Roadmap](FLEETGO_SPRINT_ROADMAP.md)

## Branching Workflow

- `main`: Branch stabil siap rilis
- `development`: Branch integrasi pengembangan sprint

## Lisensi

Proyek ini menggunakan lisensi [MIT](LICENSE).
