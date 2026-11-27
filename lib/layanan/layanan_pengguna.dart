// Paket Firestore: database tempat data pengguna disimpan.
import 'package:cloud_firestore/cloud_firestore.dart';
// Paket Firebase Auth: sistem login (email + kata sandi).
import 'package:firebase_auth/firebase_auth.dart';
// Paket Firebase Core: dipakai untuk membuat FirebaseApp kedua.
import 'package:firebase_core/firebase_core.dart';

// File milik aplikasi sendiri.
import 'dokumen.dart';
import 'galat_layanan.dart';

class LayananPengguna {
  // Sambungan ke database Firestore. static = dipakai bersama, tidak perlu membuat objek.
  static final _db = FirebaseFirestore.instance;

  // ===================================================================
  // FUNGSI semuaUrutNama: mengambil semua pengguna, diurutkan berdasarkan nama
  // Dipakai di: kelola_karyawan.dart dan tab_validasi.dart
  // ===================================================================
  /// Semua pengguna, urut nama.
  static Stream<List<Dokumen>> semuaUrutNama() {
    // snapshots() = aliran data yang terus diperbarui otomatis kalau database berubah.
    // map(...) = mengubah tiap data mentah menjadi objek Dokumen (id + isi data).
    return _db.collection('pengguna').orderBy('nama').snapshots().map(
          (s) => [for (final d in s.docs) Dokumen(d.id, d.data())],
    );
  }

  // ===================================================================
  // FUNGSI setAktif: mengubah status aktif/nonaktif satu akun di database
  //   uid   = kode pengguna
  //   aktif = true (aktifkan) atau false (nonaktifkan)
  // Dipakai di: switch Status Akun (kelola_karyawan.dart) dan
  //             tombol Nonaktifkan/Aktifkan (form_edit_karyawan.dart)
  // ===================================================================
  static Future<void> setAktif(String uid, bool aktif) {
    // update = hanya mengubah kolom 'aktif', kolom lain tidak disentuh.
    return _db.collection('pengguna').doc(uid).update({'aktif': aktif});
  }

  // ===================================================================
  // FUNGSI _appPembuatAkun: menyiapkan "aplikasi Firebase kedua" bernama 'pembuat_akun'
  // Tujuannya: supaya admin tidak ikut logout saat membuat akun karyawan baru.
  // Tanda _ di depan nama = hanya dipakai di file ini.
  // ===================================================================
  static Future<FirebaseApp> _appPembuatAkun() async {
    try {
      // Kalau aplikasi kedua sudah pernah dibuat, pakai yang itu.
      return Firebase.app('pembuat_akun');
    } catch (_) {
      // Kalau belum ada, buat baru dengan pengaturan yang sama dengan aplikasi utama.
      return await Firebase.initializeApp(
        name: 'pembuat_akun',
        options: Firebase.app().options,
      );
    }
  }

  // ===================================================================
  // FUNGSI _terjemahAuth: mengubah kode galat dari Firebase jadi kalimat Indonesia
  // ===================================================================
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
    // Kode lain yang tidak dikenal: tampilkan kodenya.
      default:
        return 'Gagal membuat akun ($kode).';
    }
  }

  // ===================================================================
  // FUNGSI tambahKaryawan: membuat akun login baru + menyimpan profilnya
  // Dipakai di: tombol "Simpan & Buat Akun" (form_karyawan.dart)
  // Ada dua tahap:
  //   1. Buat akun login (email + sandi) di Firebase Auth.
  //   2. Simpan profil (nama, peran, jabatan, dll) di database Firestore.
  // ===================================================================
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
      // Siapkan aplikasi Firebase kedua, lalu ambil sistem login miliknya.
      final appKedua = await _appPembuatAkun();
      final authKedua = FirebaseAuth.instanceFor(app: appKedua);
      try {
        // Tahap 1: buat akun login baru.
        final hasil = await authKedua.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        // Akun yang baru dibuat (punya uid = kode unik).
        final akun = hasil.user!;
        try {
          // Tahap 2: simpan profil ke database, memakai uid akun sebagai kode dokumennya.
          await _db.collection('pengguna').doc(akun.uid).set({
            'nama': nama,
            'email': email,
            // Akun baru selalu berperan karyawan.
            'peran': 'karyawan',
            'id_kategori': idKategori,
            // Akun baru langsung aktif.
            'aktif': true,
            // Waktu pembuatan diisi oleh server (bukan jam HP).
            'dibuat_pada': FieldValue.serverTimestamp(),
          });
        } catch (_) {
          // Profil gagal disimpan: hapus akun Auth agar tidak jadi akun yatim.
          await akun.delete();
          // rethrow = lemparkan lagi galatnya supaya ditangkap di bawah.
          rethrow;
        }
      } finally {
        // Apa pun hasilnya: keluarkan akun baru dari aplikasi kedua.
        // Sesi admin di aplikasi utama tidak terganggu.
        await authKedua.signOut();
      }
      // Galat dari sistem login (email sudah dipakai, dll): terjemahkan ke bahasa Indonesia.
    } on FirebaseAuthException catch (e) {
      throw GalatLayanan(_terjemahAuth(e.code));
      // Galat dari database: tampilkan pesan gagal menyimpan profil.
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal menyimpan profil: ${e.message}');
    }
  }
}