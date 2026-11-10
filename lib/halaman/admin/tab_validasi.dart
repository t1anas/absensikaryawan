import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../../layanan/dokumen.dart';
import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_pengajuan.dart';
import '../../layanan/layanan_pengguna.dart';
import '../../layanan/layanan_profil.dart';
import '../../util/format.dart';
import '../karyawan/komponen.dart';
import 'halaman_detail_validasi.dart';

class TabValidasi extends StatefulWidget {
  const TabValidasi({super.key});

  @override
  State<TabValidasi> createState() => _TabValidasiState();
}

class _TabValidasiState extends State<TabValidasi> {
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _latar = Color(0xFFF4F6FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);
  static const _merah = Color(0xFFB91C1C);

  /// 'semua' = menunggu + disetujui + ditolak sekaligus (default).
  static const _labelStatus = {
    'semua': 'Semua',
    'menunggu': 'Menunggu',
    'disetujui': 'Disetujui',
    'ditolak': 'Ditolak',
  };

  /// Warna badge per jenis pengajuan: (latar, teks).
  static const _warnaJenis = {
    'cuti': (Color(0xFFE3F4EE), Color(0xFF0B5D52)),
    'sakit': (Color(0xFFFEE2E2), Color(0xFFB91C1C)),
    'izin': (Color(0xFFFEF3C7), Color(0xFF92400E)),
    'dinas_luar': (Color(0xFFDBEAFE), Color(0xFF1D4ED8)),
    'lembur': (Color(0xFFEDE9FE), Color(0xFF6D28D9)),
  };

  late final Stream<List<Dokumen>> _pengajuan =
  LayananPengajuan.semuaUntukAdmin();
  late final Stream<List<Dokumen>> _pengguna =
  LayananPengguna.semuaUrutNama();

  final _cariCtrl = TextEditingController();

  String _filter = 'semua'; // filter status
  String _cari = '';
  bool _tampilCari = false;
  final Set<String> _sibuk = {};

  @override
  void dispose() {
    _cariCtrl.dispose();
    super.dispose();
  }

  void _info(String pesan) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  String _namaJenis(String jenis) => namaJenisPengajuan[jenis] ?? jenis;

  String _waktu(Dokumen p) {
    try {
      if (p.data['jenis'] == 'lembur') {
        return '${tanggalSingkat(DateTime.parse('${p.data['tanggal_mulai']}'))}'
            ' · ${p.data['jam_mulai']}–${p.data['jam_selesai']}';
      }
      return rentangTanggal(
        '${p.data['tanggal_mulai']}',
        '${p.data['tanggal_selesai']}',
      );
    } catch (_) {
      return '';
    }
  }

  /// "3 Hari" untuk cuti/sakit/izin/dinas, "2 Jam" untuk lembur.
  String _durasi(Dokumen p) {
    try {
      if (p.data['jenis'] == 'lembur') {
        int menit(String s) {
          final bagian = s.split(':');
          return int.parse(bagian[0]) * 60 + int.parse(bagian[1]);
        }

        final total = menit('${p.data['jam_selesai']}') -
            menit('${p.data['jam_mulai']}');
        if (total <= 0) return '';
        final jam = total ~/ 60;
        final sisa = total % 60;
        if (jam == 0) return '$sisa Menit';
        return sisa == 0 ? '$jam Jam' : '$jam Jam $sisa Menit';
      }
      final mulai = DateTime.parse('${p.data['tanggal_mulai']}');
      final selesai = DateTime.parse('${p.data['tanggal_selesai']}');
      return '${selesai.difference(mulai).inDays + 1} Hari';
    } catch (_) {
      return '';
    }
  }

  String _tanggalCap(dynamic v) {
    if (v is! Timestamp) return '';
    return tanggalSingkat(v.toDate());
  }

