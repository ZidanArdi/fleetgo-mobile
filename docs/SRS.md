# Software Requirements Specification (SRS) — FleetGo

> **Status:** Final (Sesuai Implementasi Sprint 1–6)  
> **Application Name:** FleetGo — Fleet & Logistics Management System  
> **Architecture:** Feature-First + Layered Architecture (Offline-First, SQLite)

## 1. Pendahuluan

### 1.1 Tujuan Dokumen
Dokumen ini menetapkan spesifikasi kebutuhan perangkat lunak **FleetGo** berbasis Flutter yang berjalan sepenuhnya secara lokal (*offline-first*) menggunakan SQLite.

### 1.2 Ruang Lingkup Sistem
Modul utama yang tersedia pada sistem meliputi:
- Autentikasi lokal & kontrol akses berbasis peran (`auth`)
- Dashboard analitik operasional (`dashboard`)
- Manajemen kendaraan (`vehicles`)
- Manajemen pengemudi (`drivers`)
- Penjadwalan dan eksekusi perjalanan (`trips`)
- Pelacakan perawatan kendaraan (`maintenance`)
- Pemantauan pengisian bahan bakar (`fuel`)
- Manajemen pengeluaran operasional (`expenses`)
- Pelaporan operasional & ekspor PDF (`reports`)
- Pengingat lokal pada perangkat (`notifications`)

### 1.3 Batasan Arsitektur (Offline-First)
- Seluruh data disimpan di SQLite lokal (`fleetgo.db`).
- Tidak menggunakan server/backend, REST API, Firebase, atau sinkronisasi antarperangkat.
- Tidak ada pelacakan GPS real-time; pembaruan status perjalanan dilakukan manual oleh pengguna yang berwenang.

## 2. Karakteristik Pengguna & Matriks Hak Akses

| Peran | Akses Modul | Hak Kelola (Tulis/Ubah) |
|---|---|---|
| **Admin** | Semua modul (`dashboard`, `vehicles`, `drivers`, `trips`, `maintenance`, `fuel`, `expenses`, `reports`, `profile`, `reminders`) | Kelola penuh master, transaksi, dan reset data demo |
| **Manager** | `dashboard`, `vehicles`, `drivers`, `trips`, `reports`, `profile`, `reminders` | Kelola penjadwalan/status `trips`; *read-only* untuk `vehicles`, `drivers`, `reports` |
| **Driver** | `dashboard`, `trips`, `profile`, `reminders` | Melihat trip yang ditugaskan (`user_id` tertaut) dan mengubah status `Start Trip` / `Complete Trip` |

## 3. Kebutuhan Fungsional

- **FR-01 — Autentikasi (`auth`):** Login lokal dengan email & password ter-hash (`PasswordHasher` SHA-256 + salt acak per pengguna), persistensi session via `SharedPreferences`, logout membersihkan session, dan fitur *Reset Demo Data* khusus Admin.
- **FR-02 — Dashboard (`dashboard`):** Menampilkan ringkasan status kendaraan, status trip, jumlah pengemudi, ringkasan perawatan, biaya BBM, dan biaya operasional dari SQLite dengan filter periode (`All Time`, `Last 30 Days`, `Last 7 Days`).
- **FR-03 — Manajemen Kendaraan (`vehicles`):** CRUD kendaraan, normalisasi & validasi keunikan plat nomor, filter status/pencarian, status `Available`/`In Use`/`Maintenance`/`Inactive`, serta arsip/restorasi.
- **FR-04 — Manajemen Pengemudi (`drivers`):** CRUD pengemudi, validasi nomor telepon, nomor SIM unik, masa berlaku SIM, tautan ke akun `driver`, serta arsip/restorasi.
- **FR-05 — Penjadwalan Perjalanan (`trips`):** Penugasan kendaraan & pengemudi yang tersedia tanpa konflik jadwal, penolakan unit `Maintenance`/`Inactive`, transisi status `Scheduled → In Progress → Completed/Cancelled`, validasi `end_odometer >= start_odometer`, dan sinkronisasi status atomik.
- **FR-06 — Pelacakan Perawatan (`maintenance`):** Pencatatan servis, biaya, bengkel, jadwal servis berikutnya, dan sinkronisasi otomatis status `maintenance` kendaraan saat servis berlangsung.
- **FR-07 — Pemantauan Bahan Bakar (`fuel`):** Pencatatan liter, harga per liter, kalkulasi otomatis `total_cost`, validasi referensi kendaraan/trip, dan pembaruan odometer kendaraan.
- **FR-08 — Manajemen Pengeluaran (`expenses`):** Pencatatan pengeluaran per kategori (`Fuel`, `Maintenance`, `Toll`, `Parking`, `Trip Operations`, `Other`), bukti/catatan, dan filter.
- **FR-09 — Laporan & Pengingat Lokal (`reports`, `notifications`):** 6 jenis laporan SQLite dengan filter tanggal/entitas, visualisasi `fl_chart`, ekspor PDF (`pdf` + `printing`), serta penjadwalan pengingat lokal servis, pajak, SIM, dan trip pada perangkat.

## 4. Kebutuhan Non-Fungsional

- **NFR-01 — Offline-First:** Seluruh fitur inti berjalan tanpa koneksi jaringan menggunakan SQLite lokal.
- **NFR-02 — Keamanan Lokal:** Password tidak pernah disimpan plaintext; proteksi akses diterapkan pada router (`GoRouter.redirect`), provider/repository, dan elemen UI.
- **NFR-03 — Integritas Data:** Foreign key aktif (`PRAGMA foreign_keys = ON`), transaksi atomik untuk perubahan status lintas entitas, dan soft delete untuk menjaga jejak historis.
- **NFR-04 — Verifikasi:** Kualitas dijaga melalui `flutter analyze`, unit/repository test, widget test, dan integration test.

## 5. Lampiran & Referensi
- [ERD.md](./ERD.md)
- [USE_CASE.md](./USE_CASE.md)
- [DEVELOPMENT_PLAN.md](./DEVELOPMENT_PLAN.md)
