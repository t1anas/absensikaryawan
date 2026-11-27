// Untuk TimeoutException (batas waktu menunggu).
import 'dart:async';

// Paket Firestore: database tempat pengajuan disimpan.
import 'package:cloud_firestore/cloud_firestore.dart';
// Paket Flutter: di sini dipakai untuk tipe TimeOfDay (jam).
import 'package:flutter/material.dart';

// File milik aplikasi sendiri.
import '../util/format.dart';
import 'dokumen.dart';
import 'galat_layanan.dart';
import 'layanan_sesi.dart';

class LayananPengajuan {
  // Lima jenis pengajuan yang diizinkan. Jenis di luar daftar ini ditolak saat kirim.
  static const jenisTersedia = ['sakit', 'izin', 'cuti', 'dinas_luar', 'lembur'];

  // Jalan pintas ke koleksi (tabel) 'pengajuan' di database.
  // get = dihitung setiap kali dipakai.
  static CollectionReference<Map<String, dynamic>> get _koleksi =>
      FirebaseFirestore.instance.collection('pengajuan');

  // ===================================================================
  // FUNGSI terakhir: mengambil pengajuan paling baru milik satu karyawan
  //   uid = kode karyawan
  // Hasilnya null kalau karyawan itu belum pernah mengajukan.
  // ===================================================================
  /// Data pengajuan terbaru milik [uid]; null kalau belum ada.
  static Stream<Map<String, dynamic>?> terakhir(String uid) {
    return _koleksi
    // Hanya pengajuan milik karyawan ini.
        .where('id_pengguna', isEqualTo: uid)
    // snapshots() = aliran data yang diperbarui otomatis.
        .snapshots()
        .map<Map<String, dynamic>?>((s) {
      // Belum ada pengajuan sama sekali: kembalikan null.
      if (s.docs.isEmpty) return null;

      // Fungsi kecil: mengambil waktu pembuatan sebuah pengajuan.
      // Kalau belum ada (data baru dikirim), dianggap sekarang.
      DateTime waktu(QueryDocumentSnapshot<Map<String, dynamic>> d) =>
          (d.data()['dibuat_pada'] as Timestamp?)?.toDate() ?? DateTime.now();

      // Urutkan dari yang terbaru ke terlama, lalu ambil yang pertama.
      final daftar = [...s.docs]..sort((a, b) => waktu(b).compareTo(waktu(a)));
      return daftar.first.data();
    });
  }

  // ===================================================================
  // FUNGSI jumlahMenunggu: menghitung pengajuan berstatus "menunggu"
  // Untuk angka penanda di portal admin.
  // ===================================================================
  /// Jumlah pengajuan berstatus "menunggu" dari semua karyawan (untuk admin).
  static Stream<int> jumlahMenunggu() {
    return _koleksi
        .where('status', isEqualTo: 'menunggu')
        .snapshots()
    // Yang diambil hanya banyaknya dokumen.
        .map((s) => s.docs.length);
  }

  // ===================================================================
  // FUNGSI _urut: mengubah hasil database jadi daftar Dokumen, terbaru di atas
  // Tanda _ di depan nama = hanya dipakai di file ini.
  // ===================================================================
  static List<Dokumen> _urut(QuerySnapshot<Map<String, dynamic>> s) {
    // Fungsi kecil: waktu pembuatan (kalau belum ada, dianggap sekarang).
    DateTime waktu(Dokumen d) =>
        (d.data['dibuat_pada'] as Timestamp?)?.toDate() ?? DateTime.now();

    // Ubah tiap data mentah jadi objek Dokumen (kode + isi data).
    final daftar = [for (final d in s.docs) Dokumen(d.id, d.data())];
    // Urutkan: terbaru di atas.
    daftar.sort((a, b) => waktu(b).compareTo(waktu(a)));
    return daftar;
  }

  // ===================================================================
  // FUNGSI semua: semua pengajuan satu karyawan (live = terus diperbarui)
  // ===================================================================
  /// Semua pengajuan milik [uid], terbaru di atas (live).
  static Stream<List<Dokumen>> semua(String uid) {
    return _koleksi
        .where('id_pengguna', isEqualTo: uid)
        .snapshots()
        .map(_urut);
  }

  // ===================================================================
  // FUNGSI semuaSekali: sama seperti semua, tapi diambil sekali saja (tidak live)
  // ===================================================================
  /// Semua pengajuan milik [uid], terbaru di atas (sekali ambil).
  static Future<List<Dokumen>> semuaSekali(String uid) async {
    // get() = ambil sekali, bukan aliran terus-menerus.
    final s = await _koleksi.where('id_pengguna', isEqualTo: uid).get();
    return _urut(s);
  }

