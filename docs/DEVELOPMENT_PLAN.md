# Development Plan — FleetGo

> **Status:** Initial Roadmap  
> **Branch Strategy:** `main` (stable), `development` (integration), `feature/*` (per modul — dibuat saat implementasi dimulai)

## 1. Tahapan Pengembangan

### Fase 0 — Inisialisasi Proyek & Fondasi Arsitektur (Saat Ini)
- [x] Inisialisasi proyek Flutter (`fleetgo`, org `com.zidanardi`)
- [x] Penyiapan struktur direktori *feature-first + layered architecture*
- [x] Penambahan dependency dasar (`sqflite`, `flutter_riverpod`, `go_router`, `fl_chart`, `pdf`, `printing`, `flutter_local_notifications`, `shared_preferences`, `intl`, `path`)
- [x] Penyusunan kerangka awal dokumentasi (`docs/`)
- [ ] Penyiapan repository GitHub (`ZidanArdi/fleetgo-mobile`) dengan branch `main` dan `development`

### Fase 1 — Analisis & Finalisasi Desain
- [ ] **TODO:** Finalisasi kebutuhan fungsional & non-fungsional di [SRS.md](./SRS.md)
- [ ] **TODO:** Finalisasi aktor & skenario di [USE_CASE.md](./USE_CASE.md)
- [ ] **TODO:** Finalisasi skema tabel, relasi, dan strategi migrasi SQLite di [ERD.md](./ERD.md)

### Fase 2 — Core Infrastructure
- [ ] **TODO:** Konfigurasi `core/theme/` (warna, tipografi, komponen Material)
- [ ] **TODO:** Konfigurasi `core/router/` menggunakan `go_router`
- [ ] **TODO:** Implementasi `core/database/` (inisialisasi SQLite, versioning, helper)
- [ ] **TODO:** Penyiapan `core/constants/`, `core/utils/`, dan `shared/`

### Fase 3 — Implementasi Fitur Inti (Master & Operasional)
- [ ] **TODO:** Fitur `auth`
- [ ] **TODO:** Fitur `vehicles` & `drivers`
- [ ] **TODO:** Fitur `trips`

### Fase 4 — Pemantauan Biaya, Perawatan & Analitik
- [ ] **TODO:** Fitur `maintenance` (termasuk notifikasi lokal jika diperlukan)
- [ ] **TODO:** Fitur `fuel` & `expenses`
- [ ] **TODO:** Fitur `dashboard` (ringkasan & grafik `fl_chart`)
- [ ] **TODO:** Fitur `reports` (generasi & cetak PDF via `pdf` + `printing`)

### Fase 5 — Pengujian & Rilis Awal
- [ ] **TODO:** Unit test, widget test, dan integration test untuk alur offline-first
- [ ] **TODO:** Uji coba pada perangkat Android target dan persiapan rilis stabil ke branch `main`
