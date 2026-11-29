# Laporan Verifikasi ClassMate

Tanggal: 29 November 2026 · Kode: commit `2708fb1` (branch `main`)
Acuan: *PRD ClassMate v0.4* (`PRD_ClassMate_Firebase.docx`) dan fitur tambahan yang sudah dibuat.
Sifat: **laporan saja**. Tidak ada kode atau database yang diubah selama verifikasi.

> **Pembaruan 29 November 2026 (setelah laporan):** temuan **T1 sudah dikerjakan**. Fitur NTF (notifikasi pengingat jadwal dan tenggat) kini ada, dengan 8 tes baru (`test/pengingat_test.dart`, total 71 tes lulus) dan APK debug berhasil dibangun. AC-09 masih perlu dicek di HP (centang H1–H3).

## Ringkasan

| Pemeriksaan | Hasil |
|---|---|
| `flutter analyze` | 1 catatan *info* (impor tidak perlu di `tool/tangkap_layar_test.dart`), tanpa error atau warning |
| `flutter test` | **63 tes lulus**, 0 gagal |
| Tangkapan 33 layar (mode demo, 390×844) | Semua tampil, **0 overflow atau exception** di log |
| Migrasi Supabase | **7 dari 7** sudah diterapkan (`supabase migration list --remote`) |
| Supabase advisors | **0 ERROR**; 25 WARN (lihat Temuan) |
| Uji di HP Infinix (mode demo) | **Belum dilakukan.** HP tidak terdeteksi `adb` saat verifikasi |
| Uji dengan akun Supabase asli | Belum. Perlu dilakukan pengguna (lihat daftar centang di bawah) |

**Fitur PRD:** 5 dari 7 lulus, 1 lulus dengan pengganti, dan 1 belum dibuat:
- lulus: AUTH, DSB, ABS, JDW, KAS;
- lulus dengan pengganti: TGS (Google Drive diganti Supabase Storage);
- belum dibuat: NTF (notifikasi).

**Acceptance criteria:**
- 7 lulus: AC-01, AC-03, AC-04, AC-05, AC-06, AC-07, AC-08;
- 1 sebagian: AC-02, baru ditelaah dari kode dan aturan server, belum diuji langsung dengan akun anggota;
- 1 gagal: AC-09.

Status: **Lulus** = berfungsi dan ada bukti · **Sebagian** = sebagian berfungsi atau belum diuji langsung · **Diganti** = berfungsi dengan cara lain dari PRD · **Belum** = belum dibuat.

## 1. Fitur PRD (§4)

| Fitur | Kebutuhan | Status | Bukti |
|---|---|---|---|
| **AUTH** | Login Google; hanya email terdaftar yang diberi akses; nama dan username tampil; hak Anggota dibedakan dari Admin | **Lulus** | `SupabaseAuthRepository._muatPengguna` menolak email yang tidak ada di `users`. Login Google aktif (`googleWebClientId` terisi). Login email + password juga tersedia (tambahan). Menu berbeda per peran lewat `Pengguna.menuUtama`. Nama dan username tampil di kartu sapaan beranda dan di Profil (layar 02, 10, 11). Tes: `models_test` "memilih Admin atau Anggota" |
| **DSB** | Jadwal hari ini, tugas dekat tenggat, sesi absensi aktif | **Lulus** | `dashboard_page.dart` (`_KartuPresensi`, `_BagianJadwal`, `_BagianTenggat`); layar 02, 11, 15 |
| **ABS** | Admin membuat sesi dan token acak; anggota absen dengan token; token salah, kedaluwarsa, dan ganda ditolak; rekap per sesi dan per anggota | **Lulus** | Fungsi server `absen()` memeriksa status, jam mulai/selesai (WITA), token, dan unique (absen ganda). Token di tabel `sesi_token` hanya terbaca pengelola. Rekap per sesi di `absensi_page.dart` (`rekapSesi`); per anggota di **Rekap & Ekspor** dan Rekap Kehadiran. Tes: `widget_test` "token salah ditolak, token benar tercatat" (termasuk absen ulang), `models_test` token 6 karakter dan `masihBerlaku` |
| **TGS** | Admin membuat tugas; anggota mengunggah sebelum tenggat; berkas bisa diganti; admin melihat siapa yang sudah dan belum mengumpulkan; batas ukuran dan format | **Diganti** (lulus) | Berkas di **Supabase Storage** (bucket privat `tugas`, maks. 10 MB, daftar MIME), bukan Google Drive, sesuai keputusan pengguna. Aturan server `boleh_ubah_berkas_tugas` dan `boleh_baca_berkas_tugas`, ditambah policy `pengumpulan` sebelum tenggat. Ganti berkas tersedia. Yang **belum** mengumpulkan hanya terlihat di Rekap & Ekspor → Tugas (lihat T2). Tes: `berkas_tugas_test` (4 tes) |
| **JDW** | Jadwal dan tenggat di tampilan harian dan penuh; tambah, ubah, hapus; peringatan bentrok sebelum simpan | **Lulus** | `jadwal_page.dart`: harian (tenggat per hari) dan mingguan (chip "Tenggat"). Bentrok lewat `cariBentrok` dan `Jadwal.bentrokDengan`. Ada juga libur, pindah, dan kuliah tambahan. Tes: `models_test` (4 tes bentrok), `perubahan_jadwal_test`; layar 08, 09, 14 |
| **NTF** (Should) | Pengingat jadwal dan tenggat terjadwal di perangkat | **Lulus** (pembaruan), perlu cek di HP | `Pengingat`, `PengingatJadwal`, `PengingatTenggat` (`lib/models/pengingat.dart`); `PengingatService` dan `NotifikasiLokal` (`lib/services/pengingat_service.dart`); pengaturan di Profil. Tes: `pengingat_test` (8 tes) |
| **KAS** (Could) | Admin mencatat iuran, pemasukan, dan pengeluaran; anggota melihat status iurannya | **Lulus** (melebihi PRD) | `kas_page.dart`: status iuran pribadi, riwayat kelas (iuran orang lain digabung tanpa nama), status iuran per anggota, dan aturan iuran mingguan. Fungsi server dijaga `is_admin()`. Tes: `kas_pengumuman_test` (9 tes) |

