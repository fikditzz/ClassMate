import 'dart:typed_data';

import '../models/tugas.dart';

/// Hasil unggahan berkas tugas.
class BerkasTerunggah {
  const BerkasTerunggah({
    required this.fileId,
    required this.url,
    required this.nama,
    required this.ukuran,
  });

  /// Jalur berkas di penyimpanan (Supabase Storage: `tugas/user/nama`).
  final String fileId;

  /// Tautan tetap bila ada; kosong untuk penyimpanan privat.
  final String url;
  final String nama;
  final int ukuran;
}

/// Penyimpanan berkas tugas mahasiswa.
abstract class PenyimpananBerkas {
  /// Batas ukuran satu berkas (sama dengan batas bucket di Supabase).
  static const batasUkuranByte = 10 * 1024 * 1024;

  /// Ekstensi yang diterima beserta jenis MIME-nya.
  static const jenisBerkas = {
    'pdf': 'application/pdf',
    'zip': 'application/zip',
    'rar': 'application/vnd.rar',
    '7z': 'application/x-7z-compressed',
    'doc': 'application/msword',
    'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
    'ppt': 'application/vnd.ms-powerpoint',
    'pptx': 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
    'xls': 'application/vnd.ms-excel',
    'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    'txt': 'text/plain',
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
  };

  /// Ekstensi huruf kecil tanpa titik, atau '' bila tidak ada.
  static String ekstensi(String namaFile) {
    final i = namaFile.lastIndexOf('.');
    return i < 0 ? '' : namaFile.substring(i + 1).toLowerCase();
  }

  /// Pesan galat bila berkas tidak boleh diunggah, atau null bila boleh.
  static String? periksa(String namaFile, int ukuran) {
    if (!jenisBerkas.containsKey(ekstensi(namaFile))) {
      return 'Jenis berkas belum didukung. Gunakan PDF, ZIP/RAR, dokumen '
          'Office, TXT, atau gambar JPG/PNG.';
    }
    if (ukuran <= 0) return 'Berkas kosong.';
    if (ukuran > batasUkuranByte) {
      return 'Ukuran berkas maksimal ${batasUkuranByte ~/ (1024 * 1024)} MB.';
    }
    return null;
  }

  /// Nama berkas aman untuk jalur penyimpanan: huruf, angka, titik, minus,
  /// dan garis bawah; panjangnya dibatasi.
  static String namaAman(String namaFile) {
    final ext = ekstensi(namaFile);
    var dasar = ext.isEmpty
        ? namaFile
        : namaFile.substring(0, namaFile.length - ext.length - 1);
    dasar = dasar
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^[._]+|[._]+$'), '');
    if (dasar.isEmpty) dasar = 'berkas';
    if (dasar.length > 60) dasar = dasar.substring(0, 60);
    return ext.isEmpty ? dasar : '$dasar.$ext';
  }

  /// Mengunggah berkas tugas milik pengguna yang login.
  Future<BerkasTerunggah> unggah({
    required Tugas tugas,
    required String namaFile,
    required Uint8List isi,
  });

  /// Tautan sementara untuk membuka berkas, atau null bila penyimpanan
  /// tidak punya tautan (mode demo); gunakan [unduh].
  Future<Uri?> tautan(String fileId, {String? namaFile});

  /// Isi berkas.
  Future<Uint8List> unduh(String fileId);

  Future<void> hapus(String fileId);
}
