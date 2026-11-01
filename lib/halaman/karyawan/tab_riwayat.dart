import 'package:flutter/material.dart';

import '../../layanan/dokumen.dart';
import '../../layanan/layanan_absensi.dart';
import '../../layanan/layanan_pengajuan.dart';
import '../../layanan/layanan_sesi.dart';
import '../../util/format.dart';
import 'komponen.dart';

class TabRiwayat extends StatefulWidget {
  const TabRiwayat({super.key, this.muatUlang = 0});

  /// Naik setiap kali tab dibuka, supaya data dimuat ulang.
  final int muatUlang;

  @override
  State<TabRiwayat> createState() => _TabRiwayatState();
}

class _TabRiwayatState extends State<TabRiwayat> {
  final String _uid = LayananSesi.uidSaya ?? '';
  late DateTime _bulan;
  late Future<Map<String, StatusAbsensi>> _absensi;
  late final Stream<List<Dokumen>> _streamPengajuan;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _bulan = DateTime(n.year, n.month);
    _absensi = LayananAbsensi.bulanSekali(_uid, _bulan);
    _streamPengajuan = LayananPengajuan.semua(_uid);
  }

  @override
  void didUpdateWidget(covariant TabRiwayat lama) {
    super.didUpdateWidget(lama);
    if (lama.muatUlang != widget.muatUlang) {
      // PERBAIKAN: langsung assign (build otomatis jalan setelah ini),
      // tanpa setState yang mengembalikan Future.
      _absensi = LayananAbsensi.bulanSekali(_uid, _bulan);
    }
  }

  void _gantiBulan(DateTime bulan) {
    setState(() {
      _bulan = bulan;
      _absensi = LayananAbsensi.bulanSekali(_uid, bulan);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: latarHalaman,
      body: Column(
        children: [
          HeaderHalaman(judul: 'Riwayat', subjudul: bulanTahun(_bulan)),
          Expanded(
            child: StreamBuilder<List<Dokumen>>(
              stream: _streamPengajuan,
              builder: (context, snapPengajuan) {
                final pengajuan = snapPengajuan.data ?? const <Dokumen>[];

                return FutureBuilder<Map<String, StatusAbsensi>>(
                  future: _absensi,
                  builder: (context, snapAbsensi) {
                    final absensi =
                        snapAbsensi.data ?? const <String, StatusAbsensi>{};

                    return ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        PilihBulan(bulan: _bulan, berubah: _gantiBulan),
                        const SizedBox(height: 8),
                        if (snapAbsensi.hasError || snapPengajuan.hasError)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 8),
                            child: Text(
                              'Gagal memuat sebagian data riwayat.',
                              style: TextStyle(color: Colors.red, fontSize: 12),
                            ),
                          ),
                        _KartuAbsensi(
                          bulan: _bulan,
                          absensi: absensi,
                          pengajuan: pengajuan,
                          memuat: snapAbsensi.connectionState !=
                              ConnectionState.done,
                        ),
                        const SizedBox(height: 12),
                        _KartuStatusPengajuan(pengajuan: pengajuan),
                      ],
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _KartuAbsensi extends StatelessWidget {
  const _KartuAbsensi({
    required this.bulan,
    required this.absensi,
    required this.pengajuan,
    required this.memuat,
  });

  final DateTime bulan;
  final Map<String, StatusAbsensi> absensi;
  final List<Dokumen> pengajuan;
  final bool memuat;

  Widget _sel(
      String teks, {
        int flex = 1,
        Color? warna,
        FontWeight? berat,
      }) {
    return Expanded(
      flex: flex,
      child: Text(
        teks,
        style: TextStyle(fontSize: 12, color: warna, fontWeight: berat),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    final hariIni = DateTime(n.year, n.month, n.day);
    final bulanIni = bulan.year == n.year && bulan.month == n.month;
    final akhir = bulanIni ? hariIni : DateTime(bulan.year, bulan.month + 1, 0);

    final baris = <Widget>[];
    for (var d = akhir;
    d.month == bulan.month;
    d = DateTime(d.year, d.month, d.day - 1)) {
      if (d.weekday > DateTime.friday) continue;

      final a = absensi[kunciTanggal(d)];
      String masuk;
      String pulang;
      Color? warnaMasuk;
      Color? warnaPulang;
      FontWeight? berat;

      if (a?.masuk != null) {
        masuk = jamDariWaktu(a!.masuk!);
        pulang = a.pulang == null ? '--:--' : jamDariWaktu(a.pulang!);
        if (a.terlambat) warnaMasuk = const Color(0xFF92400E);
      } else {
        final p = LayananPengajuan.menutupi(pengajuan, d, 'disetujui');
        if (p != null) {
          final nama = namaJenisPengajuan['${p.data['jenis']}'] ?? 'Izin';
          masuk = nama;
          pulang = nama;
          warnaMasuk = warnaRedup;
          warnaPulang = warnaRedup;
        } else if (d == hariIni) {
          masuk = '--:--';
          pulang = '--:--';
          warnaMasuk = warnaRedup;
          warnaPulang = warnaRedup;
        } else {
          masuk = 'Alpa';
          pulang = 'Alpa';
          warnaMasuk = const Color(0xFF991B1B);
          warnaPulang = const Color(0xFF991B1B);
          berat = FontWeight.w600;
        }
      }

      baris.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 8),
          child: Row(
            children: [
              _sel(tanggalRingkas(d), flex: 3, berat: FontWeight.w600),
              _sel(masuk, flex: 2, warna: warnaMasuk, berat: berat),
              _sel(pulang, flex: 2, warna: warnaPulang, berat: berat),
            ],
          ),
        ),
      );
      baris.add(const Divider(height: 1, color: Color(0xFFE2E8F0)));
    }

    return KartuPutih(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Absensi', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 8),
            decoration: BoxDecoration(
              color: latarHalaman,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                _sel('Tanggal', flex: 3, warna: warnaRedup),
                _sel('Masuk', flex: 2, warna: warnaRedup),
                _sel('Pulang', flex: 2, warna: warnaRedup),
              ],
            ),
          ),
          if (memuat)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (baris.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(
                child: Text(
                  'Belum ada data pada bulan ini.',
                  style: TextStyle(color: warnaRedup),
                ),
              ),
            )
          else
            ...baris,
        ],
      ),
    );
  }
}

class _KartuStatusPengajuan extends StatelessWidget {
  const _KartuStatusPengajuan({required this.pengajuan});

  final List<Dokumen> pengajuan;

  String _keterangan(Dokumen p) {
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

  @override
  Widget build(BuildContext context) {
    return KartuPutih(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Status Pengajuan',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          if (pengajuan.isEmpty)
            const Text(
              'Belum ada pengajuan.',
              style: TextStyle(color: warnaRedup),
            )
          else
            for (final p in pengajuan.take(15)) ...[
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            namaJenisPengajuan['${p.data['jenis']}'] ??
                                '${p.data['jenis']}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _keterangan(p),
                            style: const TextStyle(
                              fontSize: 12,
                              color: warnaRedup,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ChipStatus(status: '${p.data['status']}'),
                  ],
                ),
              ),
              const Divider(height: 1, color: Color(0xFFE2E8F0)),
            ],
        ],
      ),
    );
  }
}