  Future<void> _putuskan(Dokumen p, String nama, bool setuju) async {
    final jenis = _namaJenis('${p.data['jenis']}');
    final ya = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(setuju ? 'Setujui pengajuan?' : 'Tolak pengajuan?'),
        content: Text('$jenis · $nama\n${_waktu(p)}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: setuju ? _hijau : _merah,
            ),
            child: Text(setuju ? 'Setujui' : 'Tolak'),
          ),
        ],
      ),
    );
    if (ya != true) return;

    setState(() => _sibuk.add(p.id));
    try {
      await LayananPengajuan.putuskan(p.id, setuju: setuju);
      _info(setuju ? 'Pengajuan disetujui.' : 'Pengajuan ditolak.');
    } on GalatLayanan catch (e) {
      _info(e.pesan);
    } finally {
      if (mounted) setState(() => _sibuk.remove(p.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _latar,
      body: SafeArea(
        child: StreamBuilder<List<Dokumen>>(
          stream: _pengguna,
          builder: (context, snapPengguna) {
            final pengguna = <String, Map<String, dynamic>>{
              for (final d in snapPengguna.data ?? const <Dokumen>[])
                d.id: d.data,
            };

            return StreamBuilder<List<Dokumen>>(
              stream: _pengajuan,
              builder: (context, snap) {
                if (snap.hasError) {
                  return const Center(child: Text('Gagal memuat data.'));
                }
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                return _isi(snap.data!, pengguna);
              },
            );
          },
        ),
      ),
    );
  }

  Widget _isi(List<Dokumen> semua, Map<String, Map<String, dynamic>> pengguna) {
    int hitung(String s) => s == 'semua'
        ? semua.length
        : semua.where((d) => d.data['status'] == s).length;
    final jumlahMenunggu = hitung('menunggu');

    final q = _cari.trim().toLowerCase();
    var daftar = semua.where((d) {
      if (_filter != 'semua' && d.data['status'] != _filter) return false;
      if (q.isNotEmpty) {
        final nama =
        '${pengguna['${d.data['id_pengguna']}']?['nama'] ?? ''}'
            .toLowerCase();
        final ket = '${d.data['keterangan'] ?? ''}'.toLowerCase();
        if (!nama.contains(q) && !ket.contains(q)) return false;
      }
      return true;
    }).toList();

    // Di tab "Semua", yang masih menunggu ditaruh paling atas
    // supaya admin langsung melihat yang perlu diputuskan.
    if (_filter == 'semua') {
      final menunggu = daftar.where((d) => d.data['status'] == 'menunggu');
      final lain = daftar.where((d) => d.data['status'] != 'menunggu');
      daftar = [...menunggu, ...lain];
    }

    final adaFilter = _filter != 'semua' || q.isNotEmpty;
    final pesanKosong = !adaFilter
        ? 'Belum ada pengajuan.'
        : 'Tidak ada pengajuan yang cocok dengan filter.';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        // Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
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
                    'Validasi Pengajuan',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: _teks,
                    ),
                  ),
                  if (jumlahMenunggu > 0) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _hijauMuda,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$jumlahMenunggu Menunggu',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _hijau,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Material(
              color: Colors.white,
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: 'Cari',
                icon: Icon(
                  _tampilCari ? Icons.close : Icons.search,
                  color: _teks,
                ),
                onPressed: () => setState(() {
                  _tampilCari = !_tampilCari;
                  if (!_tampilCari) {
                    _cari = '';
                    _cariCtrl.clear();
                  }
                }),
              ),
            ),
          ],
        ),

        if (_tampilCari) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _cariCtrl,
            autofocus: true,
            onChanged: (v) => setState(() => _cari = v),
            decoration: InputDecoration(
              hintText: 'Cari nama karyawan atau alasan',
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],

        const SizedBox(height: 14),

        // Tab status
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final s in _labelStatus.keys) ...[
                _chip(s, hitung(s)),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),

        const SizedBox(height: 14),

        if (daftar.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: Text(
                pesanKosong,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _teksPudar),
              ),
            ),
          )
        else
          for (final p in daftar)
            _kartu(p, pengguna['${p.data['id_pengguna']}'] ?? const {}, pengguna),
      ],
    );
  }

  Widget _chip(String status, int jumlah) {
    final dipilih = _filter == status;
    return GestureDetector(
      onTap: () => setState(() => _filter = status),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: dipilih ? _hijau : Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            Text(
              _labelStatus[status]!,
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

  Widget _badgeJenis(String jenis) {
    final w = _warnaJenis[jenis] ?? (_hijauMuda, _hijau);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: w.$1,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        _namaJenis(jenis),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: w.$2,
        ),
      ),
    );
  }

  Future<void> _bukaDetail(
      Dokumen p,
      Map<String, Map<String, dynamic>> semuaPengguna,
      ) async {
    final pesan = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            HalamanDetailValidasi(pengajuan: p, pengguna: semuaPengguna),
      ),
    );
    if (pesan != null) _info(pesan);
  }

  Widget _kartu(
      Dokumen p,
      Map<String, dynamic> pengguna,
      Map<String, Map<String, dynamic>> semuaPengguna,
      ) {
    final nama = '${pengguna['nama'] ?? 'Karyawan tidak dikenal'}';
    final jenis = '${p.data['jenis']}';
    final status = '${p.data['status']}';
    final keterangan = '${p.data['keterangan'] ?? ''}'.trim();
    final foto = LayananProfil.fotoDari(pengguna);
    final sibuk = _sibuk.contains(p.id);
    final diajukan = _tanggalCap(p.data['dibuat_pada']);
    final diputuskan = _tanggalCap(p.data['diputuskan_pada']);
    final durasi = _durasi(p);

    Widget aksi;
    if (sibuk) {
      aksi = const Center(
        child: Padding(
          padding: EdgeInsets.all(6),
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    } else if (status == 'menunggu') {
      aksi = Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _putuskan(p, nama, false),
              icon: const Icon(Icons.close, size: 18),
              label: const Text('Tolak'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _merah,
                backgroundColor: const Color(0xFFFEF2F2),
                minimumSize: const Size.fromHeight(44),
                side: const BorderSide(color: Color(0xFFF3C6C6)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: () => _putuskan(p, nama, true),
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Setujui'),
              style: FilledButton.styleFrom(
                backgroundColor: _hijau,
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      );
    } else {
      final setujuiLagi = status == 'ditolak';
      aksi = Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () => _putuskan(p, nama, setujuiLagi),
          child: Text(
            setujuiLagi ? 'Ubah menjadi Disetujui' : 'Ubah menjadi Ditolak',
            style: TextStyle(
              fontSize: 12.5,
              color: setujuiLagi ? _hijau : _merah,
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _bukaDetail(p, semuaPengguna),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar, nama, badge tipe
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: _hijauMuda,
                      backgroundImage: foto,
                      child: foto == null
                          ? Text(
                        nama.isEmpty ? '?' : nama[0].toUpperCase(),
                        style: const TextStyle(
                          color: _hijau,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        nama,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: _teks,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _badgeJenis(jenis),
                  ],
                ),
                const SizedBox(height: 12),

                // Tanggal + durasi
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F7F5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 14,
                            color: _hijau,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              _waktu(p),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _hijau,
                              ),
                            ),
                          ),
                          if (durasi.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                durasi,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: _teksPudar,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (keterangan.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          '"$keterangan"',
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            fontStyle: FontStyle.italic,
                            color: _teks,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Info waktu + status
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        [
                          if (diajukan.isNotEmpty) 'Diajukan $diajukan',
                          if (diputuskan.isNotEmpty) 'Diputuskan $diputuskan',
                        ].join(' · '),
                        style: const TextStyle(fontSize: 11.5, color: _teksPudar),
                      ),
                    ),
                    if (status != 'menunggu') ChipStatus(status: status),
                  ],
                ),
                const SizedBox(height: 10),
                aksi,
              ],
            ),
          ),
        ),
      ),
    );
  }
}