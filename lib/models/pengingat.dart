import 'jadwal.dart';
import 'perubahan_jadwal.dart';
import 'tugas.dart';

/// Satu notifikasi lokal yang akan dijadwalkan di perangkat.
/// Subclass menentukan isi dan kanalnya (polimorfisme: layanan cukup
/// menjadwalkan `List<Pengingat>` tanpa membedakan jenisnya).
abstract class Pengingat {
  const Pengingat({required this.waktu});

  /// Kapan notifikasi muncul.
  final DateTime waktu;

  /// Kunci unik dan tetap, dipakai untuk membuat ID notifikasi.
  String get kunci;
  String get judul;
  String get isi;

  /// Kanal notifikasi Android (pengguna bisa mengatur tiap kanal).
  KanalPengingat get kanal;

  /// ID notifikasi 31-bit yang tetap untuk [kunci] yang sama.
  int get id {
    var h = 0x811C9DC5;
    for (final c in kunci.codeUnits) {
      h = ((h ^ c) * 0x01000193) & 0x7FFFFFFF;
    }
    return h;
  }
}

enum KanalPengingat {
  jadwal('jadwal_kuliah', 'Jadwal kuliah', 'Pengingat sebelum kuliah dimulai'),
  tenggat(
    'tenggat_tugas',
    'Tenggat tugas',
    'Pengingat tugas yang belum dikumpulkan',
  );

  const KanalPengingat(this.id, this.nama, this.keterangan);

  final String id;
  final String nama;
  final String keterangan;
}

/// Pengingat beberapa menit sebelum kuliah dimulai.
class PengingatJadwal extends Pengingat {
  PengingatJadwal({
    required this.pertemuan,
    required this.namaMataKuliah,
    required this.mulai,
    required this.menitSebelum,
  }) : super(waktu: mulai.subtract(Duration(minutes: menitSebelum)));

  final Pertemuan pertemuan;
  final String namaMataKuliah;
  final DateTime mulai;
  final int menitSebelum;

  Jadwal get _j => pertemuan.jadwal;

  @override
  String get kunci =>
      'jadwal:${_j.id}:${mulai.toIso8601String()}:$menitSebelum';

  @override
  String get judul => '$namaMataKuliah mulai $menitSebelum menit lagi';

  @override
  String get isi => [
    '${_j.jamMulai}–${_j.jamSelesai}',
    if (_j.ruang.trim().isNotEmpty) _j.ruang.trim(),
    if (pertemuan.status == StatusPertemuan.pengganti) 'pertemuan pindahan',
    if (pertemuan.status == StatusPertemuan.tambahan) 'kuliah tambahan',
  ].join(' • ');

  @override
  KanalPengingat get kanal => KanalPengingat.jadwal;
}

/// Pengingat tugas yang belum dikumpulkan, sebelum tenggatnya.
class PengingatTenggat extends Pengingat {
  PengingatTenggat({
    required this.tugas,
    required this.namaMataKuliah,
    required this.sebelum,
  }) : super(waktu: tugas.tenggat.subtract(sebelum));

  final Tugas tugas;
  final String namaMataKuliah;
  final Duration sebelum;

  String get _sisa => sebelum.inHours >= 24
      ? '${sebelum.inDays} hari lagi'
      : '${sebelum.inHours} jam lagi';

  @override
  String get kunci => 'tenggat:${tugas.id}:${sebelum.inMinutes}';

  @override
  String get judul => 'Tenggat $_sisa: ${tugas.judul}';

  @override
  String get isi => '$namaMataKuliah • belum dikumpulkan';

  @override
  KanalPengingat get kanal => KanalPengingat.tenggat;
}

/// Pilihan pengingat milik pengguna (disimpan di perangkat).
class PengaturanPengingat {
  const PengaturanPengingat({
    this.jadwal = true,
    this.menitJadwal = 15,
    this.tenggat = true,
  });

  final bool jadwal;

  /// Berapa menit sebelum kuliah pengingat muncul.
  final int menitJadwal;
  final bool tenggat;

  static const pilihanMenit = [5, 10, 15, 30, 60];

  /// Jarak pengingat sebelum tenggat tugas.
  static const jarakTenggat = [Duration(days: 1), Duration(hours: 3)];

  bool get adaYangAktif => jadwal || tenggat;

  PengaturanPengingat salin({bool? jadwal, int? menitJadwal, bool? tenggat}) =>
      PengaturanPengingat(
        jadwal: jadwal ?? this.jadwal,
        menitJadwal: menitJadwal ?? this.menitJadwal,
        tenggat: tenggat ?? this.tenggat,
      );
}

/// Menyusun pengingat untuk [hari] hari ke depan dari jadwal dan tugas.
/// Hanya waktu yang belum lewat; diurutkan dan dibatasi [maks] buah agar
/// tidak membanjiri penjadwal alarm Android.
List<Pengingat> susunPengingat({
  required DateTime sekarang,
  required PengaturanPengingat pengaturan,
  required List<Jadwal> jadwal,
  required List<PerubahanJadwal> perubahan,
  required List<Tugas> tugas,
  required Set<String> tugasTerkumpul,
  required String Function(String mataKuliahId) namaMataKuliah,
  bool ingatkanTenggat = true,
  int hari = 7,
  int maks = 64,
}) {
  final hasil = <Pengingat>[];
  if (pengaturan.jadwal) {
    final awal = DateTime(sekarang.year, sekarang.month, sekarang.day);
    for (var i = 0; i < hari; i++) {
      final tgl = DateTime(awal.year, awal.month, awal.day + i);
      for (final p in pertemuanPada(tgl, jadwal, perubahan)) {
        if (!p.berlangsung) continue;
        final mulai = tgl.add(Duration(minutes: p.jadwal.menitMulai));
        final ingat = PengingatJadwal(
          pertemuan: p,
          namaMataKuliah: namaMataKuliah(p.jadwal.mataKuliahId),
          mulai: mulai,
          menitSebelum: pengaturan.menitJadwal,
        );
        if (ingat.waktu.isAfter(sekarang)) hasil.add(ingat);
      }
    }
  }
  if (pengaturan.tenggat && ingatkanTenggat) {
    final batas = sekarang.add(Duration(days: hari + 1));
    for (final t in tugas) {
      if (tugasTerkumpul.contains(t.id)) continue;
      if (!t.tenggat.isAfter(sekarang) || t.tenggat.isAfter(batas)) continue;
      for (final jarak in PengaturanPengingat.jarakTenggat) {
        final ingat = PengingatTenggat(
          tugas: t,
          namaMataKuliah: namaMataKuliah(t.mataKuliahId),
          sebelum: jarak,
        );
        if (ingat.waktu.isAfter(sekarang)) hasil.add(ingat);
      }
    }
  }
  hasil.sort((a, b) => a.waktu.compareTo(b.waktu));
  return hasil.length > maks ? hasil.sublist(0, maks) : hasil;
}
