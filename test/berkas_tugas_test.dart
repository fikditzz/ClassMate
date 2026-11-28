import 'dart:typed_data';

import 'package:classmate/data/demo/demo_backend.dart';
import 'package:classmate/models/pengguna.dart';
import 'package:classmate/models/tugas.dart';
import 'package:classmate/repositories/penyimpanan_berkas.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PenyimpananBerkas', () {
    test('jenis dan ukuran berkas diperiksa', () {
      expect(PenyimpananBerkas.periksa('laporan.PDF', 1000), isNull);
      expect(PenyimpananBerkas.periksa('tugas.docx', 1000), isNull);
      expect(PenyimpananBerkas.periksa('virus.exe', 1000), contains('Jenis'));
      expect(
        PenyimpananBerkas.periksa('tanpa_ekstensi', 10),
        contains('Jenis'),
      );
      expect(PenyimpananBerkas.periksa('kosong.pdf', 0), 'Berkas kosong.');
      expect(
        PenyimpananBerkas.periksa(
          'besar.zip',
          PenyimpananBerkas.batasUkuranByte + 1,
        ),
        contains('10 MB'),
      );
    });

    test('nama berkas aman untuk jalur penyimpanan', () {
      expect(
        PenyimpananBerkas.namaAman('Tugas Akhir (revisi) #2.PDF'),
        'Tugas_Akhir_revisi_2.pdf',
      );
      expect(PenyimpananBerkas.namaAman('../../rahasia.txt'), 'rahasia.txt');
      expect(PenyimpananBerkas.namaAman('???.zip'), 'berkas.zip');
      expect(PenyimpananBerkas.namaAman('${'a' * 100}.pdf').length, 64);
    });
  });

  test('demo: unggah, catat, buka, lalu ganti berkas', () async {
    final backend = DemoBackend();
    final repo = backend.buatRepositori(
      Pengguna.dariData(
        uid: 'demo-anggota',
        email: 'mahasiswa@kelas.demo',
        data: {'peran': 'mahasiswa'},
      ),
    );
    final tugas = (await repo.tugas.daftarTugas().first).first;
    final isi = Uint8List.fromList(List.filled(2048, 7));

    final hasil = await repo.berkas.unggah(
      tugas: tugas,
      namaFile: 'jawaban.pdf',
      isi: isi,
    );
    await repo.tugas.catatPengumpulan(tugas, hasil);
    final saya = await repo.tugas.pengumpulanSaya().first;
    expect(saya[tugas.id]?.namaFile, 'jawaban.pdf');
    expect(saya[tugas.id]?.ukuran, 2048);
    expect(await repo.berkas.tautan(hasil.fileId), isNull);
    expect(await repo.berkas.unduh(hasil.fileId), isi);

    await repo.berkas.hapus(hasil.fileId);
    await expectLater(
      repo.berkas.unduh(hasil.fileId),
      throwsA(isA<Exception>()),
    );
  });

  test('demo: unggah ditolak setelah tenggat dan untuk jenis asing', () async {
    final repo = DemoBackend().buatRepositori(
      Pengguna.dariData(
        uid: 'demo-anggota',
        email: 'mahasiswa@kelas.demo',
        data: {'peran': 'mahasiswa'},
      ),
    );
    final lewat = Tugas(
      id: 't-lewat',
      mataKuliahId: 'pweb',
      judul: 'Lewat',
      deskripsi: '',
      tenggat: DateTime.now().subtract(const Duration(hours: 1)),
    );
    await expectLater(
      repo.berkas.unggah(
        tugas: lewat,
        namaFile: 'a.pdf',
        isi: Uint8List.fromList([1]),
      ),
      throwsA(isA<Exception>()),
    );
    final aktif = (await repo.tugas.daftarTugas().first).first;
    await expectLater(
      repo.berkas.unggah(
        tugas: aktif,
        namaFile: 'program.exe',
        isi: Uint8List.fromList([1]),
      ),
      throwsA(isA<Exception>()),
    );
  });
}
