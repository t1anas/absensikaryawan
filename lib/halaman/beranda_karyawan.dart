import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class BerandaKaryawan extends StatelessWidget {
  const BerandaKaryawan({super.key, required this.profil});

  final Map<String, dynamic> profil;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Beranda Karyawan'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: Center(child: Text('Halo, ${profil['nama']}')),
    );
  }
}