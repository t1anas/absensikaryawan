import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../util/format.dart';
import 'dokumen.dart';
import 'galat_layanan.dart';

class LayananPengajuan {
  static const jenisTersedia = ['sakit', 'izin', 'cuti', 'dinas_luar', 'lembur'];

  static CollectionReference<Map<String, dynamic>> get _koleksi =>
      FirebaseFirestore.instance.collection('pengajuan');

  /// Data pengajuan terbaru milik [uid]; null kalau belum ada.
  static Stream<Map<String, dynamic>?> terakhir(String uid) {
    return _koleksi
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
    return _koleksi
        .where('status', isEqualTo: 'menunggu')
        .snapshots()
        .map((s) => s.docs.length);
  }

  static List<Dokumen> _urut(QuerySnapshot<Map<String, dynamic>> s) {
    DateTime waktu(Dokumen d) =>
        (d.data['dibuat_pada'] as Timestamp?)?.toDate() ?? DateTime.now();

    final daftar = [for (final d in s.docs) Dokumen(d.id, d.data())];
    daftar.sort((a, b) => waktu(b).compareTo(waktu(a)));
    return daftar;
  }

  /// Semua pengajuan milik [uid], terbaru di atas (live).
  static Stream<List<Dokumen>> semua(String uid) {
    return _koleksi
        .where('id_pengguna', isEqualTo: uid)
        .snapshots()
        .map(_urut);
  }

  /// Semua pengajuan milik [uid], terbaru di atas (sekali ambil).
  static Future<List<Dokumen>> semuaSekali(String uid) async {
    final s = await _koleksi.where('id_pengguna', isEqualTo: uid).get();
    return _urut(s);
  }

  /// Pengajuan (selain lembur) berstatus [status] yang mencakup tanggal [hari].
  /// [hari] harus berupa tanggal tanpa jam: DateTime(y, m, d).
  static Dokumen? menutupi(List<Dokumen> daftar, DateTime hari, String status) {
    for (final p in daftar) {
      if (p.data['jenis'] == 'lembur' || p.data['status'] != status) continue;
      final mulai = DateTime.tryParse('${p.data['tanggal_mulai']}');
      final selesai = DateTime.tryParse('${p.data['tanggal_selesai']}');
      if (mulai == null || selesai == null) continue;
      if (!hari.isBefore(mulai) && !hari.isAfter(selesai)) return p;
    }
    return null;
  }

  /// Mengirim pengajuan baru berstatus "menunggu".
  /// Melempar [GalatLayanan] kalau input tidak valid atau penyimpanan gagal.
  static Future<void> kirim({
    required String uid,
    required String jenis,
    required DateTime tanggalMulai,
    required DateTime tanggalSelesai,
    TimeOfDay? jamMulai,
    TimeOfDay? jamSelesai,
    required String keterangan,
  }) async {
    if (uid.isEmpty) {
      throw const GalatLayanan('Sesi tidak ditemukan. Silakan masuk ulang.');
    }
    if (!jenisTersedia.contains(jenis)) {
      throw const GalatLayanan('Jenis pengajuan tidak dikenal.');
    }

    final lembur = jenis == 'lembur';
    final mulai =
    DateTime(tanggalMulai.year, tanggalMulai.month, tanggalMulai.day);
    final selesai = lembur
        ? mulai
        : DateTime(
      tanggalSelesai.year,
      tanggalSelesai.month,
      tanggalSelesai.day,
    );

    if (selesai.isBefore(mulai)) {
      throw const GalatLayanan(
        'Tanggal selesai tidak boleh lebih awal dari tanggal mulai.',
      );
    }
    if (lembur) {
      if (jamMulai == null || jamSelesai == null) {
        throw const GalatLayanan('Jam mulai dan jam selesai lembur wajib diisi.');
      }
      if (menitDari(jamSelesai) <= menitDari(jamMulai)) {
        throw const GalatLayanan('Jam selesai harus lebih akhir dari jam mulai.');
      }
    }
    if (keterangan.trim().isEmpty) {
      throw const GalatLayanan('Keterangan wajib diisi.');
    }

    try {
      await _koleksi.add({
        'id_pengguna': uid,
        'jenis': jenis,
        'tanggal_mulai': kunciTanggal(mulai),
        'tanggal_selesai': kunciTanggal(selesai),
        if (lembur) 'jam_mulai': jamKeString(jamMulai!),
        if (lembur) 'jam_selesai': jamKeString(jamSelesai!),
        'keterangan': keterangan.trim(),
        'status': 'menunggu',
        'dibuat_pada': FieldValue.serverTimestamp(),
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