import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../util/format.dart';
import 'dokumen.dart';
import 'galat_layanan.dart';

class LayananKategori {
  static CollectionReference<Map<String, dynamic>> get _koleksi =>
      FirebaseFirestore.instance.collection('kategori_pekerjaan');

  static List<Dokumen> _ubah(QuerySnapshot<Map<String, dynamic>> s) =>
      [for (final d in s.docs) Dokumen(d.id, d.data())];

  /// Semua kategori, urut nama (untuk daftar kelola kategori).
  static Stream<List<Dokumen>> semuaUrutNama() =>
      _koleksi.orderBy('nama').snapshots().map(_ubah);

  /// Semua kategori tanpa urutan (untuk mencari nama dari ID).
  static Stream<List<Dokumen>> semua() => _koleksi.snapshots().map(_ubah);

  /// Hanya kategori aktif, urut nama (untuk pilihan di form karyawan).
  static Stream<List<Dokumen>> aktif() {
    return _koleksi.where('aktif', isEqualTo: true).snapshots().map((s) {
      final daftar = _ubah(s);
      daftar.sort(
            (a, b) => '${a.data['nama']}'.compareTo('${b.data['nama']}'),
      );
      return daftar;
    });
  }

  /// Satu kategori; null kalau dokumen tidak ada.
  static Stream<Map<String, dynamic>?> satu(String id) =>
      _koleksi.doc(id).snapshots().map((s) => s.data());

  static Future<void> setAktif(String id, bool aktif) =>
      _koleksi.doc(id).update({'aktif': aktif});

  static String _buatId(String nama) {
    return nama
        .toLowerCase()
        .trim()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
  }

  /// Tambah (id == null) atau ubah (id terisi) kategori pekerjaan.
  /// Melempar [GalatLayanan] kalau aturan dilanggar atau penyimpanan gagal.
  static Future<void> simpan({
    String? id,
    required String nama,
    required TimeOfDay jamMasuk,
    required TimeOfDay batasTerlambat,
    required TimeOfDay jamPulang,
    required int gajiPerJam,
  }) async {
    if (menitDari(batasTerlambat) < menitDari(jamMasuk)) {
      throw const GalatLayanan(
        'Batas terlambat tidak boleh lebih awal dari jam masuk.',
      );
    }
    if (menitDari(jamPulang) <= menitDari(jamMasuk)) {
      throw const GalatLayanan('Jam pulang harus lebih akhir dari jam masuk.');
    }

    final edit = id != null;
    final idDokumen = id ?? _buatId(nama);
    if (idDokumen.isEmpty) {
      throw const GalatLayanan('Nama kategori harus memuat huruf atau angka.');
    }

    try {
      final ref = _koleksi.doc(idDokumen);
      if (!edit) {
        final ada = await ref.get();
        if (ada.exists) {
          throw const GalatLayanan('Kategori dengan nama tersebut sudah ada.');
        }
      }
      await ref.set({
        'nama': nama.trim(),
        'jam_masuk': jamKeString(jamMasuk),
        'batas_terlambat': jamKeString(batasTerlambat),
        'jam_pulang': jamKeString(jamPulang),
        'gaji_per_jam': gajiPerJam,
        if (!edit) 'aktif': true,
      }, SetOptions(merge: true));
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal menyimpan: ${e.message}');
    }
  }
}