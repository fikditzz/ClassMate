import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/app_scope.dart';
import '../models/jadwal.dart';
import '../models/pengingat.dart';
import '../models/pengumpulan.dart';
import '../models/perubahan_jadwal.dart';
import '../models/tugas.dart';
import '../services/pengingat_service.dart';

/// Menjadwalkan ulang pengingat setiap kali jadwal, perubahan jadwal, tugas,
/// atau pengumpulan berubah, dan saat pengaturan pengingat diganti.
/// Saat admin membuka arsip semester, pengingat semester aktif dibiarkan.
class PenyelarasPengingat extends StatefulWidget {
  const PenyelarasPengingat({super.key, required this.child});

  final Widget child;

  @override
  State<PenyelarasPengingat> createState() => _PenyelarasPengingatState();
}

class _PenyelarasPengingatState extends State<PenyelarasPengingat> {
  final _langganan = <StreamSubscription<Object?>>[];
  List<Jadwal>? _jadwal;
  List<PerubahanJadwal> _perubahan = const [];
  List<Tugas>? _tugas;
  Map<String, Pengumpulan> _kumpul = const {};

  bool _sedang = false;
  bool _ulang = false;
  PengingatService? _layanan;

  @override
  void initState() {
    super.initState();
    final scope = AppScope.baca(context);
    if (scope.melihatArsip) return;
    final layanan = _layanan = scope.pengingat;
    _langganan.addAll([
      scope.jadwal.semuaJadwal().listen((v) {
        _jadwal = v;
        _selaraskan();
      }, onError: (Object _) {}),
      scope.jadwal.perubahanJadwal().listen((v) {
        _perubahan = v;
        _selaraskan();
      }, onError: (Object _) {}),
      scope.tugas.daftarTugas().listen((v) {
        _tugas = v;
        _selaraskan();
      }, onError: (Object _) {}),
      scope.tugas.pengumpulanSaya().listen((v) {
        _kumpul = v;
        _selaraskan();
      }, onError: (Object _) {}),
    ]);
    layanan.pengaturan.addListener(_selaraskan);
    // Muat pilihan tersimpan, lalu minta izin pada pemakaian pertama.
    unawaited(
      layanan.muat().then((_) async {
        if (layanan.pengaturan.value.adaYangAktif) {
          await layanan.mintaIzinSekaliSaja();
        }
        _selaraskan();
      }),
    );
  }

  @override
  void dispose() {
    for (final l in _langganan) {
      l.cancel();
    }
    _layanan?.pengaturan.removeListener(_selaraskan);
    super.dispose();
  }

  /// Satu penjadwalan pada satu waktu; perubahan yang datang saat sedang
  /// menjadwalkan diproses sekali lagi setelahnya.
  Future<void> _selaraskan() async {
    if (!mounted || _jadwal == null || _tugas == null) return;
    if (_sedang) {
      _ulang = true;
      return;
    }
    _sedang = true;
    try {
      do {
        _ulang = false;
        if (!mounted) return;
        final scope = AppScope.baca(context);
        final daftar = susunPengingat(
          sekarang: DateTime.now(),
          pengaturan: scope.pengingat.pengaturan.value,
          jadwal: _jadwal!,
          perubahan: _perubahan,
          tugas: _tugas!,
          tugasTerkumpul: _kumpul.keys.toSet(),
          namaMataKuliah: scope.namaMataKuliah,
          // Admin dan dosen tidak mengumpulkan tugas.
          ingatkanTenggat: !scope.pengguna.isAdmin,
        );
        await scope.pengingat.jadwalkan(daftar);
      } while (_ulang && mounted);
    } finally {
      _sedang = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
