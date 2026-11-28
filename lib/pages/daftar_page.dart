import 'package:flutter/material.dart';

import '../core/errors.dart';
import '../core/theme.dart';
import '../models/pendaftaran.dart';
import '../repositories/akun_repository.dart';
import '../repositories/auth_repository.dart';
import '../widgets/animasi.dart';
import '../widgets/logo.dart';
import '../widgets/umum.dart';

/// Formulir daftar akun mandiri. Akun baru menunggu persetujuan admin kelas
/// sebelum bisa dipakai.
class DaftarPage extends StatefulWidget {
  const DaftarPage({super.key, required this.auth});

  final AuthRepository auth;

  @override
  State<DaftarPage> createState() => _DaftarPageState();
}

class _DaftarPageState extends State<DaftarPage> {
  final _nama = TextEditingController();
  final _nim = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _ulang = TextEditingController();
  late final Future<List<PilihanKelas>> _kelas = widget.auth.pilihanKelas();
  String? _kelasId;
  bool _sembunyikan = true;
  bool _memproses = false;
  String? _galat;
  HasilDaftar? _hasil;

  @override
  void dispose() {
    for (final c in [_nama, _nim, _email, _password, _ulang]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _kirim() async {
    final data = DataDaftar(
      nama: _nama.text,
      nim: _nim.text,
      email: _email.text,
      password: _password.text,
      kelasId: _kelasId ?? '',
    );
    final galat =
        data.periksa(panjangPassword: AkunRepository.panjangPassword) ??
        (_ulang.text != _password.text ? 'Ulangi password belum sama.' : null);
    if (galat != null) {
      setState(() => _galat = galat);
      return;
    }
    setState(() {
      _memproses = true;
      _galat = null;
    });
    try {
      final hasil = await widget.auth.daftar(data);
      if (mounted) setState(() => _hasil = hasil);
    } on ClassMateException catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    } catch (e) {
      if (mounted) setState(() => _galat = 'Gagal mendaftar: $e');
    } finally {
      if (mounted) setState(() => _memproses = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Daftar Akun')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: AnimatedSwitcher(
                duration: Gerak.lambat,
                child: _hasil == null
                    ? _formulir(context)
                    : _Berhasil(
                        key: const ValueKey('berhasil'),
                        hasil: _hasil!,
                        email: _email.text.trim().toLowerCase(),
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _formulir(BuildContext context) {
    final t = Theme.of(context).textTheme;
    InputDecoration hias(String label, IconData ikon, {String? bantu}) =>
        InputDecoration(
          labelText: label,
          helperText: bantu,
          prefixIcon: Icon(ikon),
        );
    return Column(
      key: const ValueKey('formulir'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Muncul(
          child: Row(
            children: [
              const LogoClassMate(ukuran: 52),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Gabung ke kelasmu', style: t.titleLarge),
                    const SizedBox(height: 2),
                    Text(
                      'Akun aktif setelah disetujui admin kelas.',
                      style: t.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Muncul(
          urutan: 1,
          child: Kartu(
            padding: const EdgeInsets.all(20),
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const LabelAtas('Data mahasiswa'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nama,
                    enabled: !_memproses,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    decoration: hias('Nama lengkap', Icons.badge_outlined),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nim,
                    enabled: !_memproses,
                    keyboardType: TextInputType.number,
                    textInputAction: TextInputAction.next,
                    decoration: hias(
                      'NIM / Stambuk',
                      Icons.numbers,
                      bantu: 'Dipakai sebagai username dan di daftar hadir.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FutureBuilder<List<PilihanKelas>>(
                    future: _kelas,
                    builder: (context, snap) {
                      if (snap.hasError) {
                        final e = snap.error;
                        return KotakInfo(
                          jenis: JenisStatus.bahaya,
                          ikon: Icons.cloud_off_outlined,
                          teks: e is ClassMateException ? e.pesan : '$e',
                        );
                      }
                      final daftar = snap.data;
                      if (daftar != null &&
                          daftar.length == 1 &&
                          _kelasId == null) {
                        _kelasId = daftar.single.id;
                      }
                      return DropdownButtonFormField<String>(
                        initialValue: _kelasId,
                        isExpanded: true,
                        decoration: hias('Kelas', Icons.groups_outlined),
                        hint: Text(
                          daftar == null ? 'Memuat kelas…' : 'Pilih kelas',
                        ),
                        items: [
                          for (final k in daftar ?? const <PilihanKelas>[])
                            DropdownMenuItem(value: k.id, child: Text(k.nama)),
                        ],
                        onChanged: _memproses
                            ? null
                            : (v) => setState(() => _kelasId = v),
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  const LabelAtas('Akun'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _email,
                    enabled: !_memproses,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    decoration: hias('Email', Icons.mail_outline),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _password,
                    enabled: !_memproses,
                    obscureText: _sembunyikan,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration:
                        hias(
                          'Password',
                          Icons.lock_outline,
                          bantu:
                              'Minimal ${AkunRepository.panjangPassword} karakter.',
                        ).copyWith(
                          suffixIcon: IconButton(
                            tooltip: _sembunyikan
                                ? 'Tampilkan password'
                                : 'Sembunyikan password',
                            icon: Icon(
                              _sembunyikan
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                            onPressed: () =>
                                setState(() => _sembunyikan = !_sembunyikan),
                          ),
                        ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _ulang,
                    enabled: !_memproses,
                    obscureText: _sembunyikan,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _kirim(),
                    decoration: hias('Ulangi password', Icons.lock_reset),
                  ),
                  if (_galat != null) ...[
                    const SizedBox(height: 16),
                    KotakInfo(
                      jenis: JenisStatus.bahaya,
                      ikon: Icons.error_outline,
                      teks: _galat!,
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _memproses ? null : _kirim,
                    icon: _memproses
                        ? const SizedBox.square(
                            dimension: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.how_to_reg_outlined),
                    label: Text(_memproses ? 'Mengirim…' : 'Daftar'),
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: _memproses ? null : () => Navigator.of(context).pop(),
          child: const Text('Sudah punya akun? Masuk'),
        ),
      ],
    );
  }
}

class _Berhasil extends StatelessWidget {
  const _Berhasil({super.key, required this.hasil, required this.email});

  final HasilDaftar hasil;
  final String email;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final cekEmail = hasil == HasilDaftar.cekEmail;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        Center(
          child: MunculMemantul(
            child: IkonKotak(
              cekEmail
                  ? Icons.mark_email_unread_outlined
                  : Icons.hourglass_top_rounded,
              jenis: JenisStatus.sukses,
              ukuran: 88,
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(
          'Pendaftaran terkirim',
          textAlign: TextAlign.center,
          style: t.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          cekEmail
              ? 'Buka email $email dan ketuk tautan konfirmasi. Setelah itu '
                    'tunggu admin kelas menyetujui akunmu.'
              : 'Admin kelas akan memeriksa datamu. Setelah disetujui, masuk '
                    'dengan email dan password tadi.',
          textAlign: TextAlign.center,
          style: t.bodyMedium?.copyWith(color: Warna.teksSekunder),
        ),
        const SizedBox(height: 24),
        const KotakInfo(
          ikon: Icons.info_outline,
          teks:
              'Kalau mencoba masuk sebelum disetujui, aplikasi menampilkan '
              'status "menunggu persetujuan".',
        ),
        const SizedBox(height: 24),
        FilledButton.icon(
          onPressed: () => Navigator.of(context).pop(),
          icon: const Icon(Icons.login),
          label: const Text('Kembali ke halaman masuk'),
        ),
      ],
    );
  }
}
