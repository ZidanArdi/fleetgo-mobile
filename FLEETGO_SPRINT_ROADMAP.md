# FleetGo --- Sprint Roadmap

> **Dokumen:** Rencana Tahapan Pengembangan\
> **Proyek:** FleetGo --- Fleet & Logistics Management System\
> **Platform:** Flutter (Android sebagai target utama)\
> **Database:** SQLite lokal\
> **Arsitektur:** Feature-First + Layered Architecture\
> **Pendekatan:** Offline-First\
> **Status dokumen:** Living document --- diperbarui setiap akhir sprint

------------------------------------------------------------------------

## 1. Tujuan Dokumen

Dokumen ini menjadi acuan tahapan pengembangan FleetGo dari fondasi
aplikasi hingga pengujian dan rilis. Setiap sprint memiliki tujuan,
daftar pekerjaan, kriteria penerimaan (*acceptance criteria*), dan hasil
yang harus diverifikasi.

Rencana ini bersifat bertahap. Detail teknis dapat disesuaikan setelah
audit kode, ERD, dan hasil sprint sebelumnya, tetapi perubahan ruang
lingkup harus dicatat.

## 2. Ruang Lingkup dan Batasan Sistem

FleetGo adalah aplikasi mobile untuk membantu pengelolaan armada dan
operasional logistik, meliputi kendaraan, pengemudi, perjalanan,
perawatan, bahan bakar, pengeluaran, dan laporan.

Batasan yang harus dijaga selama pengembangan:

-   Data operasional disimpan secara lokal menggunakan SQLite.
-   Aplikasi tidak menggunakan backend, REST API, Firebase, atau cloud
    database.
-   Tidak ada sinkronisasi data antarperangkat.
-   Tidak ada pelacakan GPS real-time.
-   Role Admin, Manager, dan Driver diterapkan pada instalasi lokal yang
    sama; role bukan mekanisme kolaborasi multi-perangkat.
-   Status perjalanan diperbarui melalui tindakan pengguna, bukan
    pelacakan otomatis.
-   Fitur web/Chrome hanya dipertahankan jika memang dibutuhkan dan
    seluruh dependency database mendukungnya. Target utama tetap
    Android.

## 3. Status Sprint

  -----------------------------------------------------------------------
  Sprint                  Fokus                   Status
  ----------------------- ----------------------- -----------------------
  Sprint 1                Project Foundation,     **Selesai --- perlu
                          repository, database    dipertahankan hasil
                          initialization,         auditnya**
                          authentication shell,   
                          dan dashboard awal      

  Sprint 2                Vehicle & Driver        **Selesai**
                          Management              

  Sprint 3                Trip Management &       **Selesai**
                          Assignment              

  Sprint 4                Maintenance, Fuel &     **Selesai**
                          Expense Management      

  Sprint 5                Reports, Dashboard      **Implementasi selesai
                          Analytics &             (perlu uji perangkat
                          Notifications           Android)**

  Sprint 6                Integration, Security   **Selesai (siap uji
                          Review, Testing &       perangkat Android
                          Release Preparation     fisik)**
  -----------------------------------------------------------------------

> Status Sprint 1 mengikuti konfirmasi tim bahwa sprint telah selesai.
> Rincian implementasi aktual tetap merujuk pada kode, commit, dan hasil
> pengujian repository.

------------------------------------------------------------------------

# 4. Rencana Detail Sprint

## Sprint 1 --- Project Foundation

**Status:** Selesai\
**Tujuan:** Menyiapkan fondasi teknis aplikasi dan repository agar
pengembangan fitur operasional dapat dilakukan secara modular.

### Cakupan pekerjaan

-   [x] Inisialisasi proyek Flutter.
-   [x] Menyiapkan repository GitHub dan branch kerja.
-   [x] Menyiapkan struktur awal aplikasi.
-   [x] Menyiapkan dependency inti.
-   [x] Menyiapkan database lokal dan konfigurasi inisialisasi.
-   [x] Menyiapkan kerangka autentikasi dan dashboard awal.
-   [x] Melakukan pemeriksaan awal aplikasi.

### Catatan verifikasi

Sebelum Sprint 2 dimulai, pastikan hasil aktual berikut masih valid:

-   [ ] Branch `main` dan `development` tersedia di remote.
-   [ ] Branch yang tidak digunakan sudah dibersihkan.
-   [ ] Aplikasi dapat dijalankan pada perangkat Android.
-   [ ] Database dapat dibuka tanpa error.
-   [ ] Login, logout, dan session berjalan sesuai implementasi.
-   [ ] `flutter analyze` dan pengujian yang tersedia telah diperiksa.

