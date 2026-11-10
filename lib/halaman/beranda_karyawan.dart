import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../layanan/layanan_absensi.dart';
import '../layanan/layanan_kategori.dart';
import '../layanan/layanan_pengajuan.dart';
import '../layanan/layanan_sesi.dart';
import '../util/format.dart';
import 'karyawan/halaman_scan.dart';
import 'karyawan/komponen.dart';
import 'karyawan/ringkasan_beranda.dart';
import 'karyawan/tab_gaji.dart';
import 'karyawan/tab_pengajuan.dart';
import 'karyawan/tab_profil.dart';
import 'karyawan/tab_riwayat.dart';

class BerandaKaryawan extends StatefulWidget {
  const BerandaKaryawan({super.key, required this.profil});

  final Map<String, dynamic> profil;

  @override
  State<BerandaKaryawan> createState() => _BerandaKaryawanState();
}

class _BerandaKaryawanState extends State<BerandaKaryawan> {
  /// Tab yang terkunci sebelum absen: 2 = Riwayat, 3 = Gaji.
  static const _tabTerkunci = {2, 3};

  int _tab = 0;
  int _muatBeranda = 0;
  int _muatRiwayat = 0;
  int _muatGaji = 0;

  late final DateTime _hari = DateTime.now();
  late final String _uid = LayananSesi.uidSaya ?? '';
  late final Stream<StatusAbsensi> _absen =
  LayananAbsensi.hariIni(_uid, _hari);
  late final Stream<bool> _cuti =
  LayananPengajuan.sedangCutiStream(_uid, kunciTanggal(_hari));

  bool _terbuka = true; // diperbarui di build()

