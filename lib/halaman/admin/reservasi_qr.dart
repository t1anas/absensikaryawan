import 'package:flutter/material.dart';

import '../../layanan/dokumen.dart';
import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_qr.dart';
import '../../util/format.dart';

class ReservasiQr extends StatefulWidget {
  const ReservasiQr({super.key});

  @override
  State<ReservasiQr> createState() => _ReservasiQrState();
}

class _ReservasiQrState extends State<ReservasiQr> {
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _latar = Color(0xFFF4F6FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);
  static const _merah = Color(0xFFB91C1C);

  late final Stream<List<Dokumen>> _stream = LayananQr.semuaReservasi();
  final List<DateTime> _tanggal = LayananQr.hariBisaDireservasi();
  final Set<String> _sibuk = {};

  void _info(String pesan) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  Future<void> _jalankan(
      String kunci,
      Future<void> Function() aksi,
      String sukses,
      ) async {
    setState(() => _sibuk.add(kunci));
    try {
      await aksi();
      _info(sukses);
    } on GalatLayanan catch (e) {
      _info(e.pesan);
    } finally {
      if (mounted) setState(() => _sibuk.remove(kunci));
    }
  }

  Future<void> _batal(DateTime t) async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan reservasi?'),
        content: Text('QR untuk ${tanggalLengkap(t)} akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
    if (ya != true) return;
    final kunci = kunciTanggal(t);
    await _jalankan(
      kunci,
          () => LayananQr.batalkan(kunci),
      'Reservasi dibatalkan.',
    );
  }

  Widget _chip(bool terjadwal) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: terjadwal ? _hijauMuda : const Color(0xFFEEF0F4),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        terjadwal ? 'Terjadwal' : 'Belum dijadwalkan',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: terjadwal ? _hijau : _teksPudar,
        ),
      ),
    );
  }

  Widget _tile(DateTime t, bool terjadwal) {
    final kunci = kunciTanggal(t);
    final sibuk = _sibuk.contains(kunci) || _sibuk.contains('semua');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  tanggalLengkap(t),
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: _teks,
                  ),
                ),
                const SizedBox(height: 5),
                _chip(terjadwal),
              ],
            ),
          ),
          if (sibuk)
            const Padding(
              padding: EdgeInsets.all(8),
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          else if (terjadwal)
            TextButton(
              onPressed: () => _batal(t),
              child: const Text('Batalkan', style: TextStyle(color: _merah)),
            )
          else
            FilledButton.tonal(
              onPressed: () => _jalankan(
                kunci,
                    () => LayananQr.reservasikan([t]),
                'QR ${tanggalSingkat(t)} dijadwalkan.',
              ),
              child: const Text('Jadwalkan'),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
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
                          'Reservasi QR',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: _teks,
                          ),
                        ),
                        Text(
                          'Jadwalkan QR absensi untuk hari kerja',
                          style: TextStyle(fontSize: 12, color: _teksPudar),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: StreamBuilder<List<Dokumen>>(
                stream: _stream,
                builder: (context, snap) {
                  if (snap.hasError) {
                    return const Center(child: Text('Gagal memuat data.'));
                  }
                  if (!snap.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final ada = {for (final d in snap.data!) d.id};
                  final belum = _tanggal
                      .where((t) => !ada.contains(kunciTanggal(t)))
                      .toList();

                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: _hijauMuda,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.info_outline, size: 18, color: _hijau),
                            SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'QR hanya untuk Senin–Jumat dan dijadwalkan '
                                    'paling lambat 1 hari sebelumnya. Pada hari-H, '
                                    'tampilkan lewat menu Tampilkan QR.',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  height: 1.4,
                                  color: _hijau,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (belum.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: OutlinedButton.icon(
                            onPressed: _sibuk.isNotEmpty
                                ? null
                                : () => _jalankan(
                              'semua',
                                  () => LayananQr.reservasikan(belum),
                              '${belum.length} QR dijadwalkan.',
                            ),
                            icon: const Icon(Icons.event_available, size: 18),
                            label: Text(
                              'Jadwalkan semua yang belum (${belum.length})',
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _hijau,
                              side: const BorderSide(color: _hijau),
                              minimumSize: const Size.fromHeight(46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      for (final t in _tanggal)
                        _tile(t, ada.contains(kunciTanggal(t))),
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