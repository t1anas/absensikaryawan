import 'package:flutter/material.dart';

import '../../layanan/dokumen.dart';
import '../../layanan/layanan_absensi.dart';
import '../../layanan/layanan_pengajuan.dart';
import '../../util/format.dart';
import 'komponen.dart';

enum _StatusHari { hadir, terlambat, izin, alpa, hariIni, mendatang }

class _DataRingkasan {
  const _DataRingkasan({
    required this.senin,
    required this.jumat,
    required this.pekan,
    required this.hadir,
    required this.terlambat,
    required this.alpa,
  });

  final DateTime senin;
  final DateTime jumat;
  final List<MapEntry<DateTime, _StatusHari>> pekan;
  final int hadir;
  final int terlambat;
  final int alpa;
}

/// Kartu "Minggu ini" dan "Ringkasan bulan ini" di Beranda.
class RingkasanBeranda extends StatefulWidget {
  const RingkasanBeranda({
    super.key,
    required this.uid,
    required this.muatUlang,
  });

  final String uid;

  /// Naik setiap kali data perlu dimuat ulang (tab dibuka / selesai scan).
  final int muatUlang;

  @override
  State<RingkasanBeranda> createState() => _RingkasanBerandaState();
}

class _RingkasanBerandaState extends State<RingkasanBeranda> {
  late Future<_DataRingkasan> _data;

  @override
  void initState() {
    super.initState();
    _data = _muat();
  }

  @override
  void didUpdateWidget(covariant RingkasanBeranda lama) {
    super.didUpdateWidget(lama);
    if (lama.muatUlang != widget.muatUlang) {
      // PERBAIKAN: pakai kurung kurawal supaya closure setState tidak
      // mengembalikan Future (sebelumnya: setState(() => _data = _muat());)
      setState(() {
        _data = _muat();
      });
    }
  }

  _StatusHari _status(
      DateTime d,
      Map<String, StatusAbsensi> absensi,
      List<Dokumen> pengajuan,
      DateTime hariIni,
      ) {
    if (d.isAfter(hariIni)) return _StatusHari.mendatang;
    final a = absensi[kunciTanggal(d)];
    if (a?.masuk != null) {
      return a!.terlambat ? _StatusHari.terlambat : _StatusHari.hadir;
    }
    if (LayananPengajuan.menutupi(pengajuan, d, 'disetujui') != null) {
      return _StatusHari.izin;
    }
    if (d == hariIni) return _StatusHari.hariIni;
    if (LayananPengajuan.menutupi(pengajuan, d, 'menunggu') != null) {
      return _StatusHari.izin;
    }
    return _StatusHari.alpa;
  }

