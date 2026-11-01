import 'package:flutter/material.dart';

import '../../layanan/dokumen.dart';
import '../../layanan/layanan_kategori.dart';
import '../../layanan/layanan_pengguna.dart';
import '../../layanan/layanan_sesi.dart';
import 'form_karyawan.dart';

class KelolaKaryawan extends StatelessWidget {
  const KelolaKaryawan({super.key});

  @override
  Widget build(BuildContext context) {
    final uidSaya = LayananSesi.uidSaya;

    return Scaffold(
      appBar: AppBar(title: const Text('Data Karyawan')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const FormKaryawan()),
        ),
        icon: const Icon(Icons.person_add),
        label: const Text('Tambah'),
      ),
      body: StreamBuilder<List<Dokumen>>(
        stream: LayananKategori.semua(),
        builder: (context, snapKategori) {
          final namaKategori = <String, String>{};
          for (final d in snapKategori.data ?? const <Dokumen>[]) {
            namaKategori[d.id] = '${d.data['nama'] ?? d.id}';
          }

          return StreamBuilder<List<Dokumen>>(
            stream: LayananPengguna.semuaUrutNama(),
            builder: (context, snap) {
              if (snap.hasError) {
                return const Center(child: Text('Gagal memuat data.'));
              }
              if (!snap.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final dokumen = snap.data!;
              return ListView.separated(
                padding: const EdgeInsets.only(bottom: 88),
                itemCount: dokumen.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  final d = dokumen[i];
                  final data = d.data;
                  final nama = '${data['nama'] ?? '-'}';
                  final kategori =
                      namaKategori[data['id_kategori']] ?? '${data['id_kategori']}';
                  final diriSendiri = d.id == uidSaya;

                  return ListTile(
                    leading: CircleAvatar(
                      child: Text(nama.isEmpty ? '?' : nama[0].toUpperCase()),
                    ),
                    title: Text(diriSendiri ? '$nama (Anda)' : nama),
                    subtitle: Text(
                      '${data['email']}\n$kategori · ${data['peran']}',
                    ),
                    isThreeLine: true,
                    trailing: Switch(
                      value: data['aktif'] == true,
                      // Admin tidak boleh menonaktifkan akunnya sendiri.
                      onChanged: diriSendiri
                          ? null
                          : (v) => LayananPengguna.setAktif(d.id, v),
                    ),
                  );
                },
              );
            },
          );
        },
      ),
    );
  }
}