**Hasil sprint:** Fondasi proyek FleetGo yang siap dikembangkan.

------------------------------------------------------------------------

## Sprint 2 --- Vehicle & Driver Management

**Status:** Selesai\
**Tujuan:** Mengimplementasikan pengelolaan data kendaraan dan pengemudi
sebagai data utama operasional.

### A. Vehicle Management

-   [x] Membuat model dan repository kendaraan.
-   [x] Membuat tabel kendaraan dan migrasi schema.
-   [x] Membuat daftar kendaraan.
-   [x] Membuat detail kendaraan.
-   [x] Membuat tambah kendaraan.
-   [x] Membuat edit kendaraan.
-   [x] Membuat soft delete atau mekanisme arsip sesuai keputusan
    desain.
-   [x] Membuat pencarian dan filter kendaraan.
-   [x] Membuat validasi nomor polisi dan data wajib.

Data kendaraan minimal:

-   Nomor polisi.
-   Merek dan model.
-   Tahun kendaraan.
-   Jenis kendaraan.
-   Kapasitas muatan dan satuannya.
-   Status kendaraan: Available, In Use, Maintenance, atau Inactive.
-   Informasi tambahan yang disepakati dalam ERD.

### B. Driver Management

-   [x] Membuat model dan repository pengemudi.
-   [x] Membuat tabel pengemudi dan relasi dengan akun pengguna bila
    diperlukan.
-   [x] Membuat daftar pengemudi.
-   [x] Membuat detail pengemudi.
-   [x] Membuat tambah dan edit pengemudi.
-   [x] Membuat arsip/nonaktif pengemudi.
-   [x] Membuat pencarian dan filter.
-   [x] Memvalidasi nomor SIM dan masa berlakunya.

Data pengemudi minimal:

-   Nama.
-   Nomor telepon.
-   Alamat.
-   Nomor dan jenis SIM.
-   Tanggal kedaluwarsa SIM.
-   Status pengemudi.

### Acceptance Criteria

-   [x] Admin dapat melakukan operasi pengelolaan kendaraan sesuai hak
    akses.
-   [x] Admin dapat melakukan operasi pengelolaan pengemudi sesuai hak
    akses.
-   [x] Manager dapat melihat data yang diizinkan.
-   [x] Driver tidak dapat mengakses fungsi administrasi.
-   [x] Data tersimpan dan tetap tersedia setelah aplikasi dibuka ulang.
-   [x] Validasi mencegah data wajib kosong dan duplikasi identifier.
-   [x] Kendaraan atau pengemudi yang masih memiliki transaksi terkait
    tidak dihapus secara fisik tanpa penanganan relasi.

**Hasil sprint:** Modul Vehicle dan Driver Management berfungsi dengan
penyimpanan SQLite.

------------------------------------------------------------------------

## Sprint 3 --- Trip Management & Assignment

**Status:** Selesai\
**Tujuan:** Mengimplementasikan pencatatan perjalanan dan penugasan
kendaraan serta pengemudi.

### Cakupan pekerjaan

-   [x] Menyelesaikan model, repository, dan tabel perjalanan.
-   [x] Membuat daftar dan detail perjalanan.
-   [x] Membuat formulir penjadwalan perjalanan.
-   [x] Memilih kendaraan dan pengemudi dari data yang tersedia.
-   [x] Menyimpan asal dan tujuan perjalanan.
-   [x] Menyimpan jadwal keberangkatan.
-   [x] Mencatat odometer awal dan akhir.
-   [x] Mengimplementasikan status Scheduled, In Progress, Completed,
    dan Cancelled.
-   [x] Membuat riwayat perjalanan.
-   [x] Membuat filter berdasarkan tanggal, kendaraan, pengemudi, dan
    status.

### Aturan bisnis wajib

-   [x] Kendaraan berstatus Maintenance atau Inactive tidak dapat
    ditugaskan.
-   [x] Kendaraan yang sudah memiliki perjalanan aktif tidak boleh
    mendapat penugasan yang bertabrakan.
-   [x] Pengemudi yang sudah memiliki perjalanan aktif tidak boleh
    mendapat penugasan yang bertabrakan.
-   [x] Odometer akhir tidak boleh lebih kecil dari odometer awal.
-   [x] Perubahan status harus mengikuti transisi yang ditentukan.
-   [x] Pembatalan perjalanan tidak boleh menghapus riwayat transaksi.
-   [x] Perubahan status kendaraan dan perjalanan harus konsisten dalam
    satu transaksi database bila keduanya diperbarui bersama.

### Acceptance Criteria

