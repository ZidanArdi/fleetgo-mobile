# FleetGo

**FleetGo — Fleet & Logistics Management System** merupakan aplikasi mobile berbasis **Flutter** dan **Dart** dengan pendekatan *offline-first* menggunakan basis data lokal **SQLite**.

Aplikasi ini dirancang untuk membantu pengelolaan armada dan operasional logistik, meliputi manajemen kendaraan, pengemudi, penjadwalan perjalanan, pelacakan perawatan, pemantauan bahan bakar, pengelolaan pengeluaran, dan pelaporan operasional.

## Identitas Proyek

- **Project Name:** FleetGo (`fleetgo`)
- **Application Name:** Fleet & Logistics Management System
- **Organization:** `com.zidanardi`
- **Repository:** `https://github.com/ZidanArdi/fleetgo-mobile`
- **Architecture:** Feature-First + Layered Architecture (`data/`, `domain/`, `presentation/`)
- **Database:** SQLite (`sqflite`)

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
├── features/
│   ├── auth/
│   ├── dashboard/
│   ├── vehicles/
│   ├── drivers/
│   ├── trips/
│   ├── maintenance/
│   ├── fuel/
│   ├── expenses/
│   └── reports/
└── shared/
    ├── models/
    ├── services/
    └── widgets/
```

## Dokumentasi Proyek

- [Software Requirements Specification (SRS)](docs/SRS.md)
- [Entity Relationship Diagram (ERD)](docs/ERD.md)
- [Use Case Specification](docs/USE_CASE.md)
- [Development Plan](docs/DEVELOPMENT_PLAN.md)

## Branching Workflow

- `main`: Branch stabil
- `development`: Branch integrasi pengembangan

## Lisensi

Proyek ini menggunakan lisensi [MIT](LICENSE).
