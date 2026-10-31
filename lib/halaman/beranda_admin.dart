import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class BerandaAdmin extends StatelessWidget {
  const BerandaAdmin({super.key, required this.profil});

  final Map<String, dynamic> profil;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Beranda Admin'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: () => FirebaseAuth.instance.signOut(),
          ),
        ],
      ),
      body: Center(child: Text('Halo, ${profil['nama']} (Admin)')),
    );
  }
}