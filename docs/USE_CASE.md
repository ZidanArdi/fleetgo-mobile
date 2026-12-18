# Use Case Specification — FleetGo

> **Status:** Final (Sesuai Implementasi Sprint 1–6)

## 1. Aktor Sistem
- **Admin:** Pengelola penuh armada, master data, biaya operasional, laporan, dan reset data demo.
- **Manager:** Pemantau operasional armada (`vehicles`, `drivers`, `reports`) serta pengelola penjadwalan perjalanan (`trips`).
- **Driver:** Pengemudi yang melihat perjalanan yang ditugaskan kepadanya serta memperbarui status mulai/selesai perjalanan.

## 2. Ringkasan Use Case per Modul

| ID | Modul | Nama Use Case | Aktor | Status |
|---|---|---|---|---|
| UC-01 | `auth` | Login Lokal, Session Persistence, Logout & Reset Demo | Admin, Manager, Driver | Selesai |
| UC-02 | `dashboard` | Melihat Ringkasan Operasional & Filter Periode | Admin, Manager, Driver (terbatas) | Selesai |
| UC-03 | `vehicles` | Mengelola, Mencari, Mengarsipkan & Memulihkan Kendaraan | Admin (kelola), Manager (lihat) | Selesai |
| UC-04 | `drivers` | Mengelola, Memvalidasi SIM & Mengarsipkan Pengemudi | Admin (kelola), Manager (lihat) | Selesai |
| UC-05 | `trips` | Menjadwalkan, Memulai, Menyelesaikan & Membatalkan Trip | Admin, Manager, Driver (trip miliknya) | Selesai |
| UC-06 | `maintenance` | Mencatat Perawatan & Sinkronisasi Status Kendaraan | Admin | Selesai |
| UC-07 | `fuel` | Mencatat Pengisian BBM & Hitung Biaya Otomatis | Admin | Selesai |
| UC-08 | `expenses` | Mencatat & Memfilter Pengeluaran Operasional | Admin | Selesai |
| UC-09 | `reports` | Membuat Laporan SQLite, Grafik & Ekspor PDF | Admin, Manager | Selesai |
| UC-10 | `notifications` | Melihat & Menyelaraskan Pengingat Lokal di Perangkat | Admin, Manager, Driver (terbatas) | Selesai |

## 3. Ringkasan Skenario Kunci

### UC-05: Menjadwalkan & Menyelesaikan Perjalanan
- **Aktor Utama:** Admin / Manager (penjadwalan & pembatalan), Driver tertaut (mulai & selesai).
- **Prakondisi:** Kendaraan berstatus `Available` dan Pengemudi berstatus `Available` tanpa trip aktif/terjadwal lain.
- **Alur Utama:**
  1. Admin/Manager memilih kendaraan, pengemudi, asal, tujuan, dan waktu berangkat.
  2. Sistem membuat trip berstatus `Scheduled`.
  3. Saat berangkat (`Start Trip`), status trip menjadi `In Progress`, kendaraan menjadi `In Use`, dan pengemudi menjadi `On Trip` dalam satu transaksi SQLite.
  4. Saat selesai (`Complete Trip`), pengguna memasukkan odometer akhir (`>= start_odometer`), lalu status kendaraan dan pengemudi kembali `Available`.
- **Alur Alternatif:** Pembatalan (`Cancel Trip`) menjaga riwayat trip berstatus `Cancelled` dan mengembalikan status kendaraan/pengemudi bila sedang `In Progress`.