  // ===================================================================
  // FUNGSI menutupi: mencari pengajuan yang mencakup satu tanggal tertentu
  //   daftar = daftar pengajuan yang diperiksa
  //   hari   = tanggal yang dicek
  //   status = status yang dicari (misalnya 'disetujui')
  // Hasilnya pengajuan yang cocok, atau null kalau tidak ada.
  // ===================================================================
  /// Pengajuan (selain lembur) berstatus [status] yang mencakup tanggal [hari].
  /// [hari] harus berupa tanggal tanpa jam: DateTime(y, m, d).
  static Dokumen? menutupi(List<Dokumen> daftar, DateTime hari, String status) {
    for (final p in daftar) {
      // Lewati lembur dan pengajuan yang statusnya tidak sesuai.
      if (p.data['jenis'] == 'lembur' || p.data['status'] != status) continue;
      // tryParse: kalau tanggalnya rusak, hasilnya null (tidak crash).
      final mulai = DateTime.tryParse('${p.data['tanggal_mulai']}');
      final selesai = DateTime.tryParse('${p.data['tanggal_selesai']}');
      if (mulai == null || selesai == null) continue;
      // Cocok kalau hari tidak sebelum mulai dan tidak sesudah selesai.
      if (!hari.isBefore(mulai) && !hari.isAfter(selesai)) return p;
    }
    return null;
  }

  // ===================================================================
  // FUNGSI semuaUntukAdmin: semua pengajuan dari semua karyawan, terbaru di atas
  // Dipakai di: tab_validasi.dart (stream _pengajuan)
  // ===================================================================
  /// Mengirim pengajuan baru berstatus "menunggu".
  /// Semua pengajuan dari semua karyawan, terbaru di atas (untuk admin).
  static Stream<List<Dokumen>> semuaUntukAdmin() {
    // Tanpa filter: ambil seluruh isi koleksi.
    return _koleksi.snapshots().map(_urut);
  }

  // ===================================================================
  // FUNGSI putuskan: admin menyetujui atau menolak pengajuan
  //   id     = kode pengajuan
  //   setuju = true berarti disetujui, false berarti ditolak
  // Dipakai di: _putuskan pada tab_validasi.dart
  // ===================================================================
  /// Admin menyetujui ([setuju] true) atau menolak sebuah pengajuan.
  static Future<void> putuskan(String id, {required bool setuju}) async {
    // Kode admin yang sedang login (dicatat sebagai pemutus).
    final uid = LayananSesi.uidSaya;
    // Kalau tidak ada sesi login: berhenti dan lempar galat.
    if (uid == null) {
      throw const GalatLayanan('Sesi tidak ditemukan. Silakan masuk ulang.');
    }
    try {
      // update = hanya mengubah tiga kolom ini, kolom lain tidak disentuh.
      await _koleksi.doc(id).update({
        'status': setuju ? 'disetujui' : 'ditolak',
        'diputuskan_oleh': uid,
        // Waktu keputusan diisi oleh server (bukan jam HP).
        'diputuskan_pada': FieldValue.serverTimestamp(),
        // timeout: kalau lebih dari 15 detik tidak ada jawaban, dianggap gagal.
      }).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const GalatLayanan('Koneksi lambat. Periksa internet Anda.');
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal menyimpan keputusan: ${e.message}');
    }
  }

  // ===================================================================
  // FUNGSI _menutupi: apakah satu pengajuan mencakup tanggal tertentu?
  //   data    = isi pengajuan
  //   tanggal = teks tanggal format yyyy-MM-dd
  // ===================================================================
  static bool _menutupi(Map<String, dynamic> data, String tanggal) {
    if (data['jenis'] == 'lembur') return false; // lembur bukan cuti
    final mulai = '${data['tanggal_mulai']}';
    final selesai = '${data['tanggal_selesai']}';
    // yyyy-MM-dd aman dibandingkan sebagai string.
    // Cocok kalau mulai <= tanggal <= selesai.
    return mulai.compareTo(tanggal) <= 0 && selesai.compareTo(tanggal) >= 0;
  }