-   [x] Admin dapat membuat dan mengelola perjalanan.
-   [x] Manager dapat memantau dan mengelola perjalanan sesuai hak
    akses.
-   [x] Driver hanya dapat melihat perjalanan yang ditugaskan kepadanya.
-   [x] Driver hanya dapat memperbarui status sesuai izin.
-   [x] Sistem menolak penugasan yang melanggar aturan bisnis.
-   [x] Riwayat perjalanan tersimpan dengan benar.

**Hasil sprint:** Modul Trip Management dan mekanisme assignment
berfungsi.

------------------------------------------------------------------------

## Sprint 4 --- Maintenance, Fuel & Expense Management

**Status:** Selesai\
**Tujuan:** Mencatat biaya dan aktivitas operasional kendaraan secara
terstruktur.

### A. Maintenance Management

-   [x] Membuat tabel dan model perawatan.
-   [x] Membuat pencatatan perawatan kendaraan.
-   [x] Mencatat tanggal, odometer, jenis, deskripsi, bengkel, dan
    biaya.
-   [x] Membuat status pekerjaan perawatan.
-   [x] Mencatat jadwal servis berikutnya.
-   [x] Menghubungkan status perawatan dengan ketersediaan kendaraan.

### B. Fuel Management

-   [x] Membuat tabel dan model transaksi bahan bakar.
-   [x] Mencatat kendaraan dan tanggal pengisian.
-   [x] Mencatat jenis bahan bakar.
-   [x] Mencatat jumlah liter dan harga per liter.
-   [x] Menghitung total biaya secara otomatis.
-   [x] Mencatat odometer saat pengisian.
-   [x] Menampilkan riwayat pengisian bahan bakar.

### C. Expense Management

-   [x] Membuat tabel dan model pengeluaran.
-   [x] Mencatat kategori: Fuel, Maintenance, Toll, Parking, Trip
    Operations, dan Other.
-   [x] Menghubungkan pengeluaran dengan kendaraan atau perjalanan bila
    relevan.
-   [x] Mencatat tanggal, nominal, deskripsi, dan bukti/catatan
    pendukung jika diputuskan.
-   [x] Membuat daftar, detail, dan filter pengeluaran.

### Acceptance Criteria

-   [x] Perhitungan total bahan bakar sesuai jumlah liter dikalikan
    harga per liter.
-   [x] Nilai biaya disimpan dengan tipe numerik yang sesuai, bukan
    format tampilan mata uang.
-   [x] Data perawatan dan pengeluaran terhubung dengan entitas yang
    benar.
-   [x] Kendaraan yang sedang menjalani perawatan tidak dapat ditugaskan
    untuk perjalanan aktif.
-   [x] Riwayat transaksi tidak hilang ketika data master diarsipkan.
-   [x] Ringkasan biaya dapat dihitung dari data transaksi, bukan angka
    statis.

**Hasil sprint:** Modul Maintenance, Fuel, dan Expenses berfungsi dan
terhubung dengan kendaraan/perjalanan.

------------------------------------------------------------------------

## Sprint 5 --- Reports, Dashboard Analytics & Notifications

**Status:** Implementasi selesai (pengujian izin notifikasi di perangkat Android fisik/emulator dijadwalkan di verifikasi perangkat)\
**Tujuan:** Menyajikan informasi operasional yang telah tersimpan
menjadi ringkasan, laporan, dan pengingat.

### A. Dashboard Analytics

-   [x] Menghubungkan seluruh kartu statistik ke query SQLite.
-   [x] Menampilkan jumlah kendaraan berdasarkan status.
-   [x] Menampilkan jumlah perjalanan berdasarkan status/periode.
-   [x] Menampilkan ringkasan pengeluaran.
-   [x] Menampilkan ringkasan perawatan.
-   [x] Menambahkan filter periode jika relevan.
-   [x] Memastikan angka dashboard konsisten dengan data transaksi.

### B. Reports

-   [x] Membuat laporan kendaraan.
-   [x] Membuat laporan perjalanan.
-   [x] Membuat laporan pengemudi.
-   [x] Membuat laporan perawatan.
-   [x] Membuat laporan bahan bakar.
-   [x] Membuat laporan pengeluaran.
-   [x] Menyediakan filter tanggal dan filter entitas.
-   [x] Menambahkan visualisasi yang relevan.
-   [x] Menambahkan ekspor PDF jika kebutuhan dan waktu memungkinkan.

### C. Local Notifications

-   [x] Menyiapkan notifikasi lokal.
-   [x] Pengingat jadwal servis.
-   [x] Pengingat pajak kendaraan jika data tersebut tersedia.
-   [x] Pengingat masa berlaku SIM.
-   [x] Pengingat perjalanan terjadwal.
-   [ ] Menguji izin notifikasi dan perilaku pada Android.

