import 'package:cloud_firestore/cloud_firestore.dart';

class LayananPengajuan {
  /// Data pengajuan terbaru milik [uid]; null kalau belum ada.
  static Stream<Map<String, dynamic>?> terakhir(String uid) {
    return FirebaseFirestore.instance
        .collection('pengajuan')
        .where('id_pengguna', isEqualTo: uid)
        .snapshots()
        .map<Map<String, dynamic>?>((s) {
      if (s.docs.isEmpty) return null;

      DateTime waktu(QueryDocumentSnapshot<Map<String, dynamic>> d) =>
          (d.data()['dibuat_pada'] as Timestamp?)?.toDate() ?? DateTime.now();

      final daftar = [...s.docs]..sort((a, b) => waktu(b).compareTo(waktu(a)));
      return daftar.first.data();
    });
  }

  /// Jumlah pengajuan berstatus "menunggu" dari semua karyawan (untuk admin).
  static Stream<int> jumlahMenunggu() {
    return FirebaseFirestore.instance
        .collection('pengajuan')
        .where('status', isEqualTo: 'menunggu')
        .snapshots()
        .map((s) => s.docs.length);
  }
}