  Future<_DataRingkasan> _muat() async {
    final n = DateTime.now();
    final hariIni = DateTime(n.year, n.month, n.day);
    final awalBulan = DateTime(n.year, n.month, 1);
    final senin =
    DateTime(hariIni.year, hariIni.month, hariIni.day - (hariIni.weekday - 1));
    final jumat = DateTime(senin.year, senin.month, senin.day + 4);

    final hasil = await Future.wait<Object>([
      LayananAbsensi.rentang(widget.uid, awalBulan, hariIni),
      LayananAbsensi.rentang(widget.uid, senin, jumat),
      LayananPengajuan.semuaSekali(widget.uid),
    ]);
    final bulan = hasil[0] as Map<String, StatusAbsensi>;
    final pekanAbsensi = hasil[1] as Map<String, StatusAbsensi>;
    final pengajuan = hasil[2] as List<Dokumen>;

    final pekan = <MapEntry<DateTime, _StatusHari>>[];
    for (var i = 0; i < 5; i++) {
      final d = DateTime(senin.year, senin.month, senin.day + i);
      pekan.add(MapEntry(d, _status(d, pekanAbsensi, pengajuan, hariIni)));
    }

    var hadir = 0;
    var terlambat = 0;
    var alpa = 0;
    for (var d = awalBulan;
    !d.isAfter(hariIni);
    d = DateTime(d.year, d.month, d.day + 1)) {
      if (d.weekday > DateTime.friday) continue;
      switch (_status(d, bulan, pengajuan, hariIni)) {
        case _StatusHari.hadir:
          hadir++;
        case _StatusHari.terlambat:
          hadir++;
          terlambat++;
        case _StatusHari.alpa:
          alpa++;
        case _StatusHari.izin:
        case _StatusHari.hariIni:
        case _StatusHari.mendatang:
          break;
      }
    }

    return _DataRingkasan(
      senin: senin,
      jumat: jumat,
      pekan: pekan,
      hadir: hadir,
      terlambat: terlambat,
      alpa: alpa,
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_DataRingkasan>(
      future: _data,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const KartuPutih(
            child: SizedBox(
              height: 90,
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        if (snap.hasError || snap.data == null) {
          return const KartuPutih(
            child: Text(
              'Gagal memuat ringkasan kehadiran.',
              style: TextStyle(color: Colors.red, fontSize: 12),
            ),
          );
        }

        final d = snap.data!;
        final n = DateTime.now();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            KartuPutih(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Minggu ini',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text(
                        rentangTanggal(
                          kunciTanggal(d.senin),
                          kunciTanggal(d.jumat),
                        ),
                        style: const TextStyle(
                          fontSize: 12,
                          color: warnaRedup,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      for (final e in d.pekan) _KolomHari(tanggal: e.key, status: e.value),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Wrap(
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      _Legenda(warna: Color(0xFF16A34A), teks: 'Hadir'),
                      _Legenda(warna: Color(0xFFD97706), teks: 'Terlambat'),
                      _Legenda(warna: Color(0xFF0284C7), teks: 'Izin/Dinas'),
                      _Legenda(warna: Color(0xFFDC2626), teks: 'Alpa'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            KartuPutih(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Ringkasan ${bulanTahun(DateTime(n.year, n.month))}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _TileAngka(
                          angka: d.hadir,
                          label: 'Hadir',
                          ikon: Icons.check_circle_outline,
                          latar: const Color(0xFFDCFCE7),
                          teks: const Color(0xFF166534),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _TileAngka(
                          angka: d.terlambat,
                          label: 'Terlambat',
                          ikon: Icons.schedule,
                          latar: const Color(0xFFFEF3C7),
                          teks: const Color(0xFF92400E),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _TileAngka(
                          angka: d.alpa,
                          label: 'Alpa',
                          ikon: Icons.highlight_off,
                          latar: const Color(0xFFFEE2E2),
                          teks: const Color(0xFF991B1B),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _KolomHari extends StatelessWidget {
  const _KolomHari({required this.tanggal, required this.status});

  final DateTime tanggal;
  final _StatusHari status;

  @override
  Widget build(BuildContext context) {
    final (latar, warnaIkon, ikon) = switch (status) {
      _StatusHari.hadir => (
      const Color(0xFFDCFCE7),
      const Color(0xFF16A34A),
      Icons.check,
      ),
      _StatusHari.terlambat => (
      const Color(0xFFFEF3C7),
      const Color(0xFFD97706),
      Icons.schedule,
      ),
      _StatusHari.izin => (
      const Color(0xFFE0F2FE),
      const Color(0xFF0284C7),
      Icons.description_outlined,
      ),
      _StatusHari.alpa => (
      const Color(0xFFFEE2E2),
      const Color(0xFFDC2626),
      Icons.close,
      ),
      _StatusHari.hariIni => (
      Colors.white,
      Theme.of(context).colorScheme.primary,
      Icons.more_horiz,
      ),
      _StatusHari.mendatang => (
      const Color(0xFFF1F5F9),
      const Color(0xFF94A3B8),
      null,
      ),
    };

    final namaHari = tanggalRingkas(tanggal).split(',').first;

    return Expanded(
      child: Column(
        children: [
          Text(
            namaHari,
            style: const TextStyle(fontSize: 11, color: warnaRedup),
          ),
          const SizedBox(height: 6),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: latar,
              shape: BoxShape.circle,
              border: status == _StatusHari.hariIni
                  ? Border.all(
                color: Theme.of(context).colorScheme.primary,
                width: 2,
              )
                  : null,
            ),
            child: ikon == null
                ? null
                : Icon(ikon, size: 20, color: warnaIkon),
          ),
          const SizedBox(height: 4),
          Text(
            '${tanggal.day}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: status == _StatusHari.hariIni
                  ? FontWeight.w800
                  : FontWeight.w500,
              color: warnaRedup,
            ),
          ),
        ],
      ),
    );
  }
}

class _Legenda extends StatelessWidget {
  const _Legenda({required this.warna, required this.teks});

  final Color warna;
  final String teks;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: warna, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(teks, style: const TextStyle(fontSize: 11, color: warnaRedup)),
      ],
    );
  }
}

class _TileAngka extends StatelessWidget {
  const _TileAngka({
    required this.angka,
    required this.label,
    required this.ikon,
    required this.latar,
    required this.teks,
  });

  final int angka;
  final String label;
  final IconData ikon;
  final Color latar;
  final Color teks;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, size: 20, color: teks),
          const SizedBox(height: 8),
          Text(
            '$angka',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: teks,
            ),
          ),
          Text('$label (hari)', style: TextStyle(fontSize: 11, color: teks)),
        ],
      ),
    );
  }
}