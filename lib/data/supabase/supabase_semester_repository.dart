import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors.dart';
import '../../models/semester.dart';
import '../../repositories/semester_repository.dart';
import 'pemetaan.dart';

Semester semesterDari(Map<String, dynamic> r) => Semester(
  id: '${r['id']}',
  ganjil: r['jenis'] != 'genap',
  tahunAwal: (r['tahun_awal'] as num?)?.toInt() ?? DateTime.now().year,
  mulai: r['mulai'] == null ? null : DateTime.parse('${r['mulai']}'),
  selesai: r['selesai'] == null ? null : DateTime.parse('${r['selesai']}'),
  aktif: r['aktif'] == true,
);

/// Tabel `semester` (RLS: dibaca anggota kelas, diubah admin) dan fungsi
/// `aktifkan_semester()`.
class SupabaseSemesterRepository implements SemesterRepository {
  SupabaseSemesterRepository(this._db);

  final SupabaseClient _db;

  @override
  Stream<List<Semester>> daftar() => _db
      .from('semester')
      .stream(primaryKey: ['id'])
      .map(
        (baris) => baris.map(semesterDari).toList()..sort(Semester.terbaruDulu),
      );

  @override
  Future<void> simpan(Semester s) async {
    final data = {
      'jenis': s.ganjil ? 'ganjil' : 'genap',
      'tahun_awal': s.tahunAwal,
      'mulai': s.mulai == null ? null : tanggalIso(s.mulai!),
      'selesai': s.selesai == null ? null : tanggalIso(s.selesai!),
    };
    try {
      if (s.id.isEmpty) {
        // Semester pertama kelas langsung aktif.
        final ada = await _db.from('semester').select('id').limit(1);
        final baru = await _db
            .from('semester')
            .insert(data)
            .select('id')
            .single();
        if (ada.isEmpty) await aktifkan('${baru['id']}');
      } else {
        await _db.from('semester').update(data).eq('id', keId(s.id));
      }
    } on PostgrestException catch (e) {
      throw switch (e.code) {
        '23505' => ClassMateException('Semester ${s.nama} sudah ada.'),
        '23514' => const ClassMateException(
          'Tanggal selesai harus setelah tanggal mulai.',
        ),
        _ => pesanGagal(e, 'Gagal menyimpan semester'),
      };
    } catch (e) {
      throw pesanGagal(e, 'Gagal menyimpan semester');
    }
  }

  @override
  Future<void> hapus(String id) async {
    try {
      final s = await _db
          .from('semester')
          .select('aktif')
          .eq('id', keId(id))
          .maybeSingle();
      if (s?['aktif'] == true) {
        throw const ClassMateException(
          'Semester aktif tidak bisa dihapus. Aktifkan semester lain dulu.',
        );
      }
      await _db.from('semester').delete().eq('id', keId(id));
    } on ClassMateException {
      rethrow;
    } catch (e) {
      throw pesanGagal(e, 'Gagal menghapus semester');
    }
  }

  @override
  Future<void> aktifkan(String id) async {
    try {
      await _db.rpc('aktifkan_semester', params: {'p_id': keId(id)});
    } catch (e) {
      throw pesanGagal(e, 'Gagal mengganti semester aktif');
    }
  }
}
