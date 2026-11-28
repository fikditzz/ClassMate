import 'package:classmate/app.dart';
import 'package:classmate/data/demo/demo_backend.dart';
import 'package:classmate/data/saring_semester.dart';
import 'package:classmate/models/pendaftaran.dart';
import 'package:classmate/models/pengguna.dart';
import 'package:classmate/models/semester.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

Pengguna _admin() => Pengguna.dariData(
  uid: 'demo-admin',
  email: 'ketua@kelas.demo',
  data: {'nama': 'Raka', 'peran': 'admin'},
);

const _data = DataDaftar(
  nama: 'Dewi Lestari',
  nim: '2502041099',
  email: 'Dewi@Kelas.Demo',
  password: 'rahasia123',
  kelasId: 'tekom-a-2025',
);

void main() {
  setUpAll(() => initializeDateFormatting('id_ID'));

  group('Semester', () {
    test('nama, label dokumen, dan urutan', () {
      const s = Semester(ganjil: true, tahunAwal: 2026);
      expect(s.nama, 'Ganjil 2026/2027');
      expect(s.labelDokumen, 'SEMESTER GANJIL TAHUN AKADEMIK 2026-2027');
      expect(s.berikutnya.nama, 'Genap 2026/2027');
      expect(s.berikutnya.berikutnya.nama, 'Ganjil 2027/2028');
      final urut = [
        const Semester(ganjil: true, tahunAwal: 2025),
        const Semester(ganjil: false, tahunAwal: 2026),
        const Semester(ganjil: false, tahunAwal: 2025),
      ]..sort(Semester.terbaruDulu);
      expect(urut.map((s) => s.nama), [
        'Genap 2026/2027',
        'Genap 2025/2026',
        'Ganjil 2025/2026',
      ]);
    });

    test('semester untuk tanggal', () {
      expect(
        Semester.untukTanggal(DateTime(2026, 11, 28)).nama,
        'Ganjil 2026/2027',
      );
      expect(
        Semester.untukTanggal(DateTime(2027, 1, 5)).nama,
        'Ganjil 2026/2027',
      );
      expect(
        Semester.untukTanggal(DateTime(2027, 3, 1)).nama,
        'Genap 2026/2027',
      );
    });
  });

  group('DataDaftar.periksa', () {
    test('isian lengkap lolos', () => expect(_data.periksa(), isNull));

    test('isian salah ditolak', () {
      expect(
        const DataDaftar(
          nama: 'Al',
          nim: '123',
          email: 'x',
          password: '1',
          kelasId: '',
        ).periksa(),
        'Isi nama lengkap.',
      );
      expect(
        const DataDaftar(
          nama: 'Dewi',
          nim: '25 02',
          email: 'a@b.c',
          password: 'rahasia123',
          kelasId: '1',
        ).periksa(),
        contains('NIM'),
      );
      expect(
        const DataDaftar(
          nama: 'Dewi',
          nim: '2502041099',
          email: 'a@b.c',
          password: 'pendek',
          kelasId: '1',
        ).periksa(),
        contains('Password'),
      );
    });
  });

  test('daftar demo, admin menyetujui, akun bertambah', () async {
    final backend = DemoBackend();
    expect(backend.auth.bisaDaftar, isTrue);
    expect(await backend.auth.daftar(_data), HasilDaftar.menungguAdmin);
    await expectLater(
      backend.auth.daftar(_data),
      throwsA(isA<Exception>()),
      reason: 'email yang sama tidak boleh mendaftar dua kali',
    );

    final akun = backend.buatRepositori(_admin()).akun;
    final menunggu = await akun.daftarPendaftaran();
    final dewi = menunggu.firstWhere((p) => p.nim == '2502041099');
    expect(dewi.email, 'dewi@kelas.demo');

    await akun.setujuiPendaftaran(dewi.id);
    expect(
      (await akun.daftarAkun()).map((a) => a.email),
      contains('dewi@kelas.demo'),
    );
    expect(
      (await akun.daftarPendaftaran()).where((p) => p.id == dewi.id),
      isEmpty,
    );

    final lain = (await akun.daftarPendaftaran()).first;
    await akun.tolakPendaftaran(lain.id);
    expect(
      (await akun.daftarPendaftaran())
          .firstWhere((p) => p.id == lain.id)
          .ditolak,
      isTrue,
    );
  });

  test('saringan semester menyembunyikan mata kuliah semester lain', () async {
    final repo = DemoBackend().buatRepositori(_admin());
    final semua = await repo.jadwal.mataKuliah().first;
    expect(semua.map((m) => m.id), containsAll(['pweb', 'kalkulus']));

    final ganjil = {
      for (final m in semua)
        if (m.semesterId == 'smt-2026-ganjil') m.id,
    };
    final saring = saringSemester(
      repo,
      ganjil.contains,
      (m) => m.semesterId == 'smt-2026-ganjil',
    );
    final mk = await saring.jadwal.mataKuliah().first;
    expect(mk.map((m) => m.id), isNot(contains('kalkulus')));
    expect(mk.map((m) => m.id), contains('pweb'));
    final jadwal = await saring.jadwal.semuaJadwal().first;
    expect(jadwal.every((j) => ganjil.contains(j.mataKuliahId)), isTrue);

    // Semester arsip tidak punya jadwal maupun tugas di data demo.
    final arsip = saringSemester(
      repo,
      (id) => id == 'kalkulus' || id == 'dasprog',
      (m) => m.semesterId == 'smt-2025-genap',
    );
    expect(await arsip.jadwal.semuaJadwal().first, isEmpty);
    expect(await arsip.tugas.daftarTugas().first, isEmpty);
    expect((await arsip.jadwal.mataKuliah().first).map((m) => m.nama), [
      'Kalkulus',
      'Dasar Pemrograman',
    ]);
  });

  test('semester demo: aktifkan dan tolak hapus semester aktif', () async {
    final smt = DemoBackend().buatRepositori(_admin()).semester;
    await smt.simpan(const Semester(ganjil: false, tahunAwal: 2026));
    var daftar = await smt.daftar().first;
    expect(daftar.first.nama, 'Genap 2026/2027');
    expect(daftar.where((s) => s.aktif).single.nama, 'Ganjil 2026/2027');

    await smt.aktifkan(daftar.first.id);
    daftar = await smt.daftar().first;
    expect(daftar.where((s) => s.aktif).single.nama, 'Genap 2026/2027');
    await expectLater(smt.hapus(daftar.first.id), throwsA(isA<Exception>()));
    await expectLater(
      smt.simpan(const Semester(ganjil: false, tahunAwal: 2026)),
      throwsA(isA<Exception>()),
    );
  });

  testWidgets('Admin membuka arsip semester lalu kembali', (tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ClassMateApp(backend: DemoBackend(), fontInter: false),
    );
    await tester.pump();
    await tester.tap(find.text('Masuk sebagai Admin'));
    for (var i = 0; i < 4; i++) {
      await tester.pump();
    }
    expect(find.text('Ganjil 2026/2027'), findsOneWidget);

    await tester.tap(find.text('Profil').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Semester'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Semester'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Genap 2025/2026'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Genap 2025/2026'));
    await tester.pumpAndSettle();

    expect(find.text('Arsip Genap 2025/2026'), findsWidgets);
    expect(find.text('Ke semester aktif'), findsOneWidget);
    await tester.tap(find.text('Ke semester aktif'));
    await tester.pumpAndSettle();
    expect(find.text('Ke semester aktif'), findsNothing);
    expect(find.text('Ganjil 2026/2027'), findsOneWidget);
  });
}
