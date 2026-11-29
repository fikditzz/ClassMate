import 'package:classmate/app.dart';
import 'package:classmate/data/demo/demo_backend.dart';
import 'package:classmate/models/jadwal.dart';
import 'package:classmate/models/pengingat.dart';
import 'package:classmate/models/perubahan_jadwal.dart';
import 'package:classmate/models/tugas.dart';
import 'package:classmate/services/pengingat_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Senin 30 November 2026 pukul 07:00.
final _sekarang = DateTime(2026, 11, 30, 7);

const _senin = Jadwal(
  id: 'j1',
  mataKuliahId: 'pweb',
  hari: 1,
  jamMulai: '07:30',
  jamSelesai: '10:05',
  ruang: 'Lab Pemrograman',
);
const _rabu = Jadwal(
  id: 'j2',
  mataKuliahId: 'mdk',
  hari: 3,
  jamMulai: '13:00',
  jamSelesai: '15:30',
);

String _nama(String id) => switch (id) {
  'pweb' => 'Pemrograman Web',
  'mdk' => 'Matematika Diskrit',
  _ => id,
};

List<Pengingat> _susun({
  PengaturanPengingat pengaturan = const PengaturanPengingat(),
  List<PerubahanJadwal> perubahan = const [],
  List<Tugas> tugas = const [],
  Set<String> terkumpul = const {},
  bool ingatkanTenggat = true,
  int maks = 64,
}) => susunPengingat(
  sekarang: _sekarang,
  pengaturan: pengaturan,
  jadwal: const [_senin, _rabu],
  perubahan: perubahan,
  tugas: tugas,
  tugasTerkumpul: terkumpul,
  namaMataKuliah: _nama,
  ingatkanTenggat: ingatkanTenggat,
  maks: maks,
);

class _PenjadwalPalsu implements PenjadwalNotifikasi {
  final dijadwalkan = <List<Pengingat>>[];
  int dibatalkan = 0;
  int izinDiminta = 0;

  @override
  Future<void> siapkan() async {}

  @override
  Future<bool?> izinDiberikan() async => true;

  @override
  Future<bool> mintaIzin() async {
    izinDiminta++;
    return true;
  }

  @override
  Future<void> jadwalkan(List<Pengingat> daftar) async =>
      dijadwalkan.add(daftar);

  @override
  Future<void> tampilkanSekarang(String judul, String isi) async {}

  @override
  Future<void> batalkanSemua() async => dibatalkan++;
}

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  group('susunPengingat', () {
    test('jadwal sepekan: 15 menit sebelum kuliah, terurut', () {
      final daftar = _susun().whereType<PengingatJadwal>().toList();
      // Senin ini, Rabu ini, dan Senin depan masih dalam 7 hari? Tidak:
      // 7 hari = Senin 30 Nov s.d. Minggu 6 Des.
      expect(daftar.map((p) => p.waktu), [
        DateTime(2026, 11, 30, 7, 15),
        DateTime(2026, 12, 2, 12, 45),
      ]);
      final pertama = daftar.first;
      expect(pertama.judul, 'Pemrograman Web mulai 15 menit lagi');
      expect(pertama.isi, '07:30–10:05 • Lab Pemrograman');
      expect(pertama.kanal, KanalPengingat.jadwal);
    });

    test('kuliah yang pengingatnya sudah lewat dilewati', () {
      final daftar = _susun(
        pengaturan: const PengaturanPengingat(menitJadwal: 60),
      );
      // 07:30 - 60 menit = 06:30, sudah lewat dari 07:00.
      expect(daftar.whereType<PengingatJadwal>().map((p) => p.mulai.day), [2]);
    });

    test('pertemuan yang diliburkan tidak diingatkan', () {
      final daftar = _susun(
        perubahan: [
          PerubahanJadwal(
            jenis: JenisPerubahan.libur,
            mataKuliahId: 'mdk',
            jadwalId: 'j2',
            tanggalAsal: DateTime(2026, 12, 2),
          ),
        ],
      );
      expect(daftar.whereType<PengingatJadwal>().map((p) => p.mulai.day), [30]);
    });

    test('tenggat: H-1 dan H-3 jam, hanya yang belum dikumpulkan', () {
      final t1 = Tugas(
        id: 't1',
        mataKuliahId: 'pweb',
        judul: 'Landing page',
        tenggat: DateTime(2026, 12, 2, 23, 59),
      );
      final t2 = Tugas(
        id: 't2',
        mataKuliahId: 'mdk',
        judul: 'Latihan',
        tenggat: DateTime(2026, 12, 1, 9),
      );
      final daftar = _susun(
        pengaturan: const PengaturanPengingat(jadwal: false),
        tugas: [t1, t2],
        terkumpul: {'t2'},
      );
      expect(daftar, everyElement(isA<PengingatTenggat>()));
      expect(daftar.map((p) => p.waktu), [
        DateTime(2026, 12, 1, 23, 59),
        DateTime(2026, 12, 2, 20, 59),
      ]);
      expect(daftar.first.judul, 'Tenggat 1 hari lagi: Landing page');
      expect(daftar.last.judul, 'Tenggat 3 jam lagi: Landing page');
      expect(daftar.first.isi, 'Pemrograman Web • belum dikumpulkan');
    });

    test('admin tidak mendapat pengingat tenggat', () {
      final daftar = _susun(
        tugas: [
          Tugas(
            id: 't1',
            mataKuliahId: 'pweb',
            judul: 'X',
            tenggat: DateTime(2026, 12, 2),
          ),
        ],
        ingatkanTenggat: false,
      );
      expect(daftar.whereType<PengingatTenggat>(), isEmpty);
    });

    test('pengaturan mati dan batas jumlah', () {
      expect(
        _susun(
          pengaturan: const PengaturanPengingat(jadwal: false, tenggat: false),
        ),
        isEmpty,
      );
      expect(_susun(maks: 1), hasLength(1));
    });

    test('ID notifikasi tetap dan berbeda tiap pengingat', () {
      final a = _susun();
      final b = _susun();
      expect(a.map((p) => p.id), b.map((p) => p.id));
      expect(a.map((p) => p.id).toSet(), hasLength(a.length));
      expect(a.every((p) => p.id >= 0 && p.id <= 0x7FFFFFFF), isTrue);
    });
  });

  testWidgets('login menjadwalkan pengingat; keluar membatalkannya', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final palsu = _PenjadwalPalsu();
    final layanan = PengingatService(palsu);
    final backend = DemoBackend();
    await tester.pumpWidget(
      ClassMateApp(backend: backend, fontInter: false, pengingat: layanan),
    );
    await tester.pump();
    await tester.tap(find.text('Masuk sebagai Anggota'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(palsu.dijadwalkan, isNotEmpty);
    expect(palsu.izinDiminta, 1);
    final terakhir = palsu.dijadwalkan.last;
    expect(terakhir, isNotEmpty);
    expect(terakhir.every((p) => p.waktu.isAfter(DateTime.now())), isTrue);
    // Anggota juga diingatkan tenggat tugas yang belum dikumpulkan.
    expect(terakhir.whereType<PengingatTenggat>(), isNotEmpty);

    await tester.runAsync(() => backend.auth.keluar());
    // Layar beranda memudar keluar (AnimatedSwitcher) sebelum dibuang.
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(palsu.dibatalkan, greaterThanOrEqualTo(1));
  });
}
