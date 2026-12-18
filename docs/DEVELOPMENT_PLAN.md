# Development Plan — FleetGo

> **Status:** Sprint 1–6 Selesai (Siap Rilis / Evaluasi Proyek)  
> **Branch Strategy:** `main` (stable), `development` (integration), `feature/*`

## 1. Tahapan Pengembangan

### Fase 0 — Inisialisasi Proyek & Fondasi Arsitektur
- [x] Inisialisasi proyek Flutter (`fleetgo`, org `com.zidanardi`)
- [x] Penyiapan struktur direktori *feature-first + layered architecture*
- [x] Penambahan dependency inti (`sqflite`, `flutter_riverpod`, `go_router`, `fl_chart`, `pdf`, `printing`, `flutter_local_notifications`, `shared_preferences`, `intl`, `crypto`)
- [x] Penyiapan repository GitHub dengan branch `main` dan `development`

### Fase 1 — Analisis & Finalisasi Desain
- [x] Finalisasi kebutuhan fungsional & non-fungsional di [SRS.md](./SRS.md)
- [x] Finalisasi aktor & skenario di [USE_CASE.md](./USE_CASE.md)
- [x] Finalisasi skema tabel, relasi, dan strategi migrasi SQLite di [ERD.md](./ERD.md)

### Fase 2 — Core Infrastructure
- [x] Konfigurasi `core/theme/`, `core/router/`, `core/database/` (SQLite v5 + migrasi v1–v5 + seeder), `core/constants/`, dan `core/utils/`

### Fase 3 — Implementasi Fitur Inti
- [x] Fitur `auth` (hash SHA-256 + salt, session lokal, RBAC, reset demo data)
- [x] Fitur `vehicles` & `drivers`
- [x] Fitur `trips`

### Fase 4 — Pemantauan Biaya, Perawatan & Analitik
- [x] Fitur `maintenance`, `fuel`, dan `expenses`
- [x] Fitur `dashboard` (statistik SQLite & filter periode)
- [x] Fitur `reports` (6 laporan, chart `fl_chart`, ekspor PDF via `pdf` + `printing`)
- [x] Fitur `notifications` (pengingat lokal di perangkat)

### Fase 5 — Pengujian, Review Keamanan & Rilis
- [x] Unit test, repository/database test, widget test, dan integration test
- [x] Integration & security review, pembaruan dokumentasi, dan build Android release
