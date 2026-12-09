# Entity Relationship Diagram (ERD) — FleetGo

> **Status:** Draft / Initial Skeleton (Belum Final)  
> **Database Engine:** SQLite (Local Database / Offline-First)

## 1. Catatan Rancangan
Dokumen ini merupakan kerangka awal perancangan basis data SQLite untuk FleetGo. Struktur tabel, tipe kolom, *constraints*, relasi, dan indeks di bawah ini **belum final** dan masih memerlukan analisis kebutuhan lebih lanjut.

## 2. Daftar Entitas Kandidat

| Entitas / Tabel | Modul Terkait | Status Analisis |
|---|---|---|
| `users` | `auth` | `TODO` — Tentukan skema autentikasi lokal & peran |
| `vehicles` | `vehicles` | `TODO` — Tentukan atribut unit, plat nomor, kapasitas, status |
| `drivers` | `drivers` | `TODO` — Tentukan atribut identitas, nomor/masa berlaku SIM, status |
| `trips` | `trips` | `TODO` — Tentukan relasi kendaraan-pengemudi, rute, jadwal, odometer |
| `maintenance_records` | `maintenance` | `TODO` — Tentukan jenis servis, jadwal berikutnya, biaya, status |
| `fuel_logs` | `fuel` | `TODO` — Tentukan volume liter, harga, odometer, lokasi pengisian |
| `expenses` | `expenses` | `TODO` — Tentukan kategori biaya, referensi trip/kendaraan, nominal |
| `reports` / metadata ekspor | `reports` | `TODO` — Tentukan apakah laporan di-generate dinamis atau disimpan riwayatnya |

## 3. Kerangka Relasi Antar Entitas

```text
TODO: Lengkapi diagram relasi (1:N / N:M), foreign keys, dan aturan cascade/restrict
setelah analisis SRS dan Use Case selesai.
```

## 4. Rencana Skema Tabel (Placeholder)

### 4.1 `vehicles`
- **TODO:** Definisikan kolom (`id`, `plate_number`, `brand`, `model`, `year`, `status`, `odometer`, `created_at`, `updated_at`, dll.).

### 4.2 `drivers`
- **TODO:** Definisikan kolom (`id`, `name`, `phone`, `license_number`, `license_expiry`, `status`, `created_at`, `updated_at`, dll.).

### 4.3 `trips`
- **TODO:** Definisikan kolom dan *foreign keys* ke `vehicles` serta `drivers`.

### 4.4 `maintenance_records`
- **TODO:** Definisikan kolom dan *foreign key* ke `vehicles`.

### 4.5 `fuel_logs`
- **TODO:** Definisikan kolom dan *foreign keys* ke `vehicles` / `trips`.

### 4.6 `expenses`
- **TODO:** Definisikan kolom, kategori biaya, dan relasi opsional ke `vehicles` / `trips` / `maintenance_records`.

## 5. Strategi Migrasi & Indexing
- **TODO:** Tentukan versi skema awal SQLite (`onCreate`, `onUpgrade`), indeks pencarian, dan kebijakan *soft delete* vs *hard delete*.
