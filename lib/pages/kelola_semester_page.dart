import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/app_scope.dart';
import '../core/errors.dart';
import '../core/theme.dart';
import '../models/semester.dart';
import '../widgets/animasi.dart';
import '../widgets/umum.dart';

final _tgl = DateFormat('d MMM y', 'id_ID');

void bukaKelolaSemester(BuildContext context) {
  final scope = AppScope.baca(context);
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => scope.bungkus(const KelolaSemesterPage()),
    ),
  );
}

String rentangSemester(Semester s) {
  if (s.mulai == null && s.selesai == null) return 'Tanggal belum diatur';
  final a = s.mulai == null ? '…' : _tgl.format(s.mulai!);
  final b = s.selesai == null ? '…' : _tgl.format(s.selesai!);
  return '$a – $b';
}

/// Admin kelas: membuat semester, menentukan semester aktif, dan membuka
/// semester lama sebagai arsip. Dosen hanya melihat dan membuka arsip.
class KelolaSemesterPage extends StatefulWidget {
  const KelolaSemesterPage({super.key});

  @override
  State<KelolaSemesterPage> createState() => _KelolaSemesterPageState();
}

class _KelolaSemesterPageState extends State<KelolaSemesterPage> {
  late final Stream<List<Semester>> _daftar = AppScope.baca(context).semester
      .daftar();

  bool get _admin => AppScope.baca(context).pengguna.bolehKelolaAkun;

  Future<void> _form(List<Semester> semua, [Semester? awal]) async {
    final scope = AppScope.baca(context);
    final saran = semua.isEmpty
        ? Semester.untukTanggal(DateTime.now())
        : semua.first.berikutnya;
    await bukaLembar<bool>(
      context,
      judul: awal == null ? 'Semester Baru' : 'Ubah Semester',
      subjudul: awal == null
          ? 'Mata kuliah baru akan masuk ke semester yang sedang dibuka.'
          : awal.nama,
      isi: (_) => _FormSemester(
        scope: scope,
        awal: awal ?? _tanggalBawaan(saran),
        baru: awal == null,
        adaSemester: semua.isNotEmpty,
      ),
    );
  }

  /// Tanggal kuliah yang lazim: ganjil pertengahan Agustus–Januari, genap
  /// pertengahan Februari–Juli.
  static Semester _tanggalBawaan(Semester s) => s.salin(
    mulai: s.ganjil
        ? DateTime(s.tahunAwal, 8, 17)
        : DateTime(s.tahunAwal + 1, 2, 16),
    selesai: s.ganjil
        ? DateTime(s.tahunAwal + 1, 1, 31)
        : DateTime(s.tahunAwal + 1, 7, 10),
  );

  Future<void> _aktifkan(Semester s) async {
    final scope = AppScope.baca(context);
    final yakin = await konfirmasi(
      context,
      ikon: Icons.event_available_outlined,
      judul: 'Aktifkan ${s.nama}?',
      pesan:
          'Semua anggota kelas akan melihat jadwal, absensi, tugas, dan rekap '
          'semester ini. Semester lain tetap tersimpan sebagai arsip.',
      tombolYa: 'Aktifkan',
    );
    if (!yakin || !mounted) return;
    try {
      await scope.semester.aktifkan(s.id);
      scope.lihatSemester?.call(null);
      if (mounted) tampilkanPesan(context, '${s.nama} sekarang aktif.');
    } on ClassMateException catch (e) {
      if (mounted) tampilkanPesan(context, e.pesan, gagal: true);
    }
  }

  Future<void> _hapus(Semester s) async {
    final scope = AppScope.baca(context);
    final yakin = await konfirmasi(
      context,
      ikon: Icons.delete_outline,
      judul: 'Hapus ${s.nama}?',
      pesan:
          'Mata kuliah di semester ini tidak ikut terhapus, tetapi tidak lagi '
          'terhubung ke semester mana pun.',
      tombolYa: 'Hapus',
      bahaya: true,
    );
    if (!yakin || !mounted) return;
    try {
      await scope.semester.hapus(s.id);
      if (mounted) tampilkanPesan(context, '${s.nama} dihapus.');
    } on ClassMateException catch (e) {
      if (mounted) tampilkanPesan(context, e.pesan, gagal: true);
    }
  }

