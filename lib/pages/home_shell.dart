import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_scope.dart';
import '../core/theme.dart';
import '../data/backend.dart';
import '../data/saring_semester.dart';
import '../models/mata_kuliah.dart';
import '../models/pengguna.dart';
import '../models/semester.dart';
import '../services/pengingat_service.dart';
import '../widgets/layar_muat.dart';
import '../widgets/penyelaras_pengingat.dart';
import 'absensi_page.dart';
import 'dashboard_page.dart';
import 'jadwal_page.dart';
import '../widgets/animasi.dart';
import '../widgets/animasi_lanjut.dart';
import 'profil_page.dart';
import 'tugas_page.dart';

/// Kerangka utama setelah login: bottom navigation dan lima tab.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.pengguna,
    required this.backend,
    required this.pengingat,
  });

  final Pengguna pengguna;
  final BackendClassMate backend;
  final PengingatService pengingat;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late final RepositoriPengguna _repo = widget.backend.buatRepositori(
    widget.pengguna,
  );
  late final Stream<List<MataKuliah>> _mataKuliah = _repo.jadwal.mataKuliah();
  late final Stream<List<Semester>> _semester = _repo.semester.daftar();
  int _tab = 0;

  @override
  void dispose() {
    // Keluar akun: pengingat akun ini tidak boleh muncul untuk akun lain.
    widget.pengingat.batalkanSemua();
    super.dispose();
  }

  /// Semester yang dibuka admin dari arsip; null berarti semester aktif.
  String? _pilihan;

  /// Mata kuliah semester yang dilihat; dibaca filter saat data datang.
  var _idMk = <String>{};
  String? _kunciSaring;
  RepositoriPengguna? _repoSaring;

  void _lihatSemester(String? id) {
    if (id == _pilihan) return;
    setState(() {
      _pilihan = id;
      _tab = 0;
    });
  }

  /// Mata kuliah lama tanpa semester ikut semester aktif.
  static bool _milikSemester(MataKuliah m, Semester s) =>
      m.semesterId == s.id || (m.semesterId == null && s.aktif);

  /// Repository yang tersaring ke [semester]; dibuat sekali per semester.
  RepositoriPengguna _repoUntuk(Semester? semester) {
    if (semester == null) return _repo;
    if (_kunciSaring != semester.id || _repoSaring == null) {
      _kunciSaring = semester.id;
      _repoSaring = saringSemester(
        _repo,
        (id) => _idMk.contains(id),
        (m) => _milikSemester(m, semester),
      );
    }
    return _repoSaring!;
  }

  static const _halaman = [
    DashboardPage(),
    AbsensiPage(),
    TugasPage(),
    JadwalPage(),
    ProfilPage(),
  ];

  void _bukaTab(int i) {
    if (i == _tab) return;
    HapticFeedback.selectionClick();
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Semester>>(
      stream: _semester,
      builder: (context, smtSnap) {
        // Tunggu daftar semester agar halaman tidak dibangun dua kali
        // (sekali tanpa saringan, lalu dengan saringan).
        if (!smtSnap.hasData && !smtSnap.hasError) {
          return const LayarMuat(pesan: 'Memuat data kelas…');
        }
        final daftarSemester = smtSnap.data ?? const <Semester>[];
        final aktif = daftarSemester.where((s) => s.aktif).firstOrNull;
        final dilihat =
            daftarSemester.where((s) => s.id == _pilihan).firstOrNull ??
            aktif ??
            daftarSemester.firstOrNull;
        return StreamBuilder<List<MataKuliah>>(
          stream: _mataKuliah,
          builder: (context, snap) {
            // Saringan butuh daftar mata kuliah sebelum tab berlangganan
            // sesi, tugas, dan jadwal.
            if (!snap.hasData && !snap.hasError) {
              return const LayarMuat(pesan: 'Memuat data kelas…');
            }
            final semua = snap.data ?? const <MataKuliah>[];
            final mk = dilihat == null
                ? semua
                : [
                    for (final m in semua)
                      if (_milikSemester(m, dilihat)) m,
                  ];
            _idMk = {for (final m in mk) m.id};
            return _bangun(context, mk, daftarSemester, dilihat);
          },
        );
      },
    );
  }

  Widget _bangun(
    BuildContext context,
    List<MataKuliah> mataKuliah,
    List<Semester> daftarSemester,
    Semester? dilihat,
  ) {
    return AppScope(
      pengguna: widget.pengguna,
      auth: widget.backend.auth,
      repo: _repoUntuk(dilihat),
      mataKuliah: mataKuliah,
      modeDemo: widget.backend.modeDemo,
      bukaTab: _bukaTab,
      pengingat: widget.pengingat,
      daftarSemester: daftarSemester,
      semesterDilihat: dilihat,
      lihatSemester: _lihatSemester,
      child: PenyelarasPengingat(
        key: ValueKey('pengingat-${dilihat?.id}'),
        child: Scaffold(
          // IndexedStack menjaga state (dan langganan stream) tiap tab;
          // TabMemudar memberi transisi halus saat berpindah. Kunci
          // semester membuat ulang semua tab saat semester berganti.
          body: IndexedStack(
            key: ValueKey(dilihat?.id),
            index: _tab,
            children: [
              for (final (i, halaman) in _halaman.indexed)
                TabMemudar(aktif: i == _tab, child: halaman),
            ],
          ),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dilihat != null && !dilihat.aktif)
                _PitaArsip(
                  semester: dilihat,
                  onKembali: () => _lihatSemester(null),
                ),
              DecoratedBox(
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: Warna.garis)),
                ),
                child: NavigationBar(
                  selectedIndex: _tab,
                  onDestinationSelected: _bukaTab,
                  destinations: const [
                    NavigationDestination(
                      icon: Icon(Icons.home_outlined),
                      selectedIcon: IkonMuncul(Icons.home_rounded),
                      label: 'Beranda',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.how_to_reg_outlined),
                      selectedIcon: IkonMuncul(Icons.how_to_reg),
                      label: 'Absensi',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.assignment_outlined),
                      selectedIcon: IkonMuncul(Icons.assignment),
                      label: 'Tugas',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.calendar_month_outlined),
                      selectedIcon: IkonMuncul(Icons.calendar_month),
                      label: 'Jadwal',
                    ),
                    NavigationDestination(
                      icon: Icon(Icons.person_outline),
                      selectedIcon: IkonMuncul(Icons.person),
                      label: 'Profil',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pita di atas navigasi saat admin membuka arsip semester lama.
class _PitaArsip extends StatelessWidget {
  const _PitaArsip({required this.semester, required this.onKembali});

  final Semester semester;
  final VoidCallback onKembali;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Material(
      color: Warna.peringatanMuda,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
        child: Row(
          children: [
            const Icon(
              Icons.inventory_2_outlined,
              size: 18,
              color: Warna.peringatanTeks,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Arsip ${semester.nama}',
                style: t.labelLarge?.copyWith(color: Warna.peringatanTeks),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(
              onPressed: onKembali,
              style: TextButton.styleFrom(
                foregroundColor: Warna.peringatanTeks,
              ),
              child: const Text('Ke semester aktif'),
            ),
          ],
        ),
      ),
    );
  }
}