## 2. Acceptance Criteria (§10)

| ID | Kriteria | Status | Bukti / catatan |
|---|---|---|---|
| AC-01 | Akun terdaftar login dan melihat nama serta username; akun tidak terdaftar ditolak | **Lulus** | Kode `_muatPengguna`; mode demo pada layar 02 dan 11. Penolakan akun tidak terdaftar perlu dicek dengan akun asli (centang A3) |
| AC-02 | Anggota tidak bisa mengakses fungsi Admin, termasuk lewat panggilan langsung ke database | **Sebagian** | Ditelaah: 15 tabel memakai RLS dengan policy per peran. Fungsi admin (`atur_iuran`, `aktifkan_semester`, `setujui/tolak_pendaftaran`, `daftar_akun`, `status_iuran`, `rekap_absen`, `daftar_mahasiswa`) memeriksa `is_admin()` atau `boleh_kelola()`. Edge Function `kelola-akun` memeriksa admin. Belum diuji langsung dengan token akun anggota |
| AC-03 | Absen hanya berhasil dengan token benar yang masih berlaku | **Lulus** | `absen()` di server; `widget_test` |
| AC-04 | Tidak bisa absen dua kali di sesi yang sama | **Lulus** | Unique `kehadiran` lalu `sudah_absen`; `widget_test` |
| AC-05 | Unggahan sebelum tenggat tersimpan dan statusnya "sudah dikumpulkan"; setelah tenggat ditolak | **Lulus** (Storage, bukan Drive) | Policy Storage dan `pengumpulan` membandingkan `now() < tenggat`; `berkas_tugas_test` "ditolak setelah tenggat"; layar 31 dan 32 |
| AC-06 | Berkas melebihi batas ditolak dengan pesan jelas | **Lulus** | `PenyimpananBerkas.periksa` ("Ukuran berkas maksimal 10 MB.") dan `file_size_limit` bucket; `berkas_tugas_test` |
| AC-07 | Jadwal dan tenggat tampil di tampilan harian dan penuh | **Lulus** | Layar 08 dan 09; `jadwal_page.dart` |
| AC-08 | Jadwal bertabrakan memunculkan peringatan bentrok | **Lulus** | `models_test`, `perubahan_jadwal_test` (`bentrokPada`) |
| AC-09 | Pengingat jadwal dan tenggat muncul di ponsel | **Sebagian** (pembaruan) | Penjadwalan diuji otomatis; kemunculan di HP perlu dicek (H1–H3) |

## 3. Kebutuhan non-fungsional (§5) dan UI/UX (§7)

| Kebutuhan | Status | Catatan |
|---|---|---|
| Keamanan diperiksa di server | **Lulus** (Supabase RLS menggantikan Firestore Rules) | Lihat AC-02 dan bagian Temuan. Password memang ada (login email), tetapi disimpan di Supabase Auth, bukan di aplikasi |
| Biaya Rp0 | **Lulus**, dengan risiko | Supabase Free. Proyek dijeda otomatis bila sepekan tidak aktif (T9) |
| Performa dan cache offline | **Sebagian** | Tidak ada cache offline (T5). Waktu muat dashboard di 4G belum diukur |
| Keandalan unggah (pesan jelas, bisa diulang tanpa kehilangan isian) | **Sebagian** | Pesan gagal jelas, dan berkas yatim dihapus bila pencatatan gagal. Mengulang harus memilih berkas lagi (T4) |
| Responsif | **Lulus** untuk ponsel | Diuji pada 390 px tanpa overflow; tablet belum diuji |
| Bottom navigation | **Lulus** | 5 tab, ditambah pita arsip semester di atasnya |
| Konsistensi warna, tipografi, komponen | **Lulus** | Token `Warna`, Inter, komponen `umum.dart` |
| Status aksi jelas (diproses, berhasil, gagal) | **Lulus** | Absen, unggah, daftar, ekspor, dan simpan memakai indikator dan pesan |
| Keadaan kosong informatif | **Lulus** | `KeadaanKosong` di jadwal, tugas, rekap, semester, dan pengumpulan |

