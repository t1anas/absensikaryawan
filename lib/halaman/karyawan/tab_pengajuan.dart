import 'package:flutter/material.dart';

import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_pengajuan.dart';
import '../../layanan/layanan_sesi.dart';
import '../../util/format.dart';
import 'komponen.dart';

DateTime _hariIni() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day);
}

class TabPengajuan extends StatefulWidget {
  const TabPengajuan({super.key, required this.setelahKirim});

  /// Dipanggil setelah pengajuan berhasil dikirim (mis. pindah ke Riwayat).
  final VoidCallback setelahKirim;

  @override
  State<TabPengajuan> createState() => _TabPengajuanState();
}

class _TabPengajuanState extends State<TabPengajuan> {
  final _kunci = GlobalKey<FormState>();
  final _keterangan = TextEditingController();

  String _jenis = 'izin';
  DateTime _mulai = _hariIni();
  DateTime _selesai = _hariIni();
  TimeOfDay _jamMulai = const TimeOfDay(hour: 17, minute: 0);
  TimeOfDay _jamSelesai = const TimeOfDay(hour: 19, minute: 0);
  bool _mengirim = false;
  String? _galat;

  @override
  void dispose() {
    _keterangan.dispose();
    super.dispose();
  }

  Future<void> _pilihTanggal({required bool awal}) async {
    final sekarang = DateTime.now();
    final batasAwal = DateTime(sekarang.year, sekarang.month - 1, 1);
    final hasil = await showDatePicker(
      context: context,
      initialDate: awal ? _mulai : _selesai,
      firstDate: awal ? batasAwal : _mulai,
      lastDate: DateTime(sekarang.year + 1, 12, 31),
    );
    if (hasil == null) return;
    setState(() {
      if (awal) {
        _mulai = hasil;
        if (_selesai.isBefore(_mulai)) _selesai = _mulai;
      } else {
        _selesai = hasil;
      }
    });
  }

  Future<void> _pilihJam({required bool awal}) async {
    final hasil = await showTimePicker(
      context: context,
      initialTime: awal ? _jamMulai : _jamSelesai,
    );
    if (hasil == null) return;
    setState(() {
      if (awal) {
        _jamMulai = hasil;
      } else {
        _jamSelesai = hasil;
      }
    });
  }

  Future<void> _kirim() async {
    if (!_kunci.currentState!.validate()) return;

    setState(() {
      _mengirim = true;
      _galat = null;
    });

    try {
      await LayananPengajuan.kirim(
        uid: LayananSesi.uidSaya ?? '',
        jenis: _jenis,
        tanggalMulai: _mulai,
        tanggalSelesai: _selesai,
        jamMulai: _jamMulai,
        jamSelesai: _jamSelesai,
        keterangan: _keterangan.text,
      );
      if (!mounted) return;
      _keterangan.clear();
      setState(() => _mengirim = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pengajuan terkirim. Menunggu validasi admin.'),
        ),
      );
      widget.setelahKirim();
    } on GalatLayanan catch (e) {
      if (!mounted) return;
      setState(() {
        _galat = e.pesan;
        _mengirim = false;
      });
    }
  }

  Widget _label(String teks) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        teks,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lembur = _jenis == 'lembur';

    return Scaffold(
      backgroundColor: latarHalaman,
      body: Column(
        children: [
          const HeaderHalaman(
            judul: 'Form Pengajuan',
            subjudul:
            'Ajukan sakit, izin, cuti, lembur, atau dinas luar kota. '
                'Admin akan menyetujui atau menolak.',
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: KartuPutih(
                child: Form(
                  key: _kunci,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _label('Jenis pengajuan'),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final k in LayananPengajuan.jenisTersedia)
                            ChoiceChip(
                              label: Text(namaJenisPengajuan[k] ?? k),
                              selected: _jenis == k,
                              onSelected: (_) => setState(() => _jenis = k),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      if (!lembur)
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _label('Tanggal mulai'),
                                  _KotakPilih(
                                    teks: tanggalSingkat(_mulai),
                                    ikon: Icons.calendar_today_outlined,
                                    onTap: () => _pilihTanggal(awal: true),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _label('Tanggal selesai'),
                                  _KotakPilih(
                                    teks: tanggalSingkat(_selesai),
                                    ikon: Icons.calendar_today_outlined,
                                    onTap: () => _pilihTanggal(awal: false),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        )
                      else ...[
                        _label('Tanggal lembur'),
                        _KotakPilih(
                          teks: tanggalSingkat(_mulai),
                          ikon: Icons.calendar_today_outlined,
                          onTap: () => _pilihTanggal(awal: true),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _label('Jam mulai'),
                                  _KotakPilih(
                                    teks: jamKeString(_jamMulai),
                                    ikon: Icons.access_time,
                                    onTap: () => _pilihJam(awal: true),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _label('Jam selesai'),
                                  _KotakPilih(
                                    teks: jamKeString(_jamSelesai),
                                    ikon: Icons.access_time,
                                    onTap: () => _pilihJam(awal: false),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 16),
                      _label('Keterangan'),
                      TextFormField(
                        controller: _keterangan,
                        maxLines: 4,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Tuliskan alasan atau tujuan pengajuan',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        validator: (nilai) {
                          if (nilai == null || nilai.trim().isEmpty) {
                            return 'Keterangan wajib diisi';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0F2FE),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: Color(0xFF075985),
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Bukti fisik seperti surat dokter atau dokumen '
                                    'dinas diserahkan langsung ke admin. Aplikasi '
                                    'hanya mencatat pengajuan.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Color(0xFF075985),
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_galat != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _galat!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ],
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _mengirim ? null : _kirim,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _mengirim
                            ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                            : const Text(
                          'Kirim Pengajuan',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _KotakPilih extends StatelessWidget {
  const _KotakPilih({
    required this.teks,
    required this.ikon,
    required this.onTap,
  });

  final String teks;
  final IconData ikon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFCBD5E1)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(ikon, size: 18, color: warnaRedup),
            const SizedBox(width: 8),
            Expanded(child: Text(teks)),
          ],
        ),
      ),
    );
  }
}