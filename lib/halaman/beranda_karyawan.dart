import 'package:flutter/material.dart';

import '../layanan/layanan_absensi.dart';
import '../layanan/layanan_kategori.dart';
import '../layanan/layanan_pengajuan.dart';
import '../layanan/layanan_sesi.dart';
import '../util/format.dart';

const _latar = Color(0xFFF1F5F9);

class BerandaKaryawan extends StatefulWidget {
  const BerandaKaryawan({super.key, required this.profil});

  final Map<String, dynamic> profil;

  @override
  State<BerandaKaryawan> createState() => _BerandaKaryawanState();
}

class _BerandaKaryawanState extends State<BerandaKaryawan> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final halaman = <Widget>[
      _TabBeranda(
        profil: widget.profil,
        bukaPengajuan: () => setState(() => _tab = 1),
      ),
      const _TabSegera(judul: 'Pengajuan'),
      const _TabSegera(judul: 'Riwayat Kehadiran'),
      const _TabSegera(judul: 'Estimasi Gaji'),
    ];

    return Scaffold(
      backgroundColor: _latar,
      body: IndexedStack(index: _tab, children: halaman),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Beranda',
          ),
          NavigationDestination(
            icon: Icon(Icons.description_outlined),
            selectedIcon: Icon(Icons.description),
            label: 'Pengajuan',
          ),
          NavigationDestination(
            icon: Icon(Icons.history),
            label: 'Riwayat',
          ),
          NavigationDestination(
            icon: Icon(Icons.payments_outlined),
            selectedIcon: Icon(Icons.payments),
            label: 'Gaji',
          ),
        ],
      ),
    );
  }
}

class _TabSegera extends StatelessWidget {
  const _TabSegera({required this.judul});

  final String judul;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: Text(
          '$judul\nFitur ini menyusul.',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF64748B)),
        ),
      ),
    );
  }
}

class _TabBeranda extends StatelessWidget {
  const _TabBeranda({required this.profil, required this.bukaPengajuan});

  final Map<String, dynamic> profil;
  final VoidCallback bukaPengajuan;

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.primary;
    final sekarang = DateTime.now();
    final uid = LayananSesi.uidSaya ?? '';
    final namaDepan = '${profil['nama']}'.trim().split(' ').first;

