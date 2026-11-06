import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import 'galat_layanan.dart';

class LayananProfil {
  static FirebaseAuth get _auth => FirebaseAuth.instance;

  // ---------------------------------------------------------------------------
  // Foto profil (disimpan sebagai teks base64 di field `foto` dokumen pengguna)
  // ---------------------------------------------------------------------------

  /// Batas ukuran foto setelah dikecilkan (byte).
  static const int _batasFoto = 300 * 1024;

  static final Map<String, MemoryImage> _cacheFoto = {};

  /// Mengubah field `foto` di [data] menjadi gambar; null kalau belum ada foto.
  /// Hasil di-cache supaya avatar tidak berkedip saat daftar dibangun ulang.
  static ImageProvider? fotoDari(Map<String, dynamic>? data) {
    final teks = data?['foto'];
    if (teks is! String || teks.isEmpty) return null;

    final ada = _cacheFoto[teks];
    if (ada != null) return ada;

    try {
      final gambar = MemoryImage(base64Decode(teks));
      if (_cacheFoto.length > 60) _cacheFoto.clear();
      _cacheFoto[teks] = gambar;
      return gambar;
    } catch (_) {
      return null;
    }
  }

  static Future<void> ubahFoto(String uid, Uint8List bytes) async {
    if (bytes.isEmpty) {
      throw const GalatLayanan('Foto tidak terbaca. Coba pilih foto lain.');
    }
    if (bytes.length > _batasFoto) {
      throw const GalatLayanan('Ukuran foto terlalu besar. Pilih foto lain.');
    }
    try {
      await FirebaseFirestore.instance
          .collection('pengguna')
          .doc(uid)
          .update({'foto': base64Encode(bytes)});
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal menyimpan foto: ${e.message}');
    }
  }

  static Future<void> hapusFoto(String uid) async {
    try {
      await FirebaseFirestore.instance
          .collection('pengguna')
          .doc(uid)
          .update({'foto': FieldValue.delete()});
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal menghapus foto: ${e.message}');
    }
  }

  // ---------------------------------------------------------------------------
  // Akun
  // ---------------------------------------------------------------------------

  static String _terjemah(String kode) {
    switch (kode) {
      case 'wrong-password':
      case 'invalid-credential':
        return 'Password saat ini salah.';
      case 'weak-password':
        return 'Password baru terlalu lemah (minimal 6 karakter).';
      case 'requires-recent-login':
        return 'Demi keamanan, silakan keluar lalu masuk kembali.';
      case 'email-already-in-use':
        return 'Email sudah dipakai akun lain.';
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'operation-not-allowed':
        return 'Perubahan email belum diizinkan di pengaturan Firebase.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi beberapa saat.';
      case 'network-request-failed':
        return 'Tidak ada koneksi internet.';
      default:
        return 'Terjadi kesalahan ($kode).';
    }
  }

  static Future<User> _autentikasiUlang(String password) async {
    final user = _auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) {
      throw const GalatLayanan('Sesi tidak ditemukan. Silakan masuk ulang.');
    }
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: password),
    );
    return user;
  }

  static Future<void> ubahNama(String uid, String nama) async {
    final bersih = nama.trim();
    if (bersih.length < 2) {
      throw const GalatLayanan('Nama minimal 2 karakter.');
    }
    try {
      await FirebaseFirestore.instance
          .collection('pengguna')
          .doc(uid)
          .update({'nama': bersih});
      await _auth.currentUser?.updateDisplayName(bersih);
    } on FirebaseAuthException catch (e) {
      throw GalatLayanan(_terjemah(e.code));
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal menyimpan nama: ${e.message}');
    }
  }

  static Future<void> ubahPassword(String lama, String baru) async {
    if (baru.length < 6) {
      throw const GalatLayanan('Password baru minimal 6 karakter.');
    }
    if (baru == lama) {
      throw const GalatLayanan('Password baru harus berbeda dari yang lama.');
    }
    try {
      final user = await _autentikasiUlang(lama);
      await user.updatePassword(baru);
    } on FirebaseAuthException catch (e) {
      throw GalatLayanan(_terjemah(e.code));
    }
  }

  /// Mengirim tautan verifikasi ke [emailBaru]. Email akun baru berubah
  /// setelah tautan itu dibuka.
  static Future<void> ubahEmail(String emailBaru, String password) async {
    final bersih = emailBaru.trim();
    if (!bersih.contains('@') || !bersih.contains('.')) {
      throw const GalatLayanan('Format email tidak valid.');
    }
    try {
      final user = await _autentikasiUlang(password);
      await user.verifyBeforeUpdateEmail(bersih);
    } on FirebaseAuthException catch (e) {
      throw GalatLayanan(_terjemah(e.code));
    }
  }

  /// Menyamakan field `email` di Firestore dengan email akun Auth
  /// (dipakai setelah email baru diverifikasi). Galat diabaikan.
  static Future<void> sinkronEmail(String uid, String? emailTersimpan) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return;
      await user.reload();
      final emailAuth = _auth.currentUser?.email;
      if (emailAuth != null && emailAuth != emailTersimpan) {
        await FirebaseFirestore.instance
            .collection('pengguna')
            .doc(uid)
            .update({'email': emailAuth});
      }
    } catch (_) {
      // Tidak kritis; dicoba lagi saat halaman profil dibuka berikutnya.
    }
  }
}