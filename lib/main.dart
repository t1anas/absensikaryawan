import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'halaman/beranda_admin.dart';
import 'halaman/beranda_karyawan.dart';
import 'halaman/halaman_login.dart';
import 'halaman/halaman_splash.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const AplikasiAbsensi());
}

class AplikasiAbsensi extends StatelessWidget {
  const AplikasiAbsensi({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Absensi Karyawan',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0F766E),
        ).copyWith(primary: const Color(0xFF0F766E)),
      ),
      // Splash 5 detik dulu, baru masuk ke GerbangAuth (login / beranda).
      home: const HalamanSplash(tujuan: GerbangAuth()),
    );
  }
}

class GerbangAuth extends StatelessWidget {
  const GerbangAuth({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapAuth) {
        if (snapAuth.connectionState == ConnectionState.waiting) {
          return const _LayarMemuat();
        }
        final user = snapAuth.data;
        if (user == null) return const HalamanLogin();
        return _PemuatProfil(uid: user.uid);
      },
    );
  }
}

class _PemuatProfil extends StatelessWidget {
  const _PemuatProfil({required this.uid});

  final String uid;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('pengguna')
          .doc(uid)
          .snapshots(includeMetadataChanges: true),
      builder: (context, snap) {
        if (snap.hasError) {
          return const _LayarBermasalah(
            pesan: 'Gagal memuat profil. Periksa koneksi internet Anda.',
          );
        }

        final dokumen = snap.data;
        if (dokumen == null) return const _LayarMemuat();

        if (!dokumen.exists) {
          if (dokumen.metadata.isFromCache) {
            return const _LayarBermasalah(
              pesan: 'Tidak ada koneksi internet. Sambungkan lalu coba lagi.',
            );
          }
          return const _LayarBermasalah(
            pesan: 'Akun Anda belum terdaftar di sistem. Hubungi admin.',
          );
        }

        final profil = dokumen.data()!;
        if (profil['aktif'] != true) {
          return const _LayarBermasalah(
            pesan: 'Akun Anda dinonaktifkan. Hubungi admin.',
          );
        }

        if (profil['peran'] == 'admin') {
          return BerandaAdmin(profil: profil);
        }
        return BerandaKaryawan(profil: profil);
      },
    );
  }
}

class _LayarMemuat extends StatelessWidget {
  const _LayarMemuat();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}

class _LayarBermasalah extends StatelessWidget {
  const _LayarBermasalah({required this.pesan});

  final String pesan;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 56),
              const SizedBox(height: 16),
              Text(pesan, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: () => FirebaseAuth.instance.signOut(),
                child: const Text('Keluar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}