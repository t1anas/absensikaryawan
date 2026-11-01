import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_absensi.dart';

const _latarGelap = Color(0xFF0B1B2B);
const _hijauTerang = Color(0xFF14B8A6);

/// Halaman scan QR. Menutup dengan pesan sukses (String) kalau absen tercatat.
class HalamanScan extends StatefulWidget {
  const HalamanScan({
    super.key,
    required this.uid,
    required this.idKategori,
    required this.tahap,
  });

  final String uid;
  final String idKategori;
  final TahapAbsensi tahap;

  @override
  State<HalamanScan> createState() => _HalamanScanState();
}

class _HalamanScanState extends State<HalamanScan> {
  final _kontrol = MobileScannerController(
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.normal,
    detectionTimeoutMs: 1000,
  );
  bool _memproses = false;
  String? _galat;

  @override
  void dispose() {
    _kontrol.dispose();
    super.dispose();
  }

  Future<void> _deteksi(BarcodeCapture hasil) async {
    if (_memproses) return;
    if (hasil.barcodes.isEmpty) return;
    final isi = hasil.barcodes.first.rawValue;
    if (isi == null) return;

    setState(() {
      _memproses = true;
      _galat = null;
    });

    try {
      final sekarang = DateTime.now();
      await LayananAbsensi.validasiQr(isi, sekarang);
      final pesan = await LayananAbsensi.catat(
        uid: widget.uid,
        idKategori: widget.idKategori,
        tahap: widget.tahap,
        sekarang: sekarang,
      );
      if (!mounted) return;
      Navigator.pop(context, pesan);
    } on GalatLayanan catch (e) {
      await _tampilkanGalat(e.pesan);
    } catch (_) {
      await _tampilkanGalat('Terjadi kesalahan. Silakan coba lagi.');
    }
  }

  Future<void> _tampilkanGalat(String pesan) async {
    if (!mounted) return;
    setState(() => _galat = pesan);
    await Future.delayed(const Duration(seconds: 2));
    if (!mounted) return;
    setState(() => _memproses = false);
  }

  @override
  Widget build(BuildContext context) {
    final masuk = widget.tahap == TahapAbsensi.belumMasuk;

    return Scaffold(
      backgroundColor: _latarGelap,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Kembali',
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  const SizedBox(width: 4),
                  const Text(
                    'Scan QR Code',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Expanded(child: _Tab(teks: 'Absen Masuk', aktif: masuk)),
                  const SizedBox(width: 8),
                  Expanded(child: _Tab(teks: 'Absen Pulang', aktif: !masuk)),
                ],
              ),
            ),
            Expanded(
              child: Center(
                child: Container(
                  width: 280,
                  height: 280,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(color: _hijauTerang, width: 3),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(21),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        MobileScanner(
                          controller: _kontrol,
                          onDetect: _deteksi,
                        ),
                        if (_memproses && _galat == null)
                          Container(
                            color: Colors.black54,
                            child: const Center(
                              child: CircularProgressIndicator(
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
              child: Column(
                children: [
                  if (_galat != null)
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF7F1D1D),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _galat!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white),
                      ),
                    ),
                  const Text(
                    'Arahkan kamera ke QR Code harian di kantor',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'QR Code hanya berlaku pada hari ini dan divalidasi oleh sistem.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white60,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.teks, required this.aktif});

  final String teks;
  final bool aktif;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: aktif ? _hijauTerang : const Color(0xFF14283C),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        teks,
        style: TextStyle(
          color: aktif ? Colors.white : Colors.white70,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}