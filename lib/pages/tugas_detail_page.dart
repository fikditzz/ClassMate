import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/app_scope.dart';
import '../core/errors.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../models/pengumpulan.dart';
import '../models/tugas.dart';
import '../repositories/penyimpanan_berkas.dart';
import '../widgets/animasi.dart';
import '../widgets/animasi_lanjut.dart';
import '../widgets/berkas_tugas.dart';
import '../widgets/umum.dart';
import 'tugas_page.dart';

/// Membuka halaman detail tugas di atas tab yang sedang aktif.
///
/// [tagJudul] mengaktifkan animasi judul yang terbang dari kartu asal; isi
/// hanya bila kartu asal memakai JudulHero dengan tag yang sama.
void bukaDetailTugas(BuildContext context, Tugas tugas, {Object? tagJudul}) {
  final scope = AppScope.baca(context);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          scope.bungkus(TugasDetailPage(tugas: tugas, tagJudul: tagJudul)),
    ),
  );
}

class TugasDetailPage extends StatefulWidget {
  const TugasDetailPage({super.key, required this.tugas, this.tagJudul});

  final Tugas tugas;
  final Object? tagJudul;

  @override
  State<TugasDetailPage> createState() => _TugasDetailPageState();
}

class _TugasDetailPageState extends State<TugasDetailPage> {
  late Stream<Map<String, Pengumpulan>> _milikSaya;
  late Stream<List<Pengumpulan>> _semua;

  @override
  void initState() {
    super.initState();
    final scope = AppScope.baca(context);
    _milikSaya = scope.tugas.pengumpulanSaya();
    _semua = scope.tugas.pengumpulanTugas(widget.tugas.id);
  }

