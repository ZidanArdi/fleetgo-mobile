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

  Sprint 4                Maintenance, Fuel &     Belum dimulai
                          Expense Management      

  Sprint 5                Reports, Dashboard      Belum dimulai
                          Analytics &             
                          Notifications           

  Sprint 6                Integration, Security   Belum dimulai
                          Review, Testing &       
                          Release Preparation     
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

**Tujuan:** Mencatat biaya dan aktivitas operasional kendaraan secara
terstruktur.

### A. Maintenance Management

-   [ ] Membuat tabel dan model perawatan.
-   [ ] Membuat pencatatan perawatan kendaraan.
-   [ ] Mencatat tanggal, odometer, jenis, deskripsi, bengkel, dan
    biaya.
-   [ ] Membuat status pekerjaan perawatan.
-   [ ] Mencatat jadwal servis berikutnya.
-   [ ] Menghubungkan status perawatan dengan ketersediaan kendaraan.

### B. Fuel Management

-   [ ] Membuat tabel dan model transaksi bahan bakar.
-   [ ] Mencatat kendaraan dan tanggal pengisian.
-   [ ] Mencatat jenis bahan bakar.
-   [ ] Mencatat jumlah liter dan harga per liter.
-   [ ] Menghitung total biaya secara otomatis.
-   [ ] Mencatat odometer saat pengisian.
-   [ ] Menampilkan riwayat pengisian bahan bakar.

### C. Expense Management

-   [ ] Membuat tabel dan model pengeluaran.
-   [ ] Mencatat kategori: Fuel, Maintenance, Toll, Parking, Trip
    Operations, dan Other.
-   [ ] Menghubungkan pengeluaran dengan kendaraan atau perjalanan bila
    relevan.
-   [ ] Mencatat tanggal, nominal, deskripsi, dan bukti/catatan
    pendukung jika diputuskan.
-   [ ] Membuat daftar, detail, dan filter pengeluaran.

### Acceptance Criteria

-   [ ] Perhitungan total bahan bakar sesuai jumlah liter dikalikan
    harga per liter.
-   [ ] Nilai biaya disimpan dengan tipe numerik yang sesuai, bukan
    format tampilan mata uang.
-   [ ] Data perawatan dan pengeluaran terhubung dengan entitas yang
    benar.
-   [ ] Kendaraan yang sedang menjalani perawatan tidak dapat ditugaskan
    untuk perjalanan aktif.
-   [ ] Riwayat transaksi tidak hilang ketika data master diarsipkan.
-   [ ] Ringkasan biaya dapat dihitung dari data transaksi, bukan angka
    statis.

**Hasil sprint:** Modul Maintenance, Fuel, dan Expenses berfungsi dan
terhubung dengan kendaraan/perjalanan.

------------------------------------------------------------------------

## Sprint 5 --- Reports, Dashboard Analytics & Notifications

**Tujuan:** Menyajikan informasi operasional yang telah tersimpan
menjadi ringkasan, laporan, dan pengingat.

### A. Dashboard Analytics

-   [ ] Menghubungkan seluruh kartu statistik ke query SQLite.
-   [ ] Menampilkan jumlah kendaraan berdasarkan status.
-   [ ] Menampilkan jumlah perjalanan berdasarkan status/periode.
-   [ ] Menampilkan ringkasan pengeluaran.
-   [ ] Menampilkan ringkasan perawatan.
-   [ ] Menambahkan filter periode jika relevan.
-   [ ] Memastikan angka dashboard konsisten dengan data transaksi.

### B. Reports

-   [ ] Membuat laporan kendaraan.
-   [ ] Membuat laporan perjalanan.
-   [ ] Membuat laporan pengemudi.
-   [ ] Membuat laporan perawatan.
-   [ ] Membuat laporan bahan bakar.
-   [ ] Membuat laporan pengeluaran.
-   [ ] Menyediakan filter tanggal dan filter entitas.
-   [ ] Menambahkan visualisasi yang relevan.
-   [ ] Menambahkan ekspor PDF jika kebutuhan dan waktu memungkinkan.

### C. Local Notifications

