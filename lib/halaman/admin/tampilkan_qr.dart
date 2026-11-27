import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_qr.dart';
import '../../util/format.dart';

class TampilkanQr extends StatefulWidget {
  const TampilkanQr({super.key});

  @override
  State<TampilkanQr> createState() => _TampilkanQrState();
}

class _TampilkanQrState extends State<TampilkanQr> {
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _latar = Color(0xFFF4F6FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);

  late final Stream<Map<String, dynamic>?> _stream = LayananQr.aktif();
  bool _sibuk = false;

  void _info(String pesan) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  Future<bool> _konfirmasi(String judul, String isi, String tombol) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(judul),
        content: Text(isi),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(tombol),
          ),
        ],
      ),
    );
    return ya == true;
  }

  Future<void> _tampilkan({bool tanpaReservasi = false}) async {
    setState(() => _sibuk = true);
    try {
      await LayananQr.aktifkanHariIni(tanpaReservasi: tanpaReservasi);
    } on ReservasiTidakAda {
      if (!mounted) return;
      setState(() => _sibuk = false);
      final ya = await _konfirmasi(
        'Belum ada reservasi',
        'QR hari ini belum dijadwalkan sebelumnya. Buat QR sekarang tanpa '
            'reservasi?',
        'Buat sekarang',
      );
      if (ya) await _tampilkan(tanpaReservasi: true);
      return;
    } on GalatLayanan catch (e) {
      _info(e.pesan);
    }
    if (mounted) setState(() => _sibuk = false);
  }

  Future<void> _hentikan() async {
    final ya = await _konfirmasi(
      'Hentikan QR?',
      'Karyawan tidak bisa absen sampai QR ditampilkan lagi.',
      'Hentikan',
    );
    if (!ya) return;
    setState(() => _sibuk = true);
    try {
      await LayananQr.hentikan();
    } on GalatLayanan catch (e) {
      _info(e.pesan);
    }
    if (mounted) setState(() => _sibuk = false);
  }

  Widget _kartu(List<Widget> isi) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(children: isi),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ukuran =
    (MediaQuery.of(context).size.width - 96).clamp(180.0, 320.0).toDouble();

    return Scaffold(
      backgroundColor: _latar,
      body: SafeArea(
        child: Column(
          children: [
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
                          'Tampilkan QR',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: _teks,
                          ),
                        ),
                        Text(
                          'QR absensi untuk hari ini',
                          style: TextStyle(fontSize: 12, color: _teksPudar),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<Map<String, dynamic>?>(
                stream: _stream,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return const Center(child: Text('Gagal memuat QR.'));
                  }
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final sekarang = DateTime.now();
                  final data = snap.data;
                  final berlaku = data != null &&
                      data['tanggal'] == kunciTanggal(sekarang) &&
                      '${data['kode'] ?? ''}'.isNotEmpty;

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                    children: [
                      if (berlaku)
                        _kartu([
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: _hijauMuda,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'Berlaku hari ini',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _hijau,
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            tanggalLengkap(sekarang),
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: _teks,
                            ),
                          ),
                          const SizedBox(height: 16),
                          QrImageView(
                            data: '${data['kode']}',
                            version: QrVersions.auto,
                            size: ukuran,
                            backgroundColor: Colors.white,
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Arahkan karyawan untuk memindai QR ini lewat '
                                'aplikasi absensi.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: _teksPudar,
                            ),
                          ),
                        ])
                      else
                        _kartu([
                          const Icon(
                            Icons.qr_code_2,
                            size: 72,
                            color: Color(0xFFB8C0CC),
                          ),
                          const SizedBox(height: 10),
                          const Text(
                            'QR hari ini belum ditampilkan',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: _teks,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            'Karyawan belum bisa absen. Tampilkan QR dari '
                                'reservasi hari ini.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: _teksPudar,
                            ),
                          ),
                        ]),
                      const SizedBox(height: 14),
                      if (!berlaku)
                        FilledButton.icon(
                          onPressed: _sibuk ? null : _tampilkan,
                          icon: _sibuk
                              ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                              : const Icon(Icons.qr_code_2),
                          label: const Text('Tampilkan QR Hari Ini'),
                          style: FilledButton.styleFrom(
                            backgroundColor: _hijau,
                            minimumSize: const Size.fromHeight(50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        )
                      else
                        OutlinedButton.icon(
                          onPressed: _sibuk ? null : _hentikan,
                          icon: const Icon(Icons.stop_circle_outlined),
                          label: const Text('Hentikan QR'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFB91C1C),
                            side: const BorderSide(color: Color(0xFFF3C6C6)),
                            minimumSize: const Size.fromHeight(50),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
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
}