/// Pendaftaran akun mandiri yang menunggu persetujuan admin kelas.
class Pendaftaran {
  const Pendaftaran({
    required this.id,
    required this.nama,
    required this.nim,
    required this.email,
    required this.dibuatPada,
    this.ditolak = false,
  });

  final String id;
  final String nama;
  final String nim;
  final String email;
  final DateTime dibuatPada;
  final bool ditolak;
}

/// Kelas yang bisa dipilih di formulir daftar.
class PilihanKelas {
  const PilihanKelas({required this.id, required this.nama});

  final String id;

  /// "TEKOM A 2025".
  final String nama;
}

/// Isian formulir daftar.
class DataDaftar {
  const DataDaftar({
    required this.nama,
    required this.nim,
    required this.email,
    required this.password,
    required this.kelasId,
  });

  final String nama;
  final String nim;
  final String email;
  final String password;
  final String kelasId;

  /// Pesan galat pertama, atau null bila isian lengkap.
  String? periksa({int panjangPassword = 8}) {
    if (nama.trim().length < 3) return 'Isi nama lengkap.';
    if (!RegExp(r'^[0-9A-Za-z.]{5,30}$').hasMatch(nim.trim())) {
      return 'NIM berisi 5–30 huruf atau angka tanpa spasi.';
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
      return 'Format email belum benar.';
    }
    if (password.length < panjangPassword) {
      return 'Password minimal $panjangPassword karakter.';
    }
    if (kelasId.isEmpty) return 'Pilih kelas.';
    return null;
  }
}

/// Hasil daftar: perlu konfirmasi email atau langsung menunggu admin.
enum HasilDaftar { cekEmail, menungguAdmin }