## 4. Fitur tambahan (di luar PRD)

| Fitur | Status | Bukti |
|---|---|---|
| Pengumuman kelas | **Lulus** | `pengumuman_page.dart`; layar 17; `kas_pengumuman_test` |
| Rekap kehadiran pribadi (ambang 75%) | **Lulus** | `rekap_kehadiran_page.dart`; layar 18 |
| Rekap & Ekspor PDF/Excel (format daftar hadir kampus) | **Lulus** | `lib/ekspor/*`; `rekap_test` (10 tes); layar 22–24; contoh PDF sudah dibandingkan dengan formulir asli |
| Daftar akun dan persetujuan admin | **Lulus** (demo), perlu uji asli | Trigger `catat_pendaftaran`, `setujui_pendaftaran`; `daftar_semester_test`; layar 26–28 |
| Semester aktif dan arsip | **Lulus** (demo), perlu uji asli | `saring_semester.dart`, `kelola_semester_page.dart`; `daftar_semester_test` (widget arsip lalu kembali); layar 29 dan 30 |
| Unggah berkas tugas (Storage) | **Lulus** (demo), perlu uji asli | Lihat TGS |
| Login Google | Kode siap, **belum diuji** | Butuh uji di HP (centang A2) |
| Peran dosen | **Lulus** | `supabase_pemetaan_test` "peran dosen diperlakukan seperti admin" |
| Kelola akun dan kelola mata kuliah | **Lulus** | `widget_test` "kelola akun dan liburkan satu pertemuan" |
| Logo, layar muat, splash Android | **Lulus** (tangkapan), splash belum dilihat di HP | Layar 25; `values-v31/styles.xml` |
| Mode demo | **Lulus** | Semua tangkapan layar memakai mode demo |

## 5. Temuan dan saran (belum dikerjakan)

| # | Keparahan | Temuan | Saran |
|---|---|---|---|
| T1 | ~~Tinggi~~ **Selesai** | NTF belum ada, sehingga AC-09 gagal | Sudah dibuat (lihat pembaruan di atas) |
| T2 | Sedang | Halaman detail tugas (admin) hanya menampilkan yang **sudah** mengumpulkan | Tampilkan juga daftar yang belum, dengan data dari `RekapRepository.rekapTugas` |
| T3 | Rendah | Rekap Pengumpulan menampilkan email, bukan nama mahasiswa | Ambil nama lewat `daftar_mahasiswa()` |
| T4 | Rendah | Unggah yang gagal harus memilih berkas ulang | Simpan berkas terpilih dan beri tombol **Coba lagi** |
| T5 | Sedang | Tidak ada cache offline; tanpa internet, data tidak tampil | Simpan data terakhir di penyimpanan lokal (mis. `shared_preferences`/`hive`) |
| T6 | Rendah (sekarang satu kelas) | Policy baca `jadwal`, `sesi_absensi`, `tugas`, `mata_kuliah` belum dibatasi `kelas_id`; `absen()` tidak memeriksa kelas sesi | Tambahkan syarat `kelas_saya_id()` bila satu proyek dipakai lebih dari satu kelas |
| T7 | Rendah | Advisor: *Leaked password protection* Supabase Auth mati | Aktifkan di Authentication → Policies bila paket mengizinkan |
| T8 | Info | Advisor: 23 fungsi `security definer` bisa dipanggil pengguna login. Semua punya pemeriksaan peran di dalamnya. Dua di antaranya fungsi trigger (`catat_pendaftaran`, `isi_semester_mata_kuliah`) yang tidak bisa dipanggil langsung | Opsional: `revoke execute ... from authenticated` untuk dua fungsi trigger itu |
| T9 | Info / risiko | Supabase Free menjeda proyek yang sepekan tidak aktif | Buka aplikasi atau dashboard rutin, atau pakai pemantau sederhana |
| T10 | Info | `daftar_kelas_publik()` bisa dipanggil tanpa login (sengaja, untuk formulir daftar); hanya membuka nama kelas | Biarkan, atau batasi bila nama kelas dianggap rahasia |
| T11 | Rendah | Catatan analyze: impor `dart:typed_data` tidak perlu di `tool/tangkap_layar_test.dart` | Hapus baris impor itu |
| T12 | Info | Data demo memunculkan sesi absen contoh pada hari tanpa kuliah (mis. Minggu) | Tidak memengaruhi data asli |
| D1 | Deviasi disengaja | PRD: berkas di Google Drive. Aplikasi: Supabase Storage | Perbarui PRD |
| D2 | Deviasi disengaja | PRD: backend Firebase. Aplikasi: Supabase. Login email + password ditambahkan selain Google | Perbarui PRD |