  void _pilihTab(int i, {bool paksa = false}) {
    if (!paksa && !_terbuka && _tabTerkunci.contains(i)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(
          content: Text('Silakan absen masuk terlebih dahulu.'),
        ));
      return;
    }
    setState(() {
      _tab = i;
      if (i == 0) _muatBeranda++;
      if (i == 2) _muatRiwayat++;
      if (i == 3) _muatGaji++;
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<StatusAbsensi>(
      stream: _absen,
      builder: (context, snapAbsen) {
        return StreamBuilder<bool>(
          stream: _cuti,
          builder: (context, snapCuti) {
            final cuti = snapCuti.data ?? false;
            final sudahAbsen = snapAbsen.data?.masuk != null;
            final hariKerja = _hari.weekday <= DateTime.friday;
            final selesaiMemuat = snapAbsen.hasData && snapCuti.hasData;

            // Terbuka jika: belum selesai memuat (jangan berkedip terkunci),
            // bukan hari kerja, sudah absen, atau sedang cuti disetujui.
            _terbuka = !selesaiMemuat || !hariKerja || sudahAbsen || cuti;

            final halaman = <Widget>[
              _TabBeranda(
                profil: widget.profil,
                bukaPengajuan: () => setState(() => _tab = 1),
                bukaProfil: () => _pilihTab(4),
                muatUlang: _muatBeranda,
                setelahScan: () => setState(() => _muatBeranda++),
                cuti: cuti,
              ),
              // Setelah kirim, tetap boleh melihat Riwayat.
              TabPengajuan(setelahKirim: () => _pilihTab(2, paksa: true)),
              TabRiwayat(muatUlang: _muatRiwayat),
              TabGaji(profil: widget.profil, muatUlang: _muatGaji),
              TabProfil(profil: widget.profil),
            ];

            return Scaffold(
              backgroundColor: latarHalaman,
              body: IndexedStack(index: _tab, children: halaman),
              bottomNavigationBar: NavigationBar(
                selectedIndex: _tab,
                onDestinationSelected: _pilihTab,
                destinations: [
                  const NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home),
                    label: 'Beranda',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.description_outlined),
                    selectedIcon: Icon(Icons.description),
                    label: 'Pengajuan',
                  ),
                  NavigationDestination(
                    icon: Icon(_terbuka ? Icons.history : Icons.lock_outline),
                    label: 'Riwayat',
                  ),
                  NavigationDestination(
                    icon: Icon(_terbuka
                        ? Icons.payments_outlined
                        : Icons.lock_outline),
                    selectedIcon: const Icon(Icons.payments),
                    label: 'Gaji',
                  ),
                  const NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person),
                    label: 'Profil',
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _TabBeranda extends StatelessWidget {
  const _TabBeranda({
    required this.profil,
    required this.bukaPengajuan,
    required this.bukaProfil,
    required this.muatUlang,
    required this.setelahScan,
    required this.cuti,
  });

  final Map<String, dynamic> profil;
  final VoidCallback bukaPengajuan;
  final VoidCallback bukaProfil;
  final int muatUlang;
  final VoidCallback setelahScan;
  final bool cuti;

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
                      _AvatarAkun(
                        profil: profil,
                        bukaProfil: bukaProfil,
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
                    idKategori: '${profil['id_kategori']}',
                    sekarang: sekarang,
                    bukaPengajuan: bukaPengajuan,
                    setelahScan: setelahScan,
                    cuti: cuti,
                  ),
                  const SizedBox(height: 12),
                  RingkasanBeranda(uid: uid, muatUlang: muatUlang),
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

/// Avatar inisial di kanan atas. Diklik -> dropdown berisi nama, jabatan,
/// Pengaturan akun, dan Logout.
class _AvatarAkun extends StatelessWidget {
  const _AvatarAkun({required this.profil, required this.bukaProfil});

  final Map<String, dynamic> profil;
  final VoidCallback bukaProfil;

  static const Color _mintMuda = Color(0xFFCFF5E7);
  static const Color _tealGelap = Color(0xFF0F5E4D);

  Future<void> _logout(BuildContext context) async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        content: const Text('Kamu perlu login lagi untuk memakai aplikasi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (yakin == true) {
      await FirebaseAuth.instance.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, dynamic>?>(
      stream: LayananKategori.satu('${profil['id_kategori']}'),
      builder: (context, snap) {
        final jabatan = '${snap.data?['nama'] ?? ''}';

        return PopupMenuButton<String>(
          tooltip: 'Akun',
          offset: const Offset(0, 48),
          color: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          onSelected: (nilai) {
            if (nilai == 'pengaturan') {
              bukaProfil();
            } else if (nilai == 'logout') {
              _logout(context);
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem<String>(
              enabled: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${profil['nama']}',
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  if (jabatan.isNotEmpty)
                    Text(
                      jabatan,
                      style: const TextStyle(
                        color: Color(0xFF64748B),
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
            const PopupMenuDivider(),
            const PopupMenuItem<String>(
              value: 'pengaturan',
              child: Row(
                children: [
                  Icon(Icons.manage_accounts_outlined, size: 20),
                  SizedBox(width: 10),
                  Text('Pengaturan akun'),
                ],
              ),
            ),
            const PopupMenuItem<String>(
              value: 'logout',
              child: Row(
                children: [
                  Icon(Icons.logout, size: 20, color: Color(0xFFDC2626)),
                  SizedBox(width: 10),
                  Text(
                    'Logout',
                    style: TextStyle(color: Color(0xFFDC2626)),
                  ),
                ],
              ),
            ),
          ],
          child: CircleAvatar(
            radius: 20,
            backgroundColor: _mintMuda,
            child: Text(
              inisialNama('${profil['nama']}'),
              style: const TextStyle(
                color: _tealGelap,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _KartuStatus extends StatelessWidget {
  const _KartuStatus({
    required this.uid,
    required this.idKategori,
    required this.sekarang,
    required this.bukaPengajuan,
    required this.setelahScan,
    required this.cuti,
  });

  final String uid;
  final String idKategori;
  final DateTime sekarang;
  final VoidCallback bukaPengajuan;
  final VoidCallback setelahScan;
  final bool cuti;

  Future<void> _scan(BuildContext context, TahapAbsensi tahap) async {
    final pesan = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => HalamanScan(
          uid: uid,
          idKategori: idKategori,
          tahap: tahap,
        ),
      ),
    );
    if (pesan != null) setelahScan();
    if (pesan != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(pesan)),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return KartuPutih(
      child: StreamBuilder<StatusAbsensi>(
        stream: LayananAbsensi.hariIni(uid, sekarang),
        builder: (context, snap) {
          final status = snap.data;
          final masuk = status?.masuk;
          final pulang = status?.pulang;
          final terlambat = status?.terlambat ?? false;

          final tahap = LayananAbsensi.tahap(sekarang, status, cuti: cuti);
          final bisaScan = tahap == TahapAbsensi.belumMasuk ||
              tahap == TahapAbsensi.belumPulang;

          String? labelTombol;
          String? info;
          switch (tahap) {
            case TahapAbsensi.bukanHariKerja:
              info = 'Hari ini bukan hari kerja.';
            case TahapAbsensi.sedangCuti:
              info = 'Anda sedang cuti/izin yang disetujui.\n'
                  'Absen tidak diperlukan hari ini.';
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
                    style: const TextStyle(color: warnaRedup),
                  ),
                ),
              FilledButton.icon(
                onPressed: bisaScan ? () => _scan(context, tahap) : null,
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

  @override
  Widget build(BuildContext context) {
    return KartuPutih(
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
              style: TextStyle(color: warnaRedup),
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
                        namaJenisPengajuan[jenis] ?? jenis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        keterangan,
                        style: const TextStyle(
                          fontSize: 12,
                          color: warnaRedup,
                        ),
                      ),
                    ],
                  ),
                ),
                ChipStatus(status: '${p['status']}'),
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