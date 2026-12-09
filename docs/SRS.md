# Software Requirements Specification (SRS) — FleetGo

> **Status:** Draft / Initial Skeleton  
> **Application Name:** FleetGo — Fleet & Logistics Management System  
> **Architecture:** Feature-First + Layered Architecture (Offline-First, SQLite)

## 1. Pendahuluan

### 1.1 Tujuan Dokumen
Dokumen ini berisi kerangka spesifikasi kebutuhan perangkat lunak untuk aplikasi **FleetGo** berbasis mobile (Flutter & Dart).

### 1.2 Ruang Lingkup Sistem
FleetGo adalah aplikasi manajemen armada dan logistik berbasis mobile dengan pendekatan *offline-first* menggunakan penyimpanan lokal SQLite. Modul utama yang direncanakan meliputi:
- Autentikasi / manajemen akses (`auth`)
- Ringkasan operasional (`dashboard`)
- Manajemen kendaraan (`vehicles`)
- Manajemen pengemudi (`drivers`)
- Penjadwalan dan pelacakan perjalanan (`trips`)
- Pelacakan perawatan kendaraan (`maintenance`)
- Pemantauan bahan bakar (`fuel`)
- Manajemen pengeluaran operasional (`expenses`)
- Pelaporan operasional (`reports`)

### 1.3 Definisi, Akronim, dan Singkatan
- **TODO:** Lengkapi istilah domain armada dan logistik yang digunakan pada sistem.

## 2. Deskripsi Umum Sistem

### 2.1 Perspektif Produk
- Platform target utama: Android (serta platform Flutter default lainnya sesuai kebutuhan).
- Penyimpanan data: SQLite lokal (*offline-first*).
- **TODO:** Tentukan apakah sinkronisasi cloud/backend akan ditambahkan di fase lanjutan atau tetap sepenuhnya lokal.

### 2.2 Karakteristik Pengguna & Hak Akses
- **TODO:** Definisikan aktor/peran pengguna (mis. Admin Armada, Manajer Operasional, Pengemudi, dsb.) beserta matriks hak aksesnya.

### 2.3 Asumsi dan Ketergantungan
- **TODO:** Identifikasi asumsi operasional perangkat, perizinan sistem (notifikasi lokal, penyimpanan/ekspor PDF), dan batasan offline.

## 3. Kebutuhan Fungsional

> Seluruh detail kebutuhan fungsional per modul masih memerlukan elisitasi dan analisis lanjutan.

- **FR-01 — Autentikasi (`auth`):** `TODO` (login lokal/PIN/sesi pengguna, manajemen profil/peran).
- **FR-02 — Dashboard (`dashboard`):** `TODO` (metrik ringkasan armada, status perjalanan, pengingat perawatan, grafik).
- **FR-03 — Manajemen Kendaraan (`vehicles`):** `TODO` (CRUD kendaraan, status ketersediaan, dokumen/pajak, odometer).
- **FR-04 — Manajemen Pengemudi (`drivers`):** `TODO` (CRUD pengemudi, masa berlaku SIM, status penugasan).
- **FR-05 — Penjadwalan Perjalanan (`trips`):** `TODO` (pembuatan jadwal trip, penugasan kendaraan & pengemudi, status perjalanan).
- **FR-06 — Pelacakan Perawatan (`maintenance`):** `TODO` (riwayat servis, jadwal perawatan berkala, notifikasi pengingat).
- **FR-07 — Pemantauan Bahan Bakar (`fuel`):** `TODO` (pencatatan pengisian BBM, perhitungan konsumsi/efisiensi).
- **FR-08 — Manajemen Pengeluaran (`expenses`):** `TODO` (kategori biaya operasional, pencatatan transaksi biaya, rekap).
- **FR-09 — Laporan Operasional (`reports`):** `TODO` (filter periode/modul, ekspor laporan PDF & cetak).

## 4. Kebutuhan Non-Fungsional

- **NFR-01 — Offline-First & Persistensi Data:** Aplikasi harus tetap berfungsi penuh tanpa koneksi internet dengan penyimpanan SQLite lokal.
- **NFR-02 — Performa:** `TODO` (target waktu muat daftar data, query indeks SQLite, rendering grafik).
- **NFR-03 — Keamanan Data Lokal:** `TODO` (validasi input, proteksi sesi/autentikasi lokal, backup/restore jika diperlukan).
- **NFR-04 — Kompatibilitas & Usabilitas:** `TODO` (versi minimum Android SDK, standar aksesibilitas UI, dukungan orientasi layar).

## 5. Lampiran & Referensi
- [ERD.md](./ERD.md)
- [USE_CASE.md](./USE_CASE.md)
- [DEVELOPMENT_PLAN.md](./DEVELOPMENT_PLAN.md)
