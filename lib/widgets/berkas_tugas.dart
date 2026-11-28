import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_scope.dart';
import '../core/errors.dart';
import '../models/pengumpulan.dart';
import '../repositories/penyimpanan_berkas.dart';

/// Membuka berkas pengumpulan: lewat tautan sementara di browser atau
/// aplikasi lain, atau lewat lembar bagikan bila tidak ada tautan (demo).
Future<void> bukaBerkasTugas(BuildContext context, Pengumpulan p) async {
  final berkas = AppScope.baca(context).berkas;
  final pesan = ScaffoldMessenger.of(context);
  void gagal(String teks) => pesan
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(teks)));
  try {
    // Data lama dari Google Drive menyimpan tautan langsung.
    if (p.driveUrl.isNotEmpty) {
      await _luncurkan(Uri.parse(p.driveUrl));
      return;
    }
    if (p.driveFileId.isEmpty) {
      gagal('Berkas tidak tersedia.');
      return;
    }
    final ext = PenyimpananBerkas.ekstensi(p.namaFile);
    // PDF dan gambar dibuka langsung; jenis lain diunduh dengan nama aslinya.
    final tampil = const {'pdf', 'jpg', 'jpeg', 'png', 'txt'}.contains(ext);
    final uri = await berkas.tautan(
      p.driveFileId,
      namaFile: tampil ? null : p.namaFile,
    );
    if (uri != null) {
      await _luncurkan(uri);
      return;
    }
    final isi = await berkas.unduh(p.driveFileId);
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            isi,
            name: p.namaFile,
            mimeType: PenyimpananBerkas.jenisBerkas[ext],
          ),
        ],
        fileNameOverrides: [p.namaFile],
      ),
    );
  } on ClassMateException catch (e) {
    gagal(e.pesan);
  } catch (e) {
    gagal('Berkas tidak bisa dibuka: $e');
  }
}

Future<void> _luncurkan(Uri uri) async {
  final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
  if (!ok) {
    throw const ClassMateException(
      'Tidak ada aplikasi untuk membuka berkas ini.',
    );
  }
}

/// Tombol kecil "Buka" dengan indikator saat tautan sedang disiapkan.
class TombolBukaBerkas extends StatefulWidget {
  const TombolBukaBerkas({super.key, required this.pengumpulan});

  final Pengumpulan pengumpulan;

  @override
  State<TombolBukaBerkas> createState() => _TombolBukaBerkasState();
}

class _TombolBukaBerkasState extends State<TombolBukaBerkas> {
  bool _membuka = false;

  Future<void> _buka() async {
    setState(() => _membuka = true);
    await bukaBerkasTugas(context, widget.pengumpulan);
    if (mounted) setState(() => _membuka = false);
  }

  @override
  Widget build(BuildContext context) {
    return IconButton.filledTonal(
      tooltip: 'Buka berkas',
      onPressed: _membuka ? null : _buka,
      icon: _membuka
          ? const SizedBox.square(
              dimension: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.open_in_new, size: 20),
    );
  }
}

/// Ikon sesuai jenis berkas.
IconData ikonBerkas(String namaFile) =>
    switch (PenyimpananBerkas.ekstensi(namaFile)) {
      'pdf' => Icons.picture_as_pdf_outlined,
      'zip' || 'rar' || '7z' => Icons.folder_zip_outlined,
      'jpg' || 'jpeg' || 'png' => Icons.image_outlined,
      'doc' || 'docx' || 'txt' => Icons.description_outlined,
      'ppt' || 'pptx' => Icons.slideshow_outlined,
      'xls' || 'xlsx' => Icons.grid_on_outlined,
      _ => Icons.insert_drive_file_outlined,
    };
