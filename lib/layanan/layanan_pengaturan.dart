import 'package:cloud_firestore/cloud_firestore.dart';

import 'galat_layanan.dart';

class LayananPengaturan {
  static DocumentReference<Map<String, dynamic>> get _ref =>
      FirebaseFirestore.instance.collection('pengaturan').doc('umum');

  /// Nilai pengali lembur saat ini (default 1,5 kalau belum ada).
  static Future<num> ambilPengaliLembur() async {
    try {
      final s = await _ref.get();
      return (s.data()?['pengali_lembur'] as num?) ?? 1.5;
    } on FirebaseException {
      throw const GalatLayanan('Gagal memuat pengaturan.');
    }
  }

  static double? _baca(String teks) =>
      double.tryParse(teks.trim().replaceAll(',', '.'));

  /// Null kalau valid, selain itu pesan galat.
  static String? validasiPengali(String teks) {
    final n = _baca(teks);
    if (n == null || n < 1 || n > 10) return 'Isi angka antara 1 dan 10';
    return null;
  }

  static Future<void> simpanPengaliLembur(String teks) async {
    final galat = validasiPengali(teks);
    if (galat != null) throw GalatLayanan(galat);

    try {
      await _ref.set({'pengali_lembur': _baca(teks)}, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal menyimpan: ${e.message}');
    }
  }
}