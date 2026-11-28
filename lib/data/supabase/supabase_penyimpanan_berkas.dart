import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/errors.dart';
import '../../models/pengguna.dart';
import '../../models/tugas.dart';
import '../../repositories/penyimpanan_berkas.dart';
import 'pemetaan.dart';

/// Berkas tugas di bucket privat `tugas` (lihat migrasi berkas_tugas).
class SupabasePenyimpananBerkas implements PenyimpananBerkas {
  SupabasePenyimpananBerkas(this._db, this._pengguna);

  final SupabaseClient _db;
  final Pengguna _pengguna;

  StorageFileApi get _bucket => _db.storage.from('tugas');

  @override
  Future<BerkasTerunggah> unggah({
    required Tugas tugas,
    required String namaFile,
    required Uint8List isi,
  }) async {
    final galat = PenyimpananBerkas.periksa(namaFile, isi.length);
    if (galat != null) throw ClassMateException(galat);
    if (tugas.sudahLewatTenggat()) {
      throw const ClassMateException('Tenggat tugas ini sudah lewat.');
    }
    final waktu = DateTime.now().millisecondsSinceEpoch;
    final jalur =
        '${keId(tugas.id)}/${keId(_pengguna.uid)}/'
        '${waktu}_${PenyimpananBerkas.namaAman(namaFile)}';
    try {
      await _bucket.uploadBinary(
        jalur,
        isi,
        fileOptions: FileOptions(
          contentType: PenyimpananBerkas
              .jenisBerkas[PenyimpananBerkas.ekstensi(namaFile)],
        ),
      );
    } on StorageException catch (e) {
      throw ClassMateException(_pesan(e, 'Gagal mengunggah berkas'));
    } catch (e) {
      throw ClassMateException('Gagal mengunggah berkas: $e');
    }
    return BerkasTerunggah(
      fileId: jalur,
      url: '',
      nama: namaFile,
      ukuran: isi.length,
    );
  }

  @override
  Future<Uri?> tautan(String fileId, {String? namaFile}) async {
    try {
      final url = await _bucket.createSignedUrl(
        fileId,
        60 * 60,
        download: namaFile == null ? null : DownloadBehavior.named(namaFile),
      );
      return Uri.parse(url);
    } on StorageException catch (e) {
      throw ClassMateException(_pesan(e, 'Gagal membuka berkas'));
    }
  }

  @override
  Future<Uint8List> unduh(String fileId) async {
    try {
      return await _bucket.download(fileId);
    } on StorageException catch (e) {
      throw ClassMateException(_pesan(e, 'Gagal mengunduh berkas'));
    }
  }

  @override
  Future<void> hapus(String fileId) async {
    try {
      await _bucket.remove([fileId]);
    } on StorageException catch (e) {
      throw ClassMateException(_pesan(e, 'Gagal menghapus berkas'));
    }
  }

  static String _pesan(StorageException e, String awalan) {
    final kode = '${e.statusCode}';
    final m = e.message.toLowerCase();
    if (m.contains('bucket not found')) {
      return '$awalan: penyimpanan tugas belum disiapkan. Minta admin '
          'menjalankan migrasi Supabase terbaru.';
    }
    if (kode == '413' || m.contains('exceeded the maximum')) {
      return 'Ukuran berkas maksimal 10 MB.';
    }
    if (m.contains('mime type') || kode == '415') {
      return 'Jenis berkas ini tidak diterima.';
    }
    if (kode == '403' || m.contains('row-level security')) {
      return '$awalan: tidak diizinkan. Tenggat mungkin sudah lewat.';
    }
    if (m.contains('not found') || kode == '404') {
      return '$awalan: berkas tidak ditemukan.';
    }
    return '$awalan: ${e.message}';
  }
}