    return SingleChildScrollView(
      child: Stack(
        children: [
          Container(height: 200, color: warna),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tanggalLengkap(sekarang),
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Keluar',
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.logout, color: Colors.white),
                        onPressed: () => LayananSesi.keluar(),
                      ),
                    ],
                  ),
                  Text(
                    'Selamat ${ucapanWaktu(sekarang)}, $namaDepan',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  StreamBuilder<Map<String, dynamic>?>(
                    stream: LayananKategori.satu('${profil['id_kategori']}'),
                    builder: (context, snap) {
                      return Text(
                        '${snap.data?['nama'] ?? ''}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  _KartuStatus(
                    uid: uid,
                    sekarang: sekarang,
                    bukaPengajuan: bukaPengajuan,
                  ),
                  const SizedBox(height: 12),
                  _KartuPengajuan(uid: uid),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KartuPutih extends StatelessWidget {
  const _KartuPutih({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

class _KartuStatus extends StatelessWidget {
  const _KartuStatus({
    required this.uid,
    required this.sekarang,
    required this.bukaPengajuan,
  });

  final String uid;
  final DateTime sekarang;
  final VoidCallback bukaPengajuan;

  @override
  Widget build(BuildContext context) {
    return _KartuPutih(
      child: StreamBuilder<StatusAbsensi>(
        stream: LayananAbsensi.hariIni(uid, sekarang),
        builder: (context, snap) {
          final status = snap.data;
          final masuk = status?.masuk;
          final pulang = status?.pulang;
          final terlambat = status?.terlambat ?? false;

          String? labelTombol;
          String? info;
          switch (LayananAbsensi.tahap(sekarang, status)) {
            case TahapAbsensi.bukanHariKerja:
              info = 'Hari ini bukan hari kerja.';
            case TahapAbsensi.belumMasuk:
              labelTombol = 'Scan QR Absen Masuk';
            case TahapAbsensi.belumPulang:
              labelTombol = 'Scan QR Absen Pulang';
            case TahapAbsensi.selesai:
              info = 'Absensi hari ini sudah lengkap.';
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Status absensi hari ini',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              if (snap.hasError)
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Gagal memuat status absensi.',
                    style: TextStyle(color: Colors.red, fontSize: 12),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _TileWaktu(
                      judul: 'Absen masuk',
                      jam: masuk == null ? '--:--' : jamDariWaktu(masuk),
                      keterangan: masuk == null
                          ? 'Belum absen'
                          : (terlambat ? 'Terlambat' : 'Sudah tercatat'),
                      tercatat: masuk != null,
                      peringatan: terlambat,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _TileWaktu(
                      judul: 'Absen pulang',
                      jam: pulang == null ? '--:--' : jamDariWaktu(pulang),
                      keterangan:
                      pulang == null ? 'Belum absen' : 'Sudah tercatat',
                      tercatat: pulang != null,
                      peringatan: false,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (info != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    info,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF64748B)),
                  ),
                ),
              FilledButton.icon(
                onPressed: labelTombol == null
                    ? null
                    : () => ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Fitur scan menyusul.'),
                  ),
                ),
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(labelTombol ?? 'Scan QR'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: bukaPengajuan,
                icon: const Icon(Icons.description_outlined),
                label: const Text('Form Pengajuan Izin/Dinas'),
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _TileWaktu extends StatelessWidget {
  const _TileWaktu({
    required this.judul,
    required this.jam,
    required this.keterangan,
    required this.tercatat,
    required this.peringatan,
  });

  final String judul;
  final String jam;
  final String keterangan;
  final bool tercatat;
  final bool peringatan;

  @override
  Widget build(BuildContext context) {
    Color latar = const Color(0xFFF1F5F9);
    Color teks = const Color(0xFF64748B);
    if (tercatat) {
      latar = peringatan ? const Color(0xFFFEF3C7) : const Color(0xFFE3F5EA);
      teks = peringatan ? const Color(0xFF92400E) : const Color(0xFF166534);
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(judul, style: TextStyle(fontSize: 12, color: teks)),
          const SizedBox(height: 4),
          Text(
            jam,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: tercatat ? teks : const Color(0xFF94A3B8),
            ),
          ),
          const SizedBox(height: 2),
          Text(keterangan, style: TextStyle(fontSize: 11, color: teks)),
        ],
      ),
    );
  }
}

class _KartuPengajuan extends StatelessWidget {
  const _KartuPengajuan({required this.uid});

  final String uid;

  static const _namaJenis = {
    'cuti': 'Cuti',
    'izin': 'Izin',
    'sakit': 'Sakit',
    'dinas_luar': 'Dinas Luar',
    'lembur': 'Lembur',
  };

  @override
  Widget build(BuildContext context) {
    return _KartuPutih(
      child: StreamBuilder<Map<String, dynamic>?>(
        stream: LayananPengajuan.terakhir(uid),
        builder: (context, snap) {
          final p = snap.data;

          Widget isi;
          if (snap.hasError) {
            isi = const Text(
              'Gagal memuat pengajuan.',
              style: TextStyle(color: Colors.red, fontSize: 12),
            );
          } else if (p == null) {
            isi = const Text(
              'Belum ada pengajuan.',
              style: TextStyle(color: Color(0xFF64748B)),
            );
          } else {
            final jenis = '${p['jenis']}';
            final keterangan = jenis == 'lembur'
                ? '${tanggalSingkat(DateTime.parse('${p['tanggal_mulai']}'))}'
                ' · ${p['jam_mulai']}–${p['jam_selesai']}'
                : rentangTanggal(
              '${p['tanggal_mulai']}',
              '${p['tanggal_selesai']}',
            );
            isi = Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _namaJenis[jenis] ?? jenis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        keterangan,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ),
                _ChipStatus(status: '${p['status']}'),
              ],
            );
          }

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Pengajuan terakhir',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 10),
              isi,
            ],
          );
        },
      ),
    );
  }
}

class _ChipStatus extends StatelessWidget {
  const _ChipStatus({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    String label = 'Menunggu';
    Color latar = const Color(0xFFFEF3C7);
    Color teks = const Color(0xFF92400E);
    if (status == 'disetujui') {
      label = 'Disetujui';
      latar = const Color(0xFFDCFCE7);
      teks = const Color(0xFF166534);
    } else if (status == 'ditolak') {
      label = 'Ditolak';
      latar = const Color(0xFFFEE2E2);
      teks = const Color(0xFF991B1B);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: teks,
        ),
      ),
    );
  }
}