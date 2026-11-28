/// Semester perkuliahan satu kelas. Mata kuliah, jadwal, sesi, dan tugas
/// terikat ke semester lewat mata kuliahnya.
class Semester {
  const Semester({
    this.id = '',
    required this.ganjil,
    required this.tahunAwal,
    this.mulai,
    this.selesai,
    this.aktif = false,
  });

  final String id;

  /// true untuk semester ganjil (Agustus–Januari), false untuk genap.
  final bool ganjil;

  /// Tahun awal tahun akademik: 2026 untuk 2026/2027.
  final int tahunAwal;
  final DateTime? mulai;
  final DateTime? selesai;

  /// Semester yang sedang berjalan (tepat satu per kelas).
  final bool aktif;

  String get jenis => ganjil ? 'Ganjil' : 'Genap';

  String get tahunAkademik => '$tahunAwal/${tahunAwal + 1}';

  /// "Ganjil 2026/2027".
  String get nama => '$jenis $tahunAkademik';

  /// Untuk kop dokumen: "SEMESTER GANJIL TAHUN AKADEMIK 2026-2027".
  String get labelDokumen =>
      'SEMESTER ${jenis.toUpperCase()} TAHUN AKADEMIK '
      '$tahunAwal-${tahunAwal + 1}';

  /// Urutan kronologis: tahun lalu ganjil sebelum genap.
  int get urutan => tahunAwal * 2 + (ganjil ? 0 : 1);

  /// Semester yang wajar untuk tanggal [t]: Agustus–Januari ganjil,
  /// Februari–Juli genap.
  factory Semester.untukTanggal(DateTime t) {
    final ganjil = t.month >= 8 || t.month == 1;
    final awal = t.month >= 8 ? t.year : t.year - 1;
    return Semester(ganjil: ganjil, tahunAwal: awal);
  }

  /// Semester sesudah ini (untuk saran semester baru).
  Semester get berikutnya => ganjil
      ? Semester(ganjil: false, tahunAwal: tahunAwal)
      : Semester(ganjil: true, tahunAwal: tahunAwal + 1);

  Semester salin({
    String? id,
    bool? ganjil,
    int? tahunAwal,
    DateTime? mulai,
    DateTime? selesai,
    bool hapusMulai = false,
    bool hapusSelesai = false,
    bool? aktif,
  }) => Semester(
    id: id ?? this.id,
    ganjil: ganjil ?? this.ganjil,
    tahunAwal: tahunAwal ?? this.tahunAwal,
    mulai: hapusMulai ? null : mulai ?? this.mulai,
    selesai: hapusSelesai ? null : selesai ?? this.selesai,
    aktif: aktif ?? this.aktif,
  );

  /// Terbaru lebih dulu.
  static int terbaruDulu(Semester a, Semester b) =>
      b.urutan.compareTo(a.urutan);
}
