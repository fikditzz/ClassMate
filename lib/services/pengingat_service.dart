import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/pengingat.dart';

/// Jalur ke penjadwal notifikasi perangkat. Halaman dan layanan tidak tahu
/// plugin apa yang dipakai, sehingga tes bisa memakai versi palsu.
abstract class PenjadwalNotifikasi {
  Future<void> siapkan();

  /// null bila tidak diketahui (platform lain).
  Future<bool?> izinDiberikan();

  /// Meminta izin notifikasi (Android 13+). Mengembalikan hasilnya.
  Future<bool> mintaIzin();

  /// Mengganti semua pengingat terjadwal dengan [daftar].
  Future<void> jadwalkan(List<Pengingat> daftar);

  /// Menampilkan notifikasi sekarang juga (untuk mencoba).
  Future<void> tampilkanSekarang(String judul, String isi);

  Future<void> batalkanSemua();
}

/// Notifikasi lokal lewat `flutter_local_notifications`. Waktu dijadwalkan
/// sebagai instan UTC, jadi tidak bergantung pada zona waktu perangkat.
class NotifikasiLokal implements PenjadwalNotifikasi {
  final _plugin = FlutterLocalNotificationsPlugin();
  Future<void>? _siap;

  static const _warna = Color(0xFF108894);

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> siapkan() => _siap ??= _mulai();

  Future<void> _mulai() async {
    tzdata.initializeTimeZones();
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings(
          '@mipmap/ic_launcher_monochrome',
        ),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
  }

  NotificationDetails _detail(KanalPengingat k) => NotificationDetails(
    android: AndroidNotificationDetails(
      k.id,
      k.nama,
      channelDescription: k.keterangan,
      importance: Importance.high,
      priority: Priority.high,
      color: _warna,
      category: AndroidNotificationCategory.reminder,
    ),
    iOS: const DarwinNotificationDetails(),
  );

  @override
  Future<bool?> izinDiberikan() async {
    await siapkan();
    return _android?.areNotificationsEnabled();
  }

  @override
  Future<bool> mintaIzin() async {
    await siapkan();
    final android = _android;
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }
    final ios = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    return await ios?.requestPermissions(alert: true, sound: true) ?? false;
  }

  @override
  Future<void> jadwalkan(List<Pengingat> daftar) async {
    await siapkan();
    await _plugin.cancelAllPendingNotifications();
    for (final p in daftar) {
      await _plugin.zonedSchedule(
        id: p.id,
        scheduledDate: tz.TZDateTime.from(p.waktu.toUtc(), tz.UTC),
        notificationDetails: _detail(p.kanal),
        // Tanpa izin alarm tepat: bisa meleset beberapa menit, tetapi
        // tidak perlu izin tambahan di Android 14.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: p.judul,
        body: p.isi,
      );
    }
  }

  @override
  Future<void> tampilkanSekarang(String judul, String isi) async {
    await siapkan();
    await _plugin.show(
      id: 1,
      title: judul,
      body: isi,
      notificationDetails: _detail(KanalPengingat.jadwal),
    );
  }

  @override
  Future<void> batalkanSemua() async {
    await siapkan();
    await _plugin.cancelAllPendingNotifications();
  }
}

/// Menyimpan pilihan pengingat dan menjadwalkan ulang pengingat setiap kali
/// data jadwal atau tugas berubah. Kegagalan plugin (misalnya di tes)
/// ditelan agar aplikasi tetap berjalan.
class PengingatService {
  PengingatService(this._penjadwal);

  final PenjadwalNotifikasi _penjadwal;

  final pengaturan = ValueNotifier(const PengaturanPengingat());
  bool _dimuat = false;

  /// Pengingat yang terakhir dijadwalkan (untuk ditampilkan di Profil).
  final terjadwal = ValueNotifier<List<Pengingat>>(const []);

  static const _kJadwal = 'pengingat.jadwal';
  static const _kMenit = 'pengingat.menit';
  static const _kTenggat = 'pengingat.tenggat';
  static const _kIzinDiminta = 'pengingat.izin_diminta';

  Future<SharedPreferences?> _simpanan() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  Future<void> muat() async {
    if (_dimuat) return;
    _dimuat = true;
    final s = await _simpanan();
    if (s == null) return;
    pengaturan.value = PengaturanPengingat(
      jadwal: s.getBool(_kJadwal) ?? true,
      menitJadwal: s.getInt(_kMenit) ?? 15,
      tenggat: s.getBool(_kTenggat) ?? true,
    );
  }

  Future<void> ubah(PengaturanPengingat baru) async {
    pengaturan.value = baru;
    final s = await _simpanan();
    await s?.setBool(_kJadwal, baru.jadwal);
    await s?.setInt(_kMenit, baru.menitJadwal);
    await s?.setBool(_kTenggat, baru.tenggat);
    if (baru.adaYangAktif) await mintaIzinSekaliSaja();
  }

  /// Meminta izin notifikasi sekali saja (pertama kali dipakai).
  Future<void> mintaIzinSekaliSaja() async {
    final s = await _simpanan();
    if (s?.getBool(_kIzinDiminta) ?? false) return;
    await s?.setBool(_kIzinDiminta, true);
    await mintaIzin();
  }

  Future<bool> mintaIzin() async {
    try {
      return await _penjadwal.mintaIzin();
    } catch (e) {
      debugPrint('Izin notifikasi gagal diminta: $e');
      return false;
    }
  }

  Future<bool?> izinDiberikan() async {
    try {
      return await _penjadwal.izinDiberikan();
    } catch (_) {
      return null;
    }
  }

  Future<void> jadwalkan(List<Pengingat> daftar) async {
    try {
      await _penjadwal.jadwalkan(daftar);
      terjadwal.value = List.unmodifiable(daftar);
    } catch (e) {
      debugPrint('Pengingat gagal dijadwalkan: $e');
    }
  }

  Future<void> coba() async {
    try {
      await _penjadwal.tampilkanSekarang(
        'Notifikasi ClassMate aktif',
        'Pengingat jadwal dan tenggat akan muncul seperti ini.',
      );
    } catch (e) {
      debugPrint('Notifikasi percobaan gagal: $e');
    }
  }

  /// Saat keluar akun: pengingat akun sebelumnya tidak boleh tersisa.
  Future<void> batalkanSemua() async {
    terjadwal.value = const [];
    try {
      await _penjadwal.batalkanSemua();
    } catch (_) {}
  }
}