  void _lihat(Semester s) {
    final scope = AppScope.baca(context);
    scope.lihatSemester?.call(s.aktif ? null : s.id);
    Navigator.of(context).popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return StreamBuilder<List<Semester>>(
      stream: _daftar,
      builder: (context, snap) {
        final semua = snap.data;
        return Scaffold(
          appBar: AppBar(title: const Text('Semester')),
          floatingActionButton: !_admin || semua == null
              ? null
              : FloatingActionButton.extended(
                  heroTag: null,
                  onPressed: () => _form(semua),
                  icon: const Icon(Icons.add),
                  label: const Text('Semester Baru'),
                ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              const KotakInfo(
                ikon: Icons.layers_outlined,
                teks:
                    'Mata kuliah, jadwal, absensi, tugas, dan rekap mengikuti '
                    'semester. Semester aktif tampil untuk semua anggota; '
                    'semester lain bisa dibuka sebagai arsip.',
              ),
              const SizedBox(height: 16),
              if (snap.hasError)
                KotakInfo(
                  jenis: JenisStatus.bahaya,
                  ikon: Icons.cloud_off_outlined,
                  teks: snap.error is ClassMateException
                      ? (snap.error! as ClassMateException).pesan
                      : 'Semester belum bisa dimuat. Pastikan migrasi '
                            'database terbaru sudah dijalankan.',
                )
              else if (semua == null)
                const KartuKerangka()
              else if (semua.isEmpty)
                const Kartu(
                  child: KeadaanKosong(
                    ikon: Icons.layers_outlined,
                    judul: 'Belum ada semester',
                    pesan:
                        'Buat semester pertama; semua mata kuliah yang sudah '
                        'ada tetap tampil sampai dipindahkan.',
                    ringkas: true,
                  ),
                ),
              for (final (i, s) in (semua ?? const <Semester>[]).indexed) ...[
                Muncul(
                  urutan: i,
                  child: _KartuSemester(
                    semester: s,
                    dilihat: scope.semesterDilihat?.id == s.id,
                    admin: _admin,
                    onLihat: () => _lihat(s),
                    onAktifkan: () => _aktifkan(s),
                    onUbah: () => _form(semua!, s),
                    onHapus: () => _hapus(s),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _KartuSemester extends StatelessWidget {
  const _KartuSemester({
    required this.semester,
    required this.dilihat,
    required this.admin,
    required this.onLihat,
    required this.onAktifkan,
    required this.onUbah,
    required this.onHapus,
  });

  final Semester semester;
  final bool dilihat;
  final bool admin;
  final VoidCallback onLihat;
  final VoidCallback onAktifkan;
  final VoidCallback onUbah;
  final VoidCallback onHapus;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final s = semester;
    return Kartu(
      strip: s.aktif ? Warna.sukses : null,
      onTap: onLihat,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IkonKotak(
                s.aktif ? Icons.event_available : Icons.inventory_2_outlined,
                jenis: s.aktif ? JenisStatus.sukses : JenisStatus.netral,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.nama, style: t.titleMedium),
                    const SizedBox(height: 2),
                    Text(rentangSemester(s), style: t.bodySmall),
                  ],
                ),
              ),
              if (admin)
                PopupMenuButton<String>(
                  tooltip: 'Pilihan',
                  onSelected: (v) => switch (v) {
                    'aktif' => onAktifkan(),
                    'ubah' => onUbah(),
                    'hapus' => onHapus(),
                    _ => onLihat(),
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'lihat',
                      child: Text('Buka semester ini'),
                    ),
                    if (!s.aktif)
                      const PopupMenuItem(
                        value: 'aktif',
                        child: Text('Jadikan semester aktif'),
                      ),
                    const PopupMenuItem(value: 'ubah', child: Text('Ubah')),
                    if (!s.aktif)
                      const PopupMenuItem(value: 'hapus', child: Text('Hapus')),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (s.aktif)
                const ChipStatus(
                  'Aktif',
                  jenis: JenisStatus.sukses,
                  titik: true,
                )
              else
                const ChipStatus('Arsip', jenis: JenisStatus.netral),
              if (dilihat)
                const ChipStatus(
                  'Sedang dibuka',
                  jenis: JenisStatus.info,
                  ikon: Icons.visibility_outlined,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _FormSemester extends StatefulWidget {
  const _FormSemester({
    required this.scope,
    required this.awal,
    required this.baru,
    required this.adaSemester,
  });

  final AppScope scope;
  final Semester awal;
  final bool baru;
  final bool adaSemester;

  @override
  State<_FormSemester> createState() => _FormSemesterState();
}

class _FormSemesterState extends State<_FormSemester> {
  late bool _ganjil = widget.awal.ganjil;
  late int _tahun = widget.awal.tahunAwal;
  late DateTime? _mulai = widget.awal.mulai;
  late DateTime? _selesai = widget.awal.selesai;
  late bool _aktifkan = !widget.adaSemester;
  bool _memproses = false;
  String? _galat;

  Future<void> _pilihTanggal({required bool mulai}) async {
    final awal = (mulai ? _mulai : _selesai) ?? DateTime.now();
    final hasil = await showDatePicker(
      context: context,
      initialDate: awal,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (hasil == null) return;
    setState(() => mulai ? _mulai = hasil : _selesai = hasil);
  }

  Future<void> _simpan() async {
    if (_mulai != null && _selesai != null && !_selesai!.isAfter(_mulai!)) {
      setState(() => _galat = 'Tanggal selesai harus setelah tanggal mulai.');
      return;
    }
    setState(() {
      _memproses = true;
      _galat = null;
    });
    final repo = widget.scope.semester;
    final s = widget.awal.salin(
      ganjil: _ganjil,
      tahunAwal: _tahun,
      mulai: _mulai,
      selesai: _selesai,
      hapusMulai: _mulai == null,
      hapusSelesai: _selesai == null,
    );
    try {
      await repo.simpan(s);
      if (widget.baru && _aktifkan && widget.adaSemester) {
        // Cari id semester baru lewat jenis dan tahunnya.
        final semua = await repo.daftar().first;
        final baru = semua
            .where((x) => x.ganjil == _ganjil && x.tahunAwal == _tahun)
            .firstOrNull;
        if (baru != null) {
          await repo.aktifkan(baru.id);
          widget.scope.lihatSemester?.call(null);
        }
      }
      if (mounted) Navigator.of(context).pop(true);
    } on ClassMateException catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final tahunIni = DateTime.now().year;
    final pilihanTahun = {
      for (var y = tahunIni - 4; y <= tahunIni + 2; y++) y,
      _tahun,
    }.toList()..sort();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, label: Text('Ganjil')),
            ButtonSegment(value: false, label: Text('Genap')),
          ],
          selected: {_ganjil},
          onSelectionChanged: _memproses
              ? null
              : (v) => setState(() => _ganjil = v.first),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<int>(
          initialValue: _tahun,
          decoration: const InputDecoration(
            labelText: 'Tahun akademik',
            prefixIcon: Icon(Icons.calendar_today_outlined),
          ),
          items: [
            for (final y in pilihanTahun)
              DropdownMenuItem(value: y, child: Text('$y/${y + 1}')),
          ],
          onChanged: _memproses
              ? null
              : (v) => setState(() => _tahun = v ?? _tahun),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _TombolTanggal(
                label: 'Mulai',
                nilai: _mulai,
                onTap: _memproses ? null : () => _pilihTanggal(mulai: true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _TombolTanggal(
                label: 'Selesai',
                nilai: _selesai,
                onTap: _memproses ? null : () => _pilihTanggal(mulai: false),
              ),
            ),
          ],
        ),
        if (widget.baru && widget.adaSemester) ...[
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            value: _aktifkan,
            onChanged: _memproses ? null : (v) => setState(() => _aktifkan = v),
            title: Text('Langsung jadikan aktif', style: t.titleSmall),
            subtitle: Text(
              'Semester sekarang menjadi arsip.',
              style: t.bodySmall,
            ),
          ),
        ],
        if (_galat != null) ...[
          const SizedBox(height: 12),
          KotakInfo(
            jenis: JenisStatus.bahaya,
            ikon: Icons.error_outline,
            teks: _galat!,
          ),
        ],
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _memproses ? null : _simpan,
          child: Text(_memproses ? 'Menyimpan…' : 'Simpan'),
        ),
      ],
    );
  }
}

class _TombolTanggal extends StatelessWidget {
  const _TombolTanggal({required this.label, this.nilai, this.onTap});

  final String label;
  final DateTime? nilai;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: const Icon(Icons.event_outlined),
        ),
        child: Text(
          nilai == null ? '-' : _tgl.format(nilai!),
          style: t.bodyLarge,
        ),
      ),
    );
  }
}