-   [ ] Menyiapkan notifikasi lokal.
-   [ ] Pengingat jadwal servis.
-   [ ] Pengingat pajak kendaraan jika data tersebut tersedia.
-   [ ] Pengingat masa berlaku SIM.
-   [ ] Pengingat perjalanan terjadwal.
-   [ ] Menguji izin notifikasi dan perilaku pada Android.

### Acceptance Criteria

-   [ ] Laporan menggunakan data SQLite yang sebenarnya.
-   [ ] Filter menghasilkan data sesuai kriteria.
-   [ ] Total laporan sesuai dengan hasil perhitungan data sumber.
-   [ ] PDF dapat dibuka dan isi laporan terbaca jika fitur ekspor
    diimplementasikan.
-   [ ] Notifikasi lokal muncul sesuai jadwal dan izin perangkat.
-   [ ] Tidak ada klaim bahwa notifikasi atau data tersinkronisasi
    melalui server.

**Hasil sprint:** Dashboard analitik, laporan, dan pengingat lokal
tersedia.

------------------------------------------------------------------------

## Sprint 6 --- Integration, Security Review, Testing & Release Preparation

**Tujuan:** Memastikan seluruh modul terintegrasi, stabil, aman untuk
penggunaan sesuai lingkup proyek, dan siap didemonstrasikan.

### A. Integration Review

-   [ ] Memeriksa alur navigasi seluruh modul.
-   [ ] Memeriksa relasi data antarmodul.
-   [ ] Memeriksa konsistensi status kendaraan dan perjalanan.
-   [ ] Memeriksa konsistensi pengeluaran dan transaksi.
-   [ ] Memeriksa akses setiap role.
-   [ ] Memeriksa perilaku ketika database kosong atau data tidak
    ditemukan.

### B. Security Review

-   [ ] Memastikan password tidak disimpan dalam plaintext.
-   [ ] Memeriksa mekanisme session lokal.
-   [ ] Memastikan logout membersihkan session sesuai desain.
-   [ ] Memeriksa pembatasan akses di lapisan aplikasi, bukan hanya
    menyembunyikan tombol.
-   [ ] Memeriksa validasi input dan penanganan error.
-   [ ] Memastikan file rahasia dan kredensial tidak masuk Git.

### C. Testing

-   [ ] Unit test untuk aturan bisnis dan perhitungan.
-   [ ] Repository/database test.
-   [ ] Widget test untuk halaman penting.
-   [ ] Integration test untuk alur login dan operasional utama.
-   [ ] Pengujian role Admin, Manager, dan Driver.
-   [ ] Pengujian data kosong, duplikat, dan input tidak valid.
-   [ ] Pengujian persistensi setelah aplikasi ditutup dan dibuka
    kembali.
-   [ ] Pengujian pada perangkat Android fisik.
-   [ ] Menyelesaikan temuan bug prioritas tinggi.

### D. Release Preparation

-   [ ] Memperbarui README.
-   [ ] Memperbarui dokumentasi SRS dan ERD sesuai implementasi aktual.
-   [ ] Menyiapkan panduan instalasi dan penggunaan.
-   [ ] Menyiapkan akun demo dan prosedur reset data demo.
-   [ ] Menyiapkan build release Android.
-   [ ] Memastikan tidak ada data pribadi nyata dalam data demonstrasi.
-   [ ] Menandai versi dan membuat release GitHub bila diperlukan.

### Acceptance Criteria

-   [ ] Alur utama aplikasi dapat dijalankan tanpa error kritis.
-   [ ] Tidak ada bug prioritas tinggi yang belum ditangani.
-   [ ] Hasil pengujian terdokumentasi.
-   [ ] Dokumentasi sesuai dengan perilaku aplikasi aktual.
-   [ ] Build Android berhasil dibuat dan diuji.
-   [ ] Batasan offline-first dijelaskan secara eksplisit.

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

  Sprint 4       TBD            TBD            Belum dimulai  ---

  Sprint 5       TBD            TBD            Belum dimulai  ---

  Sprint 6       TBD            TBD            Belum dimulai  ---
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
