import 'package:flutter/material.dart';

import '../core/theme.dart';
import 'logo.dart';

/// Layar pembuka: dipakai saat sesi login diperiksa dan saat data kelas
/// pertama kali dimuat. Warnanya sama dengan splash Android agar
/// perpindahannya mulus.
class LayarMuat extends StatefulWidget {
  const LayarMuat({super.key, this.pesan = 'Menyiapkan kelasmu…'});

  final String pesan;

  @override
  State<LayarMuat> createState() => _LayarMuatState();
}

class _LayarMuatState extends State<LayarMuat>
    with SingleTickerProviderStateMixin {
  late final _napas = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat(reverse: true);

  late final _masuk = CurvedAnimation(
    parent: _napas,
    curve: Curves.easeInOutSine,
  );

  @override
  void dispose() {
    _napas.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    final kurangiGerak = MediaQuery.of(context).disableAnimations;
    return Scaffold(
      backgroundColor: Warna.latar,
      body: Stack(
        children: [
          // Lingkaran lembut di sudut sebagai hiasan latar.
          const Positioned(
            top: -90,
            right: -70,
            child: _Gelembung(ukuran: 260, opasitas: 0.10),
          ),
          const Positioned(
            bottom: -110,
            left: -80,
            child: _Gelembung(ukuran: 300, opasitas: 0.07),
          ),
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedBuilder(
                  animation: _masuk,
                  builder: (context, anak) {
                    final v = kurangiGerak ? 0.5 : _masuk.value;
                    return Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: Warna.primer.withValues(
                              alpha: 0.18 + 0.14 * v,
                            ),
                            blurRadius: 24 + 14 * v,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Transform.scale(scale: 1 + 0.035 * v, child: anak),
                    );
                  },
                  child: const LogoClassMate(ukuran: 104),
                ),
                const SizedBox(height: 28),
                Text(
                  'ClassMate',
                  style: t.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Absensi, tugas, dan jadwal kelas',
                  style: t.bodyMedium?.copyWith(color: Warna.teksSekunder),
                ),
                const SizedBox(height: 36),
                SizedBox(
                  width: 132,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: const LinearProgressIndicator(
                      minHeight: 4,
                      color: Warna.primer,
                      backgroundColor: Warna.primerMuda,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    widget.pesan,
                    key: ValueKey(widget.pesan),
                    style: t.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Gelembung extends StatelessWidget {
  const _Gelembung({required this.ukuran, required this.opasitas});

  final double ukuran;
  final double opasitas;

  @override
  Widget build(BuildContext context) => Container(
    width: ukuran,
    height: ukuran,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: RadialGradient(
        colors: [
          Warna.primer.withValues(alpha: opasitas),
          Warna.primer.withValues(alpha: 0),
        ],
      ),
    ),
  );
}
