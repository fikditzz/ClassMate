import '../models/jadwal.dart';
import '../models/kehadiran.dart';
import '../models/mata_kuliah.dart';
import '../models/pengumpulan.dart';
import '../models/perubahan_jadwal.dart';
import '../models/rekap_kehadiran.dart';
import '../models/sesi_absensi.dart';
import '../models/tugas.dart';
import '../repositories/absensi_repository.dart';
import '../repositories/jadwal_repository.dart';
import '../repositories/penyimpanan_berkas.dart';
import '../repositories/tugas_repository.dart';
import 'backend.dart';

/// Menyaring absensi, tugas, dan jadwal ke mata kuliah satu semester.
/// [boleh] dibaca setiap kali data datang, jadi mata kuliah yang baru
/// ditambahkan langsung ikut tanpa membuat ulang repository.
///
/// Daftar mata kuliah disaring lewat [bolehMk] (dari semester mata kuliahnya)
/// agar mata kuliah baru langsung tampil tanpa menunggu [boleh] diperbarui.
RepositoriPengguna saringSemester(
  RepositoriPengguna r,
  bool Function(String mataKuliahId) boleh,
  bool Function(MataKuliah mataKuliah) bolehMk,
) => r.salin(
  absensi: _AbsensiSaring(r.absensi, boleh),
  tugas: _TugasSaring(r.tugas, boleh),
  jadwal: _JadwalSaring(r.jadwal, boleh, bolehMk),
);

class _AbsensiSaring implements AbsensiRepository {
  _AbsensiSaring(this._a, this._boleh);

  final AbsensiRepository _a;
  final bool Function(String) _boleh;

  @override
  Stream<List<SesiAbsensi>> sesiAktif() => _a.sesiAktif().map(
    (l) => l.where((s) => _boleh(s.mataKuliahId)).toList(),
  );

  @override
  Stream<Set<String>> sesiYangSudahDihadiri() => _a.sesiYangSudahDihadiri();

  @override
  Future<void> hadir(String sesiId, String token) => _a.hadir(sesiId, token);

  @override
  Future<RekapKehadiran> rekapKehadiranSaya() async {
    final r = await _a.rekapKehadiranSaya();
    return RekapKehadiran(
      r.perMataKuliah.where((m) => _boleh(m.mataKuliahId)).toList(),
    );
  }

  @override
  Future<String> buatSesi({
    required String mataKuliahId,
    required DateTime mulai,
    required DateTime berakhir,
  }) =>
      _a.buatSesi(mataKuliahId: mataKuliahId, mulai: mulai, berakhir: berakhir);

  @override
  Future<String> tokenSesi(String sesiId) => _a.tokenSesi(sesiId);

  @override
  Future<void> tutupSesi(String sesiId) => _a.tutupSesi(sesiId);

  @override
  Stream<List<Kehadiran>> rekapSesi(String sesiId) => _a.rekapSesi(sesiId);
}

class _TugasSaring implements TugasRepository {
  _TugasSaring(this._t, this._boleh);

  final TugasRepository _t;
  final bool Function(String) _boleh;

  @override
  Stream<List<Tugas>> daftarTugas() => _t.daftarTugas().map(
    (l) => l.where((t) => _boleh(t.mataKuliahId)).toList(),
  );

  @override
  Stream<Map<String, Pengumpulan>> pengumpulanSaya() => _t.pengumpulanSaya();

  @override
  Future<void> catatPengumpulan(Tugas tugas, BerkasTerunggah berkas) =>
      _t.catatPengumpulan(tugas, berkas);

  @override
  Future<void> buatTugas(Tugas tugas) => _t.buatTugas(tugas);

  @override
  Future<void> ubahTugas(Tugas tugas) => _t.ubahTugas(tugas);

  @override
  Future<void> hapusTugas(String id) => _t.hapusTugas(id);

  @override
  Stream<List<Pengumpulan>> pengumpulanTugas(String tugasId) =>
      _t.pengumpulanTugas(tugasId);
}

class _JadwalSaring implements JadwalRepository {
  _JadwalSaring(this._j, this._boleh, this._bolehMk);

  final JadwalRepository _j;
  final bool Function(String) _boleh;
  final bool Function(MataKuliah) _bolehMk;

  @override
  Stream<List<Jadwal>> semuaJadwal() => _j.semuaJadwal().map(
    (l) => l.where((j) => _boleh(j.mataKuliahId)).toList(),
  );

  @override
  Stream<List<MataKuliah>> mataKuliah() =>
      _j.mataKuliah().map((l) => l.where(_bolehMk).toList());

  @override
  Stream<List<PerubahanJadwal>> perubahanJadwal() => _j.perubahanJadwal().map(
    (l) => l.where((p) => _boleh(p.mataKuliahId)).toList(),
  );

  /// Bentrok hanya diperiksa dengan jadwal di semester yang sama.
  @override
  Future<List<Jadwal>> cariBentrok(Jadwal jadwal) async =>
      (await _j.cariBentrok(jadwal))
          .where((j) => _boleh(j.mataKuliahId))
          .toList();

  @override
  Future<void> simpan(Jadwal jadwal) => _j.simpan(jadwal);

  @override
  Future<void> hapus(String id) => _j.hapus(id);

  @override
  Future<void> simpanMataKuliah(MataKuliah mataKuliah) =>
      _j.simpanMataKuliah(mataKuliah);

  @override
  Future<void> hapusMataKuliah(String id) => _j.hapusMataKuliah(id);

  @override
  Future<void> simpanPerubahan(PerubahanJadwal perubahan) =>
      _j.simpanPerubahan(perubahan);

  @override
  Future<void> hapusPerubahan(String id) => _j.hapusPerubahan(id);
}