  Future<void> _hapus(BuildContext context) async {
    final scope = AppScope.baca(context);
    final ya = await konfirmasi(
      context,
      ikon: Icons.delete_outline,
      judul: 'Hapus tugas ini?',
      pesan:
          '"${widget.tugas.judul}" dan semua pengumpulannya terhapus. '
          'Tindakan ini tidak bisa dibatalkan.',
      tombolYa: 'Hapus Tugas',
      bahaya: true,
    );
    if (!ya || !context.mounted) return;
    try {
      await scope.tugas.hapusTugas(widget.tugas.id);
      if (context.mounted) {
        Navigator.pop(context);
        tampilkanPesan(context, 'Tugas dihapus.');
      }
    } catch (e) {
      if (context.mounted) {
        tampilkanPesan(context, 'Gagal menghapus tugas: $e', gagal: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final tugas = widget.tugas;
    final t = Theme.of(context).textTheme;
    final lewat = tugas.sudahLewatTenggat();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Tugas'),
        actions: [
          if (scope.pengguna.isAdmin) ...[
            IconButton(
              tooltip: 'Ubah tugas',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () async {
                final tersimpan = await bukaFormTugas(context, awal: tugas);
                // Daftar tugas memuat versi terbaru; detail lama ditutup.
                if (tersimpan == true && context.mounted) {
                  Navigator.pop(context);
                }
              },
            ),
            IconButton(
              tooltip: 'Hapus tugas',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _hapus(context),
            ),
          ],
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          for (final (i, w) in <Widget>[
            Kartu(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.school_outlined,
                        size: 16,
                        color: Warna.primer,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          scope.namaMataKuliah(tugas.mataKuliahId),
                          style: t.labelLarge?.copyWith(color: Warna.primer),
                        ),
                      ),
                      lewat
                          ? const ChipStatus(
                              'Ditutup',
                              jenis: JenisStatus.bahaya,
                            )
                          : ChipStatus(
                              'Sisa ${formatDurasi(tugas.tenggat.difference(DateTime.now()))}',
                              jenis: JenisStatus.info,
                            ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (widget.tagJudul case final tag?)
                    JudulHero(
                      tag: tag,
                      teks: tugas.judul,
                      style: t.headlineMedium,
                    )
                  else
                    Text(tugas.judul, style: t.headlineMedium),
                  const SizedBox(height: 16),
                  KotakInfo(
                    ikon: Icons.event_outlined,
                    jenis: lewat ? JenisStatus.bahaya : JenisStatus.info,
                    judul: 'TENGGAT PENGUMPULAN',
                    teks:
                        '${formatTanggalPanjang(tugas.tenggat)}, '
                        '${formatJam(tugas.tenggat)}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Kartu(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.description_outlined,
                        color: Warna.primer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Instruksi Pengerjaan',
                          style: t.titleMedium,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    tugas.deskripsi.isEmpty
                        ? 'Tidak ada instruksi tambahan.'
                        : tugas.deskripsi,
                    style: t.bodyLarge,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (scope.pengguna.isAdmin)
              _RekapPengumpulan(stream: _semua)
            else
              StreamBuilder<Map<String, Pengumpulan>>(
                stream: _milikSaya,
                builder: (context, snap) => _UnggahTugas(
                  tugas: tugas,
                  pengumpulan: snap.data?[tugas.id],
                ),
              ),
          ].indexed)
            Muncul(urutan: i, child: w),
        ],
      ),
    );
  }
}

class _UnggahTugas extends StatefulWidget {
  const _UnggahTugas({required this.tugas, this.pengumpulan});

  final Tugas tugas;
  final Pengumpulan? pengumpulan;

  @override
  State<_UnggahTugas> createState() => _UnggahTugasState();
}

class _UnggahTugasState extends State<_UnggahTugas> {
  /// Nama berkas yang sedang diunggah; null bila tidak sedang mengunggah.
  String? _mengunggah;

  Future<void> _pilihDanUnggah() async {
    final scope = AppScope.baca(context);
    final lama = widget.pengumpulan;
    if (lama != null) {
      final ganti = await konfirmasi(
        context,
        ikon: Icons.swap_horiz,
        judul: 'Ganti berkas?',
        pesan:
            '"${lama.namaFile}" akan diganti dengan berkas baru. Waktu '
            'pengumpulan ikut diperbarui.',
        tombolYa: 'Pilih Berkas Baru',
      );
      if (!ganti || !mounted) return;
    }
    final PlatformFile? f;
    try {
      f = await FilePicker.pickFile(dialogTitle: 'Pilih berkas tugas');
    } catch (e) {
      if (mounted) {
        tampilkanPesan(context, 'Pemilih berkas gagal dibuka: $e', gagal: true);
      }
      return;
    }
    if (f == null || !mounted) return;
    final ukuran = await f.length() ?? 0;
    final galat = PenyimpananBerkas.periksa(f.name, ukuran);
    if (galat != null) {
      if (mounted) tampilkanPesan(context, galat, gagal: true);
      return;
    }
    setState(() => _mengunggah = f!.name);
    try {
      final isi = await f.readAsBytes();
      final hasil = await scope.berkas.unggah(
        tugas: widget.tugas,
        namaFile: f.name,
        isi: isi,
      );
      try {
        await scope.tugas.catatPengumpulan(widget.tugas, hasil);
      } catch (_) {
        // Pencatatan gagal: jangan tinggalkan berkas yatim di penyimpanan.
        await scope.berkas.hapus(hasil.fileId).catchError((Object _) {});
        rethrow;
      }
      if (lama != null &&
          lama.driveFileId.isNotEmpty &&
          lama.driveFileId != hasil.fileId &&
          lama.driveUrl.isEmpty) {
        await scope.berkas.hapus(lama.driveFileId).catchError((Object _) {});
      }
      if (mounted) {
        tampilkanPesan(
          context,
          lama == null ? 'Tugas terkumpul.' : 'Berkas tugas diganti.',
        );
      }
    } on ClassMateException catch (e) {
      if (mounted) tampilkanPesan(context, e.pesan, gagal: true);
    } catch (e) {
      if (mounted) {
        tampilkanPesan(context, 'Gagal mengunggah: $e', gagal: true);
      }
    } finally {
      if (mounted) setState(() => _mengunggah = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final lewat = widget.tugas.sudahLewatTenggat();
    final p = widget.pengumpulan;
    final sibuk = _mengunggah != null;
    final batasMb = PenyimpananBerkas.batasUkuranByte ~/ (1024 * 1024);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Kartu(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Unggah Hasil Tugas', style: t.titleMedium),
                  ),
                  // Saat tenggat lewat, status "ditutup" sudah dijelaskan oleh
                  // chip di kartu atas dan kotak info di bawah.
                  if (p != null)
                    const ChipStatus(
                      'Sudah dikumpulkan',
                      jenis: JenisStatus.sukses,
                      ikon: Icons.check_circle_outline,
                    )
                  else if (!lewat)
                    const ChipStatus(
                      'Belum terkumpul',
                      jenis: JenisStatus.peringatan,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              AnimatedSwitcher(
                duration: Gerak.sedang,
                child: sibuk
                    ? _KartuMengunggah(
                        key: const ValueKey('unggah'),
                        nama: _mengunggah!,
                      )
                    : p != null
                    ? _KartuBerkas(key: ValueKey(p.driveFileId), pengumpulan: p)
                    : lewat
                    ? const KotakInfo(
                        key: ValueKey('tutup'),
                        jenis: JenisStatus.bahaya,
                        ikon: Icons.lock_outline,
                        judul: 'Pengumpulan ditutup',
                        teks:
                            'Tenggat sudah lewat. Hubungi admin kelas bila '
                            'perlu perpanjangan.',
                      )
                    : InkWell(
                        key: const ValueKey('pilih'),
                        borderRadius: BorderRadius.circular(16),
                        onTap: _pilihDanUnggah,
                        child: KotakPutusPutus(
                          child: Column(
                            children: [
                              const IkonKotak(
                                Icons.cloud_upload_outlined,
                                ukuran: 56,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'Pilih berkas untuk diunggah',
                                style: t.titleSmall,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'Hanya kamu, admin kelas, dan dosen yang bisa '
                                'membukanya.',
                                style: t.bodySmall,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                alignment: WrapAlignment.center,
                                children: [
                                  const ChipStatus(
                                    'PDF',
                                    jenis: JenisStatus.info,
                                  ),
                                  const ChipStatus(
                                    'ZIP/RAR',
                                    jenis: JenisStatus.info,
                                  ),
                                  const ChipStatus(
                                    'Office',
                                    jenis: JenisStatus.info,
                                  ),
                                  ChipStatus(
                                    'Maks. $batasMb MB',
                                    jenis: JenisStatus.netral,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (!lewat)
          FilledButton.icon(
            onPressed: sibuk ? null : _pilihDanUnggah,
            icon: Icon(p == null ? Icons.folder_open : Icons.swap_horiz),
            label: Text(
              sibuk
                  ? 'Mengunggah…'
                  : p == null
                  ? 'Pilih Berkas Tugas'
                  : 'Ganti Berkas',
            ),
          ),
      ],
    );
  }
}

class _KartuMengunggah extends StatelessWidget {
  const _KartuMengunggah({super.key, required this.nama});

  final String nama;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Warna.primerMuda,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IkonKotak(ikonBerkas(nama)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      nama,
                      style: t.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text('Mengunggah…', style: t.bodySmall),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: const LinearProgressIndicator(minHeight: 4),
          ),
        ],
      ),
    );
  }
}

class _KartuBerkas extends StatelessWidget {
  const _KartuBerkas({super.key, required this.pengumpulan});

  final Pengumpulan pengumpulan;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final p = pengumpulan;
    return Material(
      color: Warna.suksesMuda,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => bukaBerkasTugas(context, p),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
          child: Row(
            children: [
              IkonKotak(ikonBerkas(p.namaFile), jenis: JenisStatus.sukses),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.namaFile,
                      style: t.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      '${formatUkuran(p.ukuran)} • ${formatTenggat(p.waktuUpload)}',
                      style: t.bodySmall,
                    ),
                  ],
                ),
              ),
              TombolBukaBerkas(pengumpulan: p),
            ],
          ),
        ),
      ),
    );
  }
}

