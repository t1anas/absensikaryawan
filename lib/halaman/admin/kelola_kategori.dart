import 'package:flutter/material.dart';

import '../../layanan/dokumen.dart';
import '../../layanan/layanan_kategori.dart';
import '../../util/format.dart';
import 'form_kategori.dart';

class KelolaKategori extends StatelessWidget {
  const KelolaKategori({super.key});

  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _latar = Color(0xFFF4F6FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _latar,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _hijau,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const FormKategori()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Tambah Kategori'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // ---------- Header ----------
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, color: _teks),
                  ),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kategori Pekerjaan',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: _teks,
                          ),
                        ),
                        Text(
                          'Atur jam kerja dan gaji per jam',
                          style: TextStyle(fontSize: 12, color: _teksPudar),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ---------- Isi ----------
            Expanded(
              child: StreamBuilder<List<Dokumen>>(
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
                  final jumlahAktif =
                      dokumen.where((d) => d.data['aktif'] == true).length;

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                    children: [
                      Row(
                        children: [
                          _label('${dokumen.length} kategori', true),
                          const SizedBox(width: 6),
                          _label('$jumlahAktif aktif', false),
                        ],
                      ),
                      const SizedBox(height: 12),
                      for (final d in dokumen) _kartu(context, d),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _label(String teks, bool sorot) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: sorot ? _hijauMuda : Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        teks,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: sorot ? FontWeight.w700 : FontWeight.w500,
          color: sorot ? _hijau : _teks,
        ),
      ),
    );
  }

  Widget _kartu(BuildContext context, Dokumen d) {
    final data = d.data;
    final aktif = data['aktif'] == true;

    return Opacity(
      opacity: aktif ? 1 : 0.6,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => FormKategori(id: d.id, data: data),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Text(
                              '${data['nama'] ?? d.id}',
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: _teks,
                              ),
                            ),
                            if (!aktif)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFEEF0F4),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'Nonaktif',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: _teksPudar,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Row(
                          children: [
                            const Icon(
                              Icons.schedule,
                              size: 14,
                              color: _teksPudar,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '${data['jam_masuk']} – ${data['jam_pulang']}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: _teksPudar,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Transform.scale(
                        scale: 0.85,
                        alignment: Alignment.centerRight,
                        child: Switch(
                          materialTapTargetSize:
                          MaterialTapTargetSize.shrinkWrap,
                          value: aktif,
                          thumbColor: WidgetStateProperty.all(Colors.white),
                          trackColor: WidgetStateProperty.resolveWith(
                                (states) => states.contains(WidgetState.selected)
                                ? _hijau
                                : const Color(0xFFD1D5DB),
                          ),
                          trackOutlineColor:
                          WidgetStateProperty.all(Colors.transparent),
                          onChanged: (v) =>
                              LayananKategori.setAktif(d.id, v),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: rupiah(data['gaji_per_jam'] ?? 0),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: aktif ? _hijau : _teksPudar,
                              ),
                            ),
                            const TextSpan(
                              text: ' /jam',
                              style: TextStyle(
                                fontSize: 11,
                                color: _teksPudar,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}