  // ===================================================================
  // FUNGSI sedangCuti: cek sekali, apakah karyawan sedang cuti pada tanggal itu
  // ===================================================================
  /// Sekali cek: apakah [uid] punya pengajuan non-lembur yang DISETUJUI
  /// dan menutupi [tanggal] (yyyy-MM-dd).
  static Future<bool> sedangCuti(String uid, String tanggal) async {
    // Ambil pengajuan karyawan ini yang berstatus disetujui.
    final snap = await _koleksi
        .where('id_pengguna', isEqualTo: uid)
        .where('status', isEqualTo: 'disetujui')
        .get();
    // any = true kalau ada minimal satu yang mencakup tanggal itu.
    return snap.docs.any(
          (d) => _menutupi(Map<String, dynamic>.from(d.data() as Map), tanggal),
    );
  }

  // ===================================================================
  // FUNGSI sedangCutiStream: sama seperti sedangCuti, tapi live
  // ===================================================================
  /// Versi stream: otomatis berubah saat admin menyetujui/mengubah keputusan.
  static Stream<bool> sedangCutiStream(String uid, String tanggal) {
    return _koleksi
        .where('id_pengguna', isEqualTo: uid)
        .where('status', isEqualTo: 'disetujui')
        .snapshots()
        .map((s) => s.docs.any(
          (d) => _menutupi(
          Map<String, dynamic>.from(d.data() as Map), tanggal),
    ));
  }

  // ===================================================================
  // FUNGSI kirim: karyawan mengirim pengajuan baru
  // Urutannya: periksa semua isian dulu, baru simpan ke database.
  // Status awal selalu 'menunggu'.
  // ===================================================================
  /// Melempar [GalatLayanan] kalau input tidak valid atau penyimpanan gagal.
  static Future<void> kirim({
    required String uid,
    required String jenis,
    required DateTime tanggalMulai,
    required DateTime tanggalSelesai,
    // Tanda ? = boleh kosong. Jam hanya dipakai untuk lembur.
    TimeOfDay? jamMulai,
    TimeOfDay? jamSelesai,
    required String keterangan,
  }) async {
    // ----- Pemeriksaan isian -----
    if (uid.isEmpty) {
      throw const GalatLayanan('Sesi tidak ditemukan. Silakan masuk ulang.');
    }
    if (!jenisTersedia.contains(jenis)) {
      throw const GalatLayanan('Jenis pengajuan tidak dikenal.');
    }

    final lembur = jenis == 'lembur';
    // Buang bagian jam, sisakan tanggal saja.
    final mulai =
    DateTime(tanggalMulai.year, tanggalMulai.month, tanggalMulai.day);
    // Lembur hanya satu hari, jadi tanggal selesai = tanggal mulai.
    final selesai = lembur
        ? mulai
        : DateTime(
      tanggalSelesai.year,
      tanggalSelesai.month,
      tanggalSelesai.day,
    );

    // Tanggal selesai tidak boleh sebelum tanggal mulai.
    if (selesai.isBefore(mulai)) {
      throw const GalatLayanan(
        'Tanggal selesai tidak boleh lebih awal dari tanggal mulai.',
      );
    }
    // Khusus lembur: jam wajib diisi dan jam selesai harus setelah jam mulai.
    if (lembur) {
      if (jamMulai == null || jamSelesai == null) {
        throw const GalatLayanan('Jam mulai dan jam selesai lembur wajib diisi.');
      }
      if (menitDari(jamSelesai) <= menitDari(jamMulai)) {
        throw const GalatLayanan('Jam selesai harus lebih akhir dari jam mulai.');
      }
    }
    // Keterangan tidak boleh kosong.
    if (keterangan.trim().isEmpty) {
      throw const GalatLayanan('Keterangan wajib diisi.');
    }

    // ----- Simpan ke database -----
    try {
      // add = menambah dokumen baru (kodenya dibuat otomatis).
      await _koleksi.add({
        'id_pengguna': uid,
        'jenis': jenis,
        // Tanggal disimpan sebagai teks yyyy-MM-dd.
        'tanggal_mulai': kunciTanggal(mulai),
        'tanggal_selesai': kunciTanggal(selesai),
        // Kolom jam hanya ikut disimpan kalau jenisnya lembur.
        if (lembur) 'jam_mulai': jamKeString(jamMulai!),
        if (lembur) 'jam_selesai': jamKeString(jamSelesai!),
        'keterangan': keterangan.trim(),
        // Status awal: menunggu keputusan admin.
        'status': 'menunggu',
        'dibuat_pada': FieldValue.serverTimestamp(),
        // timeout: lebih dari 15 detik dianggap gagal.
      }).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const GalatLayanan(
        'Koneksi lambat. Periksa internet, lalu cek Riwayat sebelum mengirim ulang.',
      );
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal mengirim pengajuan: ${e.message}');
    }
  }
}