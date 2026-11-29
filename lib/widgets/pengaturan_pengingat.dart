import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../core/app_scope.dart';
import '../core/theme.dart';
import '../models/pengingat.dart';
import '../services/pengingat_service.dart';
import 'umum.dart';

final _waktu = DateFormat('EEE, d MMM • HH:mm', 'id_ID');

/// Pengaturan pengingat di halaman Profil: jadwal kuliah (berapa menit
/// sebelumnya), tenggat tugas, izin notifikasi, dan pengingat terdekat.
class KartuPengaturanPengingat extends StatefulWidget {
  const KartuPengaturanPengingat({super.key});

  @override
  State<KartuPengaturanPengingat> createState() =>
      _KartuPengaturanPengingatState();
}

class _KartuPengaturanPengingatState extends State<KartuPengaturanPengingat>
    with WidgetsBindingObserver {
  bool? _izin;

  PengingatService get _layanan => AppScope.baca(context).pengingat;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _cekIzin();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Izin bisa diubah lewat Pengaturan HP; periksa lagi saat kembali.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _cekIzin();
  }

  Future<void> _cekIzin() async {
    final izin = await _layanan.izinDiberikan();
    if (mounted) setState(() => _izin = izin);
  }

  Future<void> _mintaIzin() async {
    final ok = await _layanan.mintaIzin();
    if (!mounted) return;
    setState(() => _izin = ok);
    if (!ok) {
      tampilkanPesan(
        context,
        'Izin ditolak. Aktifkan notifikasi ClassMate di Pengaturan HP.',
        gagal: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final scope = AppScope.of(context);
    final layanan = scope.pengingat;
    final pengelola = scope.pengguna.isAdmin;
    return ValueListenableBuilder<PengaturanPengingat>(
      valueListenable: layanan.pengaturan,
      builder: (context, p, _) => Kartu(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_izin == false)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: KotakInfo(
                  jenis: JenisStatus.peringatan,
                  ikon: Icons.notifications_off_outlined,
                  teks: 'Notifikasi ClassMate belum diizinkan di HP ini.',
                  trailing: TextButton(
                    onPressed: _mintaIzin,
                    child: const Text('Izinkan'),
                  ),
                ),
              ),
            SwitchListTile(
              contentPadding: const EdgeInsets.fromLTRB(16, 8, 12, 0),
              secondary: const IkonKotak(Icons.schedule_outlined),
              title: Text('Jadwal kuliah', style: t.titleSmall),
              subtitle: Text(
                p.jadwal
                    ? '${p.menitJadwal} menit sebelum kuliah dimulai'
                    : 'Mati',
                style: t.bodySmall,
              ),
              value: p.jadwal,
              onChanged: (v) => layanan.ubah(p.salin(jadwal: v)),
            ),
            if (p.jadwal)
              Padding(
                padding: const EdgeInsets.fromLTRB(72, 0, 16, 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final m in PengaturanPengingat.pilihanMenit)
                      ChoiceChip(
                        label: Text(m < 60 ? '$m mnt' : '1 jam'),
                        selected: p.menitJadwal == m,
                        onSelected: (_) =>
                            layanan.ubah(p.salin(menitJadwal: m)),
                      ),
                  ],
                ),
              ),
            if (!pengelola) ...[
              const Divider(indent: 72),
              SwitchListTile(
                contentPadding: const EdgeInsets.fromLTRB(16, 0, 12, 0),
                secondary: const IkonKotak(
                  Icons.assignment_late_outlined,
                  jenis: JenisStatus.peringatan,
                ),
                title: Text('Tenggat tugas', style: t.titleSmall),
                subtitle: Text(
                  p.tenggat
                      ? '1 hari dan 3 jam sebelum tenggat, bila belum '
                            'dikumpulkan'
                      : 'Mati',
                  style: t.bodySmall,
                ),
                value: p.tenggat,
                onChanged: (v) => layanan.ubah(p.salin(tenggat: v)),
              ),
            ],
            const Divider(indent: 16, endIndent: 16),
            ValueListenableBuilder<List<Pengingat>>(
              valueListenable: layanan.terjadwal,
              builder: (context, daftar, _) => Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
                child: Row(
                  children: [
                    const Icon(
                      Icons.notifications_active_outlined,
                      size: 18,
                      color: Warna.teksSekunder,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        daftar.isEmpty
                            ? 'Belum ada pengingat terjadwal'
                            : '${daftar.length} pengingat terjadwal • '
                                  'berikutnya ${_waktu.format(daftar.first.waktu)}',
                        style: t.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: layanan.coba,
                      child: const Text('Coba'),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
