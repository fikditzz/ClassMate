import '../models/semester.dart';

/// Semester kelas. Semua anggota membaca; hanya admin kelas yang mengubah.
abstract class SemesterRepository {
  /// Semua semester kelas, terbaru lebih dulu.
  Stream<List<Semester>> daftar();

  /// Menambah (id kosong) atau mengubah semester.
  Future<void> simpan(Semester semester);

  /// Menghapus semester. Mata kuliahnya tetap ada tanpa semester.
  Future<void> hapus(String id);

  /// Menjadikan semester ini satu-satunya yang aktif.
  Future<void> aktifkan(String id);
}
