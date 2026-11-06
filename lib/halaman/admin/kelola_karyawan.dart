import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../layanan/dokumen.dart';
import '../../layanan/layanan_kategori.dart';
import '../../layanan/layanan_pengguna.dart';
import '../../layanan/layanan_profil.dart';
import '../../layanan/layanan_sesi.dart';
import 'form_edit_karyawan.dart';
import 'form_karyawan.dart';

enum _FilterStatus { semua, aktif, nonaktif }

class KelolaKaryawan extends StatefulWidget {
  const KelolaKaryawan({super.key});

  @override
  State<KelolaKaryawan> createState() => _KelolaKaryawanState();
}

class _KelolaKaryawanState extends State<KelolaKaryawan> {
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _latar = Color(0xFFF4F6FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);
  static const _perHalaman = 5;

  String _kata = '';
  _FilterStatus _status = _FilterStatus.semua;
  String _peran = 'semua'; // semua | admin | karyawan
  int _tampil = _perHalaman;

  @override
  Widget build(BuildContext context) {
    final uidSaya = LayananSesi.uidSaya;

    return Scaffold(
      backgroundColor: _latar,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _hijau,
        foregroundColor: Colors.white,
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const FormKaryawan()),
        ),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Tambah Karyawan'),
      ),
      body: SafeArea(
        child: StreamBuilder<List<Dokumen>>(
          stream: LayananKategori.semua(),
          builder: (context, snapKategori) {
            final namaKategori = <String, String>{};
            final shiftKategori = <String, String>{};
            for (final d in snapKategori.data ?? const <Dokumen>[]) {
              namaKategori[d.id] = '${d.data['nama'] ?? d.id}';
              final masuk = d.data['jam_masuk'];
              final pulang = d.data['jam_pulang'];
              if (masuk != null && pulang != null) {
                shiftKategori[d.id] = '$masuk – $pulang';
              }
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
                return _isi(snap.data!, namaKategori, shiftKategori, uidSaya);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _isi(
      List<Dokumen> semua,
      Map<String, String> namaKategori,
      Map<String, String> shiftKategori,
      String? uidSaya,
      ) {
    final total = semua.length;
    final jumlahAktif = semua.where((d) => d.data['aktif'] == true).length;
    final jumlahNon = total - jumlahAktif;

    final hasil = semua.where((d) {
      final data = d.data;
      final aktif = data['aktif'] == true;
      if (_status == _FilterStatus.aktif && !aktif) return false;
      if (_status == _FilterStatus.nonaktif && aktif) return false;
      if (_peran != 'semua' && '${data['peran']}' != _peran) return false;
      if (_kata.isNotEmpty) {
        final kategori =
            namaKategori[data['id_kategori']] ?? '${data['id_kategori'] ?? ''}';
        final gabung = '${data['nama'] ?? ''} ${data['email'] ?? ''} '
            '${data['nip'] ?? ''} $kategori'
            .toLowerCase();
        if (!gabung.contains(_kata)) return false;
      }
      return true;
    }).toList();

    final terlihat = hasil.take(_tampil).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      children: [
        // ---------- Header ----------
        const Text(
          'PORTAL ADMIN',
          style: TextStyle(
            fontSize: 11,
            letterSpacing: 1,
            color: _teksPudar,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 2),
        const Text(
          'Kelola Akun Karyawan',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: _teks,
          ),
        ),
        const SizedBox(height: 16),

        // ---------- Pencarian + Filter ----------
        Row(
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TextField(
                  onChanged: (v) => setState(() {
                    _kata = v.trim().toLowerCase();
                    _tampil = _perHalaman;
                  }),
                  decoration: const InputDecoration(
                    hintText: 'Cari nama, NIP, atau email...',
                    hintStyle: TextStyle(fontSize: 13, color: _teksPudar),
                    prefixIcon: Icon(Icons.search, color: _teksPudar),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            InkWell(
              onTap: _bukaFilter,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                decoration: BoxDecoration(
                  color: _peran == 'semua' ? Colors.white : _hijauMuda,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.tune, size: 18, color: _teks),
                    SizedBox(width: 6),
                    Text(
                      'Filter',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _teks,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // ---------- Chip status ----------
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _chip('Semua', total, _FilterStatus.semua, null),
              const SizedBox(width: 8),
              _chip('Aktif', jumlahAktif, _FilterStatus.aktif,
                  const Color(0xFF22C55E)),
              const SizedBox(width: 8),
              _chip('Nonaktif', jumlahNon, _FilterStatus.nonaktif,
                  const Color(0xFF9CA3AF)),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ---------- Daftar ----------
        if (hasil.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'Tidak ada karyawan yang cocok.',
                style: TextStyle(color: _teksPudar),
              ),
            ),
          )
        else
          for (final d in terlihat) _kartuKaryawan(d, namaKategori, shiftKategori, uidSaya),

        if (hasil.isNotEmpty) ...[
          const SizedBox(height: 4),
          Center(
            child: Text(
              'Menampilkan ${terlihat.length} dari ${hasil.length} karyawan',
              style: const TextStyle(fontSize: 12, color: _teksPudar),
            ),
          ),
          if (terlihat.length < hasil.length)
            Center(
              child: TextButton.icon(
                onPressed: () => setState(() => _tampil += _perHalaman),
                icon: const Icon(Icons.expand_more, color: _hijau),
                label: const Text(
                  'Muat Karyawan Lainnya',
                  style: TextStyle(color: _hijau, fontWeight: FontWeight.w600),
                ),
              ),
            ),
        ],
      ],
    );
  }

  // ======================= Komponen =======================

  Widget _chip(String label, int jumlah, _FilterStatus nilai, Color? titik) {
    final dipilih = _status == nilai;
    return GestureDetector(
      onTap: () => setState(() {
        _status = nilai;
        _tampil = _perHalaman;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: dipilih ? _hijau : Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            if (titik != null) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: titik, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: dipilih ? Colors.white : _teks,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$jumlah',
              style: TextStyle(
                fontSize: 12,
                color: dipilih ? Colors.white70 : _teksPudar,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kartuKaryawan(
      Dokumen d,
      Map<String, String> namaKategori,
      Map<String, String> shiftKategori,
      String? uidSaya,
      ) {
    final data = d.data;
    final nama = '${data['nama'] ?? '-'}';
    final email = '${data['email'] ?? ''}';
    final peran = '${data['peran'] ?? ''}';
    final aktif = data['aktif'] == true;
    final diriSendiri = d.id == uidSaya;
    final kategori =
        namaKategori[data['id_kategori']] ?? '${data['id_kategori'] ?? '-'}';
    final nip = '${data['nip'] ?? ''}'.trim();
    final foto = LayananProfil.fotoDari(data);
    // Shift mengikuti kategori pekerjaan karyawan.
    final shift = shiftKategori['${data['id_kategori']}'] ?? '';
    final bergabung = _tanggal(data['dibuat_pada']);
    final info = shift.isNotEmpty
        ? 'Shift $shift'
        : (bergabung.isEmpty ? '' : 'Bergabung $bergabung');

    return GestureDetector(
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FormEditKaryawan(id: d.id, data: data),
          ),
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: _hijauMuda,
                        backgroundImage: foto,
                        child: foto == null
                            ? Text(
                          nama.isEmpty ? '?' : nama[0].toUpperCase(),
                          style: const TextStyle(
                            color: _hijau,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        )
                            : null,
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: aktif
                                ? const Color(0xFF22C55E)
                                : const Color(0xFF9CA3AF),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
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
                              diriSendiri ? '$nama (Anda)' : nama,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _teks,
                              ),
                            ),
                            _badge(aktif),
                          ],
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '$kategori • $peran',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _hijau,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          nip.isEmpty ? email : 'NIP: $nip  •  $email',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: _teksPudar),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              const Divider(height: 1, color: Color(0xFFEDEFF5)),
              const SizedBox(height: 4),
              Row(
                children: [
                  if (info.isNotEmpty) ...[
                    Icon(
                      shift.isNotEmpty
                          ? Icons.schedule
                          : Icons.calendar_today_outlined,
                      size: 14,
                      color: _teksPudar,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        info,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: _teksPudar),
                      ),
                    ),
                  ] else
                    const Spacer(),
                  const Text(
                    'Status Akun',
                    style: TextStyle(fontSize: 12, color: _teksPudar),
                  ),
                  const SizedBox(width: 6),
                  Transform.scale(
                    scale: 0.85,
                    child: Switch(
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      value: aktif,
                      thumbColor: WidgetStateProperty.all(Colors.white),
                      trackColor: WidgetStateProperty.resolveWith(
                            (states) => states.contains(WidgetState.selected)
                            ? _hijau
                            : const Color(0xFFD1D5DB),
                      ),
                      trackOutlineColor:
                      WidgetStateProperty.all(Colors.transparent),
                      // Admin tidak boleh menonaktifkan akunnya sendiri.
                      onChanged: diriSendiri
                          ? null
                          : (v) => LayananPengguna.setAktif(d.id, v),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ));
  }

  String _tanggal(dynamic v) {
    if (v is! Timestamp) return '';
    const bulan = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final t = v.toDate();
    return '${t.day} ${bulan[t.month - 1]} ${t.year}';
  }

  Widget _badge(bool aktif) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: aktif ? _hijauMuda : const Color(0xFFE6EAF5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        aktif ? 'AKTIF' : 'NONAKTIF',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: aktif ? _hijau : const Color(0xFF4B5C8A),
        ),
      ),
    );
  }

  void _bukaFilter() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        Widget pilihan(String label, String nilai) {
          return ChoiceChip(
            label: Text(label),
            selected: _peran == nilai,
            selectedColor: _hijauMuda,
            onSelected: (_) {
              setState(() {
                _peran = nilai;
                _tampil = _perHalaman;
              });
              Navigator.pop(ctx);
            },
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Filter berdasarkan peran',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  pilihan('Semua', 'semua'),
                  pilihan('Admin', 'admin'),
                  pilihan('Karyawan', 'karyawan'),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}