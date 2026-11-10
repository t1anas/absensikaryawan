import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../util/format.dart';
import 'dokumen.dart';
import 'galat_layanan.dart';
import 'layanan_sesi.dart';

/// Dilempar kalau admin menampilkan QR hari ini tetapi belum ada reservasinya.
class ReservasiTidakAda extends GalatLayanan {
  const ReservasiTidakAda()
      : super('Belum ada QR yang dijadwalkan untuk hari ini.');
}

class LayananQr {
  static CollectionReference<Map<String, dynamic>> get _jadwal =>
      FirebaseFirestore.instance.collection('jadwal_qr');

  static DocumentReference<Map<String, dynamic>> get _aktif =>
      FirebaseFirestore.instance.collection('pengaturan').doc('qr_aktif');

  static String _buatKode() {
    const huruf = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final acak = Random.secure();
    final isi =
    List.generate(12, (_) => huruf[acak.nextInt(huruf.length)]).join();
    return 'ABSEN-$isi';
  }

  /// Hari kerja (Senin–Jumat) yang boleh direservasi, mulai besok.
  static List<DateTime> hariBisaDireservasi({int jumlah = 10}) {
    final n = DateTime.now();
    var d = DateTime(n.year, n.month, n.day + 1);
    final hasil = <DateTime>[];
    while (hasil.length < jumlah) {
      if (d.weekday <= DateTime.friday) hasil.add(d);
      d = DateTime(d.year, d.month, d.day + 1);
    }
    return hasil;
  }

  /// Semua reservasi QR (ID dokumen = tanggal "yyyy-MM-dd").
  static Stream<List<Dokumen>> semuaReservasi() {
    return _jadwal.snapshots().map(
          (s) => [for (final d in s.docs) Dokumen(d.id, d.data())],
    );
  }

  /// Menjadwalkan QR untuk tanggal-tanggal [tanggal]. Tanggal yang sudah
  /// punya reservasi dilewati. Aturan: hanya Senin–Jumat dan paling lambat
  /// 1 hari sebelumnya.
  static Future<void> reservasikan(List<DateTime> tanggal) async {
    final uid = LayananSesi.uidSaya;
    if (uid == null) {
      throw const GalatLayanan('Sesi tidak ditemukan. Silakan masuk ulang.');
    }

    final n = DateTime.now();
    final hariIni = DateTime(n.year, n.month, n.day);
    for (final t in tanggal) {
      if (t.weekday > DateTime.friday) {
        throw const GalatLayanan('Reservasi hanya untuk hari Senin–Jumat.');
      }
      if (!DateTime(t.year, t.month, t.day).isAfter(hariIni)) {
        throw const GalatLayanan(
          'Reservasi harus dibuat paling lambat 1 hari sebelumnya.',
        );
      }
    }

    try {
      for (final t in tanggal) {
        final kunci = kunciTanggal(t);
        final ref = _jadwal.doc(kunci);
        if ((await ref.get()).exists) continue;
        await ref.set({
          'tanggal': kunci,
          'kode': _buatKode(),
          'dibuat_oleh': uid,
          'dibuat_pada': FieldValue.serverTimestamp(),
        });
      }
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal menyimpan reservasi: ${e.message}');
    }
  }

  /// Membatalkan reservasi [tanggal] ("yyyy-MM-dd"). Hanya untuk besok dan
  /// seterusnya.
  static Future<void> batalkan(String tanggal) async {
    final t = DateTime.tryParse(tanggal);
    final n = DateTime.now();
    final hariIni = DateTime(n.year, n.month, n.day);
    if (t == null || !t.isAfter(hariIni)) {
      throw const GalatLayanan(
        'Reservasi hari ini atau yang sudah lewat tidak bisa dibatalkan.',
      );
    }
    try {
      await _jadwal.doc(tanggal).delete();
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal membatalkan reservasi: ${e.message}');
    }
  }

  /// QR yang sedang aktif (dokumen `pengaturan/qr_aktif`); null kalau tidak ada.
  static Stream<Map<String, dynamic>?> aktif() =>
      _aktif.snapshots().map((s) => s.data());

  /// Menampilkan QR hari ini: kode diambil dari reservasi hari ini, lalu
  /// disalin ke `pengaturan/qr_aktif` yang dibaca scan karyawan.
  /// Kalau belum ada reservasi, melempar [ReservasiTidakAda] kecuali
  /// [tanpaReservasi] true (QR dibuat saat itu juga).
  static Future<String> aktifkanHariIni({bool tanpaReservasi = false}) async {
    final uid = LayananSesi.uidSaya;
    if (uid == null) {
      throw const GalatLayanan('Sesi tidak ditemukan. Silakan masuk ulang.');
    }
    final n = DateTime.now();
    if (n.weekday > DateTime.friday) {
      throw const GalatLayanan('Hari ini bukan hari kerja.');
    }
    final tanggal = kunciTanggal(n);

    try {
      final ref = _jadwal.doc(tanggal);
      final ada = await ref.get();
      final kodeAda = '${ada.data()?['kode'] ?? ''}';

      String kode;
      if (ada.exists && kodeAda.isNotEmpty) {
        kode = kodeAda;
      } else {
        if (!tanpaReservasi) throw const ReservasiTidakAda();
        kode = _buatKode();
        await ref.set({
          'tanggal': tanggal,
          'kode': kode,
          'dibuat_oleh': uid,
          'dibuat_pada': FieldValue.serverTimestamp(),
          'tanpa_reservasi': true,
        });
      }

      await _aktif.set({
        'kode': kode,
        'tanggal': tanggal,
        'diaktifkan_oleh': uid,
        'diaktifkan_pada': FieldValue.serverTimestamp(),
      });
      return kode;
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal menampilkan QR: ${e.message}');
    }
  }

  /// Menghentikan QR aktif (karyawan tidak bisa absen sampai QR ditampilkan lagi).
  static Future<void> hentikan() async {
    try {
      await _aktif.delete();
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal menghentikan QR: ${e.message}');
    }
  }
}