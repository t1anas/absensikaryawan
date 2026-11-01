import 'package:flutter/material.dart';

import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_gaji.dart';
import '../../layanan/layanan_sesi.dart';
import '../../util/format.dart';
import 'komponen.dart';

String _jam(double j) {
  if (j == j.roundToDouble()) return '${j.round()} jam';
  return '${j.toStringAsFixed(1).replaceAll('.', ',')} jam';
}

class TabGaji extends StatefulWidget {
  const TabGaji({super.key, required this.profil, this.muatUlang = 0});

  final Map<String, dynamic> profil;

  /// Naik setiap kali tab dibuka, supaya data dimuat ulang.
  final int muatUlang;

  @override
  State<TabGaji> createState() => _TabGajiState();
}

class _TabGajiState extends State<TabGaji> {
  late DateTime _bulan;
  late Future<RingkasanGaji> _data;

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _bulan = DateTime(n.year, n.month);
    _data = _ambil();
  }

  @override
  void didUpdateWidget(covariant TabGaji lama) {
    super.didUpdateWidget(lama);
    if (lama.muatUlang != widget.muatUlang) {
      // PERBAIKAN: langsung assign (build otomatis jalan setelah ini),
      // tanpa setState yang mengembalikan Future.
      _data = _ambil();
    }
  }

  Future<RingkasanGaji> _ambil() {
    return LayananGaji.hitung(
      uid: LayananSesi.uidSaya ?? '',
      idKategori: '${widget.profil['id_kategori']}',
      bulan: _bulan,
    );
  }

  // PERBAIKAN: pakai kurung kurawal supaya closure setState tidak
  // mengembalikan Future (sebelumnya: setState(() => _data = _ambil())).
  void _muat() {
    setState(() {
      _data = _ambil();
    });
  }

  Future<void> _segarkan() async {
    _muat();
    try {
      await _data;
    } catch (_) {
      // Galat ditampilkan oleh FutureBuilder.
    }
  }

  void _gantiBulan(DateTime bulan) {
    _bulan = bulan;
    _muat();
  }

  @override
  Widget build(BuildContext context) {
    final n = DateTime.now();
    final bulanIni = _bulan.year == n.year && _bulan.month == n.month;

    return Scaffold(
      backgroundColor: latarHalaman,
      body: Column(
        children: [
          HeaderHalaman(
            judul: 'Estimasi Gaji',
            subjudul: bulanIni
                ? '1 – ${n.day} ${bulanTahun(_bulan)} (berjalan)'
                : bulanTahun(_bulan),
          ),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _segarkan,
              child: FutureBuilder<RingkasanGaji>(
                future: _data,
                builder: (context, snap) {
                  final children = <Widget>[
                    PilihBulan(bulan: _bulan, berubah: _gantiBulan),
                    const SizedBox(height: 8),
                  ];

                  if (snap.connectionState != ConnectionState.done) {
                    children.add(
                      const Padding(
                        padding: EdgeInsets.only(top: 80),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    );
                  } else if (snap.hasError) {
                    final pesan = snap.error is GalatLayanan
                        ? (snap.error as GalatLayanan).pesan
                        : 'Gagal menghitung gaji.';
                    children.add(
                      KartuPutih(
                        child: Column(
                          children: [
                            Text(pesan, textAlign: TextAlign.center),
                            const SizedBox(height: 12),
                            OutlinedButton(
                              onPressed: _muat,
                              child: const Text('Coba lagi'),
                            ),
                          ],
                        ),
                      ),
                    );
                  } else {
                    children.addAll(_isi(snap.data!));
                  }

                  return ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(16),
                    children: children,
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _isi(RingkasanGaji r) {
    final pengali = '${r.pengaliLembur}'.replaceAll('.', ',');

    return [
      KartuPutih(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Estimasi gaji diterima',
              style: TextStyle(fontSize: 12, color: warnaRedup),
            ),
            const SizedBox(height: 4),
            Text(
              rupiah(r.total),
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${_jam(r.jamDibayar)} dibayar × ${rupiah(r.gajiPerJam)} per jam',
              style: const TextStyle(fontSize: 12, color: warnaRedup),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      KartuPutih(
        child: Column(
          children: [
            _Baris(
              'Hadir (scan QR)',
              '${r.hariHadir} hari · ${_jam(r.jamHadir)}',
            ),
            _Baris(
              'Pengajuan disetujui',
              '${r.hariPengajuan} hari · ${_jam(r.jamPengajuan)}',
            ),
            _Baris(
              'Lembur disetujui (×$pengali)',
              _jam(r.jamLembur),
            ),
            _Baris(
              'Alpa (tanpa keterangan)',
              '${r.hariAlpa} hari',
              warna: r.hariAlpa > 0 ? const Color(0xFF991B1B) : null,
            ),
            _Baris(
              'Pengajuan ditolak',
              '${r.hariDitolak} hari',
              warna: r.hariDitolak > 0 ? const Color(0xFF991B1B) : null,
            ),
            if (r.hariMenunggu > 0)
              _Baris('Pengajuan menunggu', '${r.hariMenunggu} hari'),
            if (r.hariTanpaPulang > 0)
              _Baris(
                'Belum absen pulang',
                '${r.hariTanpaPulang} hari',
                warna: const Color(0xFF92400E),
              ),
            const Divider(height: 24),
            _Baris('Gaji pokok per jam', rupiah(r.gajiPerJam)),
            _Baris('Upah reguler', rupiah(r.upahReguler)),
            _Baris('Upah lembur', rupiah(r.upahLembur)),
            _Baris(
              'Total potongan (alpa)',
              rupiah(r.potongan),
              warna: r.potongan > 0 ? const Color(0xFF991B1B) : null,
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      const Text(
        'Jam hadir dihitung dari absen masuk sampai pulang dalam jadwal kerja '
            'kategori Anda. Pengajuan yang disetujui dihitung sebesar jam kerja '
            'standar per hari. Alpa dan pengajuan yang ditolak tidak dibayar. '
            'Angka ini hanya estimasi.',
        style: TextStyle(fontSize: 11, color: warnaRedup, height: 1.4),
      ),
    ];
  }
}

class _Baris extends StatelessWidget {
  const _Baris(this.label, this.nilai, {this.warna});

  final String label;
  final String nilai;
  final Color? warna;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 13))),
          Text(
            nilai,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: warna,
            ),
          ),
        ],
      ),
    );
  }
}