## 6. Daftar centang uji dengan akun asli (dilakukan pengguna)

Jalankan `flutter run` tanpa `DEMO=true`. Siapkan satu akun admin dan satu akun mahasiswa. Hasil tiap baris: ✅ / ❌ beserta pesan yang muncul.

**A. Masuk**
- [ ] A1. Login email + password akun admin → beranda admin dengan nama, peran, kelas, dan semester.
- [ ] A2. **Masuk dengan Google** memakai email yang ada di Test users **dan** tabel `users` → berhasil masuk.
- [ ] A3. Login Google memakai email yang belum ada di `users` → ditolak dengan pesan "tidak memiliki akses".
- [ ] A4. Splash Android menampilkan logo di latar biru muda, lalu layar muat (tanpa layar putih atau hitam).

**B. Daftar akun**
- [ ] B1. Layar login → **Daftar** → isi data → muncul "Pendaftaran terkirim".
- [ ] B2. Coba masuk dengan akun itu → pesan "menunggu persetujuan".
- [ ] B3. Admin: beranda menampilkan "1 pendaftaran menunggu" → **Setujui** → akun bisa masuk.
- [ ] B4. Pendaftaran lain → **Tolak** → saat masuk muncul pesan "ditolak".

**C. Absensi**
- [ ] C1. Admin membuat sesi → token tampil.
- [ ] C2. Mahasiswa memasukkan token salah → ditolak.
- [ ] C3. Token benar → "Presensi Berhasil Dicatat!"; absen ulang → "sudah absen".
- [ ] C4. Admin melihat nama mahasiswa itu di rekap sesi.

**D. Tugas dan berkas**
- [ ] D1. Admin membuat tugas.
- [ ] D2. Mahasiswa mengunggah PDF (< 10 MB) → "Sudah dikumpulkan" → tombol buka menampilkan berkasnya.
- [ ] D3. Berkas > 10 MB atau `.exe` → ditolak dengan pesan.
- [ ] D4. **Ganti Berkas** → berkas baru tampil.
- [ ] D5. Admin membuka berkas dari Rekap Pengumpulan.
- [ ] D6. Ubah tenggat tugas ke waktu lampau → mahasiswa tidak bisa mengunggah lagi.

**E. Jadwal dan semester**
- [ ] E1. Admin menambah jadwal yang bentrok → muncul peringatan bentrok.
- [ ] E2. Profil → Semester: buat semester baru → **Buka semester ini** → pita "Arsip …" muncul → **Ke semester aktif**.
- [ ] E3. Mahasiswa hanya melihat mata kuliah semester aktif.

**F. Kas, pengumuman, rekap**
- [ ] F1. Admin mencatat iuran dan pengeluaran → saldo berubah; mahasiswa melihat status iurannya sendiri.
- [ ] F2. Admin membuat pengumuman penting → tampil di beranda mahasiswa.
- [ ] F3. Rekap & Ekspor → **Unduh PDF** dan **Unduh Excel** untuk Absen, Tugas, dan Kas → berkas terbuka benar.

**G. Hak akses (AC-02)**
- [ ] G1. Akun mahasiswa tidak melihat menu Buat Sesi, Kelola Akun, Semester, atau Rekap & Ekspor.
- [ ] G2. Akun mahasiswa tidak melihat token sesi atau berkas tugas mahasiswa lain.

**H. Notifikasi pengingat (AC-09)**
- [ ] H1. Saat pertama masuk, HP meminta izin notifikasi → Izinkan. Profil → Pengingat → **Coba** → notifikasi muncul.
- [ ] H2. Admin membuat jadwal tambahan 20 menit dari sekarang → sekitar 15 menit sebelumnya muncul pengingat kuliah, walau aplikasi ditutup.
- [ ] H3. Admin membuat tugas bertenggat 3 jam 10 menit dari sekarang → mahasiswa mendapat pengingat "Tenggat 3 jam lagi" sekitar 10 menit kemudian; setelah tugas dikumpulkan, pengingatnya tidak muncul.

## Cara mengulang verifikasi

```bash
flutter analyze
flutter test
flutter test tool/tangkap_layar_test.dart --dart-define=TANGKAP_DIR=build/tangkap
npx supabase migration list --remote
npx supabase db advisors --remote --type all
```
