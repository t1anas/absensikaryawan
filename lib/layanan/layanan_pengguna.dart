import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'dokumen.dart';
import 'galat_layanan.dart';

class LayananPengguna {
  static final _db = FirebaseFirestore.instance;

  /// Semua pengguna, urut nama.
  static Stream<List<Dokumen>> semuaUrutNama() {
    return _db.collection('pengguna').orderBy('nama').snapshots().map(
          (s) => [for (final d in s.docs) Dokumen(d.id, d.data())],
    );
  }

  static Future<void> setAktif(String uid, bool aktif) {
    return _db.collection('pengguna').doc(uid).update({'aktif': aktif});
  }

  static Future<FirebaseApp> _appPembuatAkun() async {
    try {
      return Firebase.app('pembuat_akun');
    } catch (_) {
      return await Firebase.initializeApp(
        name: 'pembuat_akun',
        options: Firebase.app().options,
      );
    }
  }

  static String _terjemahAuth(String kode) {
    switch (kode) {
      case 'email-already-in-use':
        return 'Email sudah dipakai akun lain.';
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'weak-password':
        return 'Password terlalu lemah (minimal 6 karakter).';
      case 'network-request-failed':
        return 'Tidak ada koneksi internet.';
      default:
        return 'Gagal membuat akun ($kode).';
    }
  }

  /// Membuat akun Auth lewat instance FirebaseApp kedua (supaya sesi admin
  /// tidak tertimpa), lalu menyimpan profil di koleksi `pengguna`.
  /// Melempar [GalatLayanan] dengan pesan siap tampil kalau gagal.
  static Future<void> tambahKaryawan({
    required String nama,
    required String email,
    required String password,
    required String idKategori,
  }) async {
    try {
      final appKedua = await _appPembuatAkun();
      final authKedua = FirebaseAuth.instanceFor(app: appKedua);
      try {
        final hasil = await authKedua.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        final akun = hasil.user!;
        try {
          await _db.collection('pengguna').doc(akun.uid).set({
            'nama': nama,
            'email': email,
            'peran': 'karyawan',
            'id_kategori': idKategori,
            'aktif': true,
            'dibuat_pada': FieldValue.serverTimestamp(),
          });
        } catch (_) {
          // Profil gagal disimpan: hapus akun Auth agar tidak jadi akun yatim.
          await akun.delete();
          rethrow;
        }
      } finally {
        await authKedua.signOut();
      }
    } on FirebaseAuthException catch (e) {
      throw GalatLayanan(_terjemahAuth(e.code));
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal menyimpan profil: ${e.message}');
    }
  }
}