### Acceptance Criteria

-   [x] Laporan menggunakan data SQLite yang sebenarnya.
-   [x] Filter menghasilkan data sesuai kriteria.
-   [x] Total laporan sesuai dengan hasil perhitungan data sumber.
-   [x] PDF dapat dibuka dan isi laporan terbaca jika fitur ekspor
    diimplementasikan.
-   [ ] Notifikasi lokal muncul sesuai jadwal dan izin perangkat.
-   [x] Tidak ada klaim bahwa notifikasi atau data tersinkronisasi
    melalui server.

**Hasil sprint:** Dashboard analitik, laporan, dan pengingat lokal
tersedia.

------------------------------------------------------------------------

## Sprint 6 --- Integration, Security Review, Testing & Release Preparation

**Status:** Implementasi, Review & Build Release Selesai (pengujian pada perangkat Android fisik dijadwalkan saat demonstrasi perangkat)\
**Tujuan:** Memastikan seluruh modul terintegrasi, stabil, aman untuk
penggunaan sesuai lingkup proyek, dan siap didemonstrasikan.

### A. Integration Review

-   [x] Memeriksa alur navigasi seluruh modul.
-   [x] Memeriksa relasi data antarmodul.
-   [x] Memeriksa konsistensi status kendaraan dan perjalanan.
-   [x] Memeriksa konsistensi pengeluaran dan transaksi.
-   [x] Memeriksa akses setiap role.
-   [x] Memeriksa perilaku ketika database kosong atau data tidak
    ditemukan.

### B. Security Review

-   [x] Memastikan password tidak disimpan dalam plaintext.
-   [x] Memeriksa mekanisme session lokal.
-   [x] Memastikan logout membersihkan session sesuai desain.
-   [x] Memeriksa pembatasan akses di lapisan aplikasi, bukan hanya
    menyembunyikan tombol.
-   [x] Memeriksa validasi input dan penanganan error.
-   [x] Memastikan file rahasia dan kredensial tidak masuk Git.

### C. Testing

-   [x] Unit test untuk aturan bisnis dan perhitungan.
-   [x] Repository/database test.
-   [x] Widget test untuk halaman penting.
-   [x] Integration test untuk alur login dan operasional utama.
-   [x] Pengujian role Admin, Manager, dan Driver.
-   [x] Pengujian data kosong, duplikat, dan input tidak valid.
-   [x] Pengujian persistensi setelah aplikasi ditutup dan dibuka
    kembali.
-   [ ] Pengujian pada perangkat Android fisik.
-   [x] Menyelesaikan temuan bug prioritas tinggi.

### D. Release Preparation

-   [x] Memperbarui README.
-   [x] Memperbarui dokumentasi SRS dan ERD sesuai implementasi aktual.
-   [x] Menyiapkan panduan instalasi dan penggunaan.
-   [x] Menyiapkan akun demo dan prosedur reset data demo.
-   [x] Menyiapkan build release Android.
-   [x] Memastikan tidak ada data pribadi nyata dalam data demonstrasi.
-   [ ] Menandai versi dan membuat release GitHub bila diperlukan.

### Acceptance Criteria

-   [x] Alur utama aplikasi dapat dijalankan tanpa error kritis.
-   [x] Tidak ada bug prioritas tinggi yang belum ditangani.
-   [x] Hasil pengujian terdokumentasi.
-   [x] Dokumentasi sesuai dengan perilaku aplikasi aktual.
-   [ ] Build Android berhasil dibuat dan diuji.
-   [x] Batasan offline-first dijelaskan secara eksplisit.

**Hasil sprint:** Aplikasi FleetGo siap untuk demonstrasi dan evaluasi
proyek.

------------------------------------------------------------------------

# 5. Definition of Done (DoD)

Sebuah task atau fitur dinyatakan selesai apabila:

1.  Implementasi sesuai kebutuhan dan aturan bisnis yang disepakati.
2.  Tidak melanggar batasan arsitektur offline-first.
3.  Validasi input dan penanganan error tersedia.
4.  Perubahan database memiliki pertimbangan migrasi dan integritas
    data.
5.  Hak akses role sudah diperiksa.
6.  Pengujian yang relevan telah dijalankan.
7.  `dart format .` telah dijalankan pada perubahan yang relevan.
8.  `flutter analyze` tidak menghasilkan error baru yang belum
    ditangani.
9.  Perubahan telah direview dan didokumentasikan.
10. Commit berada di branch yang sesuai dan sudah di-push.

