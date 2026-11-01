import 'package:flutter/material.dart';

import '../../layanan/dokumen.dart';
import '../../layanan/layanan_kategori.dart';
import '../../util/format.dart';
import 'form_kategori.dart';

class KelolaKategori extends StatelessWidget {
  const KelolaKategori({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kategori Pekerjaan')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const FormKategori()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
      ),
      body: StreamBuilder<List<Dokumen>>(
        stream: LayananKategori.semuaUrutNama(),
        builder: (context, snap) {
          if (snap.hasError) {
            return const Center(child: Text('Gagal memuat data.'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final dokumen = snap.data!;
          if (dokumen.isEmpty) {
            return const Center(child: Text('Belum ada kategori.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.only(bottom: 88),
            itemCount: dokumen.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final d = dokumen[i];
              final data = d.data;
              return ListTile(
                title: Text('${data['nama'] ?? d.id}'),
                subtitle: Text(
                  '${data['jam_masuk']} – ${data['jam_pulang']}'
                      ' · batas terlambat ${data['batas_terlambat']}\n'
                      '${rupiah(data['gaji_per_jam'] ?? 0)} / jam',
                ),
                isThreeLine: true,
                trailing: Switch(
                  value: data['aktif'] == true,
                  onChanged: (v) => LayananKategori.setAktif(d.id, v),
                ),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => FormKategori(id: d.id, data: data),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}