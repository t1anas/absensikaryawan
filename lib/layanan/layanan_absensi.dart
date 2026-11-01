import 'package:cloud_firestore/cloud_firestore.dart';

import '../util/format.dart';

class StatusAbsensi {
  const StatusAbsensi({this.masuk, this.pulang, this.terlambat = false});

  final DateTime? masuk;
  final DateTime? pulang;
  final bool terlambat;
}

enum TahapAbsensi { bukanHariKerja, belumMasuk, belumPulang, selesai }

class LayananAbsensi {
  /// Status absensi karyawan pada hari [sekarang].
  /// ID dokumen = `{uid}_{yyyy-MM-dd}`.
  static Stream<StatusAbsensi> hariIni(String uid, DateTime sekarang) {
    final idDokumen = '${uid}_${kunciTanggal(sekarang)}';
    return FirebaseFirestore.instance
        .collection('absensi')
        .doc(idDokumen)
        .snapshots()
        .map((s) {
      final data = s.data();
      return StatusAbsensi(
        masuk: (data?['jam_masuk'] as Timestamp?)?.toDate(),
        pulang: (data?['jam_pulang'] as Timestamp?)?.toDate(),
        terlambat: data?['status_masuk'] == 'terlambat',
      );
    });
  }

  /// Menentukan tahap absensi hari ini (aturan: hanya Senin–Jumat).
  static TahapAbsensi tahap(DateTime sekarang, StatusAbsensi? status) {
    if (sekarang.weekday > DateTime.friday) return TahapAbsensi.bukanHariKerja;
    if (status?.masuk == null) return TahapAbsensi.belumMasuk;
    if (status?.pulang == null) return TahapAbsensi.belumPulang;
    return TahapAbsensi.selesai;
  }
}