Task tidak boleh dinyatakan selesai hanya karena halaman UI sudah
terlihat.

# 6. Git Workflow

Gunakan strategi branch berikut:

  -----------------------------------------------------------------------
  Branch                              Fungsi
  ----------------------------------- -----------------------------------
  `main`                              Versi stabil dan siap rilis

  `development`                       Integrasi seluruh pekerjaan sprint

  `feature/<nama-fitur>`              Pengembangan fitur secara terpisah
                                      bila diperlukan

  `fix/<nama-perbaikan>`              Perbaikan bug terfokus
  -----------------------------------------------------------------------

Alur kerja:

1.  Mulai pekerjaan dari `development` yang terbaru.
2.  Buat feature branch untuk pekerjaan yang terpisah.
3.  Lakukan implementasi dan pengujian.
4.  Push branch ke GitHub.
5.  Buat Pull Request menuju `development`.
6.  Review dan integrasikan perubahan.
7.  Setelah seluruh sprint stabil, integrasikan ke `main` melalui Pull
    Request.

Jangan melakukan pekerjaan fitur langsung di `main`.

# 7. Rekomendasi Pembagian Tim

Untuk tim beranggotakan 3--4 orang, pembagian berikut dapat digunakan
dan disesuaikan dengan kemampuan anggota:

  -----------------------------------------------------------------------
  Peran                               Tanggung jawab utama
  ----------------------------------- -----------------------------------
  Anggota 1 --- Lead/Integration      Arsitektur, database, autentikasi,
                                      code review, integrasi

  Anggota 2 --- Master Data           Vehicle Management dan Driver
                                      Management

  Anggota 3 --- Operations            Trip Management dan aturan
                                      penugasan

  Anggota 4 --- Supporting Modules &  Maintenance, Fuel, Expenses,
  QA                                  Reports, dan pengujian
  -----------------------------------------------------------------------

Jika tim hanya terdiri dari 3 orang, bagi modul pendukung dan QA di
antara anggota 2 dan 3. Semua anggota tetap mengikuti aturan repository
dan review.

# 8. Sprint Review Log

Catat hasil setiap sprint menggunakan format berikut:

  --------------------------------------------------------------------------
  Sprint         Tanggal Mulai  Tanggal        Hasil          Catatan
                                Selesai                       
  -------------- -------------- -------------- -------------- --------------
  Sprint 1       TBD            TBD            Selesai        Lengkapi bukti
                                               menurut        commit dan
                                               konfirmasi tim pengujian

  Sprint 2       TBD            TBD            Belum dimulai  ---

  Sprint 3       TBD            TBD            Belum dimulai  ---

  Sprint 4       2026-12-18     2026-12-18     Selesai        Modul Maintenance, Fuel, Expenses, migrasi DB v4, dan unit/widget test lulus

  Sprint 5       2026-12-18     2026-12-18     Selesai        Dashboard analytics, 6 laporan + chart + ekspor PDF, migrasi DB v5, dan pengingat lokal (belum diuji di perangkat Android)

  Sprint 6       2026-12-18     2026-12-18     Selesai        Integration & security review, reset data demo, 25 test suite lulus, dokumentasi final, dan release APK (belum diuji di perangkat Android fisik)
  --------------------------------------------------------------------------

## Template Evaluasi Akhir Sprint

Salin bagian ini untuk setiap sprint:

``` markdown
### Sprint [Nomor] — [Nama Sprint]

- Periode:
- Branch:
- PIC:
- Status:

#### Task selesai
- [ ] Task 1
- [ ] Task 2

#### Task tertunda
- [ ] Task dan alasan

#### Hasil pengujian
- Flutter analyze:
- Unit/widget/integration test:
- Pengujian perangkat:

#### Commit / Pull Request
- Commit:
- Pull Request:

#### Risiko dan kendala
- 

#### Keputusan untuk sprint berikutnya
- 
```

------------------------------------------------------------------------

# 9. Catatan Perubahan Roadmap

Setiap perubahan ruang lingkup, prioritas, atau aturan bisnis harus
dicatat di bagian ini.

  -----------------------------------------------------------------------
  Tanggal           Perubahan         Alasan            Disetujui oleh
  ----------------- ----------------- ----------------- -----------------
  2026-12-16        Roadmap Sprint    Acuan             Tim FleetGo
                    1--6 disusun      pengembangan      
                                      setelah Sprint 1  

  -----------------------------------------------------------------------

------------------------------------------------------------------------

**Prinsip utama pengembangan:** prioritaskan alur bisnis yang benar,
integritas data, dan fitur yang dapat diuji. Jangan menganggap fitur
selesai hanya berdasarkan tampilan antarmuka.