class _RekapPengumpulan extends StatelessWidget {
  const _RekapPengumpulan({required this.stream});

  final Stream<List<Pengumpulan>> stream;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return StreamBuilder<List<Pengumpulan>>(
      stream: stream,
      builder: (context, snap) {
        if (!snap.hasData) return const KartuKerangka();
        final daftar = [...snap.data!]
          ..sort((a, b) => b.waktuUpload.compareTo(a.waktuUpload));
        return Kartu(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text('Rekap Pengumpulan', style: t.titleMedium),
                    ),
                    ChipStatus(
                      '${daftar.length} terkumpul',
                      jenis: daftar.isEmpty
                          ? JenisStatus.netral
                          : JenisStatus.sukses,
                    ),
                  ],
                ),
              ),
              if (daftar.isEmpty)
                const KeadaanKosong(
                  ikon: Icons.inbox_outlined,
                  judul: 'Belum ada yang mengumpulkan',
                  pesan: 'Pengumpulan anggota akan muncul di sini secara langsung.',
                  ringkas: true,
                )
              else
                for (final (i, p) in daftar.indexed) ...[
                  if (i > 0) const Divider(indent: 72),
                  ListTile(
                    contentPadding: const EdgeInsets.fromLTRB(16, 4, 8, 4),
                    onTap: () => bukaBerkasTugas(context, p),
                    leading: AvatarInisial(p.email),
                    title: Text(
                      p.email,
                      style: t.titleSmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${p.namaFile}\n'
                      '${formatUkuran(p.ukuran)} • '
                      '${formatTenggat(p.waktuUpload)}',
                      style: t.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    isThreeLine: true,
                    trailing: TombolBukaBerkas(pengumpulan: p),
                  ),
                ],
            ],
          ),
        );
      },
    );
  }
}
