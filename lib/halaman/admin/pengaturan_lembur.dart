import 'package:flutter/material.dart';

import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_pengaturan.dart';
import '../../util/format.dart';

class PengaturanLembur extends StatefulWidget {
  const PengaturanLembur({super.key});

  @override
  State<PengaturanLembur> createState() => _PengaturanLemburState();
}

class _PengaturanLemburState extends State<PengaturanLembur> {
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _biru = Color(0xFF2F5DB8);
  static const _biruMuda = Color(0xFFE4ECFB);
  static const _latar = Color(0xFFF4F6FB);
  static const _isian = Color(0xFFEEF1FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);

  static const _gajiContoh = 20000;
  static const _pilihanCepat = [1.5, 2.0, 2.5];

  final _kunci = GlobalKey<FormState>();
  final _pengali = TextEditingController();
  bool _memuat = true;
  bool _menyimpan = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _muat();
  }

  @override
  void dispose() {
    _pengali.dispose();
    super.dispose();
  }

  Future<void> _muat() async {
    try {
      _pengali.text = '${await LayananPengaturan.ambilPengaliLembur()}';
    } on GalatLayanan catch (e) {
      _error = e.pesan;
    }
    if (mounted) setState(() => _memuat = false);
  }

  Future<void> _simpan() async {
    if (!_kunci.currentState!.validate()) return;
    setState(() {
      _menyimpan = true;
      _error = null;
    });
    try {
      await LayananPengaturan.simpanPengaliLembur(_pengali.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pengali lembur disimpan.')),
      );
      Navigator.pop(context);
    } on GalatLayanan catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.pesan;
        _menyimpan = false;
      });
    }
  }

  // ======================= Bantuan =======================

  double? _nilai() =>
      double.tryParse(_pengali.text.trim().replaceAll(',', '.'));

  /// 1.5 -> "1.5", 2.0 -> "2" (titik desimal, sama seperti isian awal).
  String _fmt(double v) => v == v.roundToDouble() ? '${v.toInt()}' : '$v';

  /// Untuk tampilan: pakai koma desimal gaya Indonesia.
  String _koma(double v) => _fmt(v).replaceAll('.', ',');

  void _ubah(double delta) {
    final sekarang = _nilai() ?? 1.5;
    var baru = ((sekarang + delta) * 100).round() / 100;
    if (baru < 1) baru = 1;
    _pengali.text = _fmt(baru);
  }

  // ======================= Komponen =======================

  Widget _kotakRumus(String teks, Color warna, Color latar, {bool tebal = false}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        decoration: BoxDecoration(
          color: latar,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          teks,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: tebal ? FontWeight.w700 : FontWeight.w500,
            color: warna,
          ),
        ),
      ),
    );
  }

  Widget _tombolBulat(IconData ikon, VoidCallback onTap) {
    return Material(
      color: _isian,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: SizedBox(
          width: 46,
          height: 46,
          child: Icon(ikon, color: _teks),
        ),
      ),
    );
  }

  Widget _kartu(List<Widget> isi) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: isi,
      ),
    );
  }

  Widget _contoh() {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _pengali,
      builder: (context, _, __) {
        final v = _nilai();
        final teks = (v == null || v <= 0)
            ? 'Isi pengali untuk melihat contoh perhitungan.'
            : 'Contoh: gaji ${rupiah(_gajiContoh)} dengan pengali '
            '${_koma(v)} menjadi ${rupiah((_gajiContoh * v).round())} '
            'per jam lembur.';
        return Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _hijauMuda,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 1),
                child: Icon(Icons.info_outline, size: 17, color: _hijau),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  teks,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.45,
                    color: _hijau,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _latar,
      body: SafeArea(
        child: Column(
          children: [
            // ---------- Header ----------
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
                          'Pengali Lembur',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: _teks,
                          ),
                        ),
                        Text(
                          'Atur tarif upah lembur',
                          style: TextStyle(fontSize: 12, color: _teksPudar),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ---------- Isi ----------
            Expanded(
              child: _memuat
                  ? const Center(child: CircularProgressIndicator())
                  : SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
                child: Form(
                  key: _kunci,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Rumus
                      _kartu([
                        const Text(
                          'RUMUS TARIF LEMBUR',
                          style: TextStyle(
                            fontSize: 10.5,
                            letterSpacing: 0.8,
                            fontWeight: FontWeight.w600,
                            color: _teksPudar,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _kotakRumus(
                              'Gaji per jam',
                              _teks,
                              _isian,
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                '×',
                                style: TextStyle(color: _teksPudar),
                              ),
                            ),
                            _kotakRumus(
                              'Pengali',
                              _hijau,
                              _hijauMuda,
                              tebal: true,
                            ),
                            const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 6),
                              child: Text(
                                '=',
                                style: TextStyle(color: _teksPudar),
                              ),
                            ),
                            _kotakRumus(
                              'Tarif lembur',
                              _biru,
                              _biruMuda,
                            ),
                          ],
                        ),
                      ]),

                      // Isian pengali
                      _kartu([
                        RichText(
                          text: const TextSpan(
                            text: 'Pengali lembur',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: _teksPudar,
                            ),
                            children: [
                              TextSpan(
                                text: ' *',
                                style:
                                TextStyle(color: Color(0xFFDC2626)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(top: 0),
                              child: _tombolBulat(
                                Icons.remove,
                                    () => _ubah(-0.5),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: TextFormField(
                                controller: _pengali,
                                textAlign: TextAlign.center,
                                keyboardType:
                                const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color: _teks,
                                ),
                                decoration: InputDecoration(
                                  suffixText: 'kali',
                                  filled: true,
                                  fillColor: _isian,
                                  contentPadding:
                                  const EdgeInsets.symmetric(
                                    vertical: 11,
                                    horizontal: 12,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius:
                                    BorderRadius.circular(12),
                                    borderSide: BorderSide.none,
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius:
                                    BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: _hijau,
                                      width: 1.5,
                                    ),
                                  ),
                                  errorBorder: OutlineInputBorder(
                                    borderRadius:
                                    BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: Color(0xFFDC2626),
                                    ),
                                  ),
                                  focusedErrorBorder: OutlineInputBorder(
                                    borderRadius:
                                    BorderRadius.circular(12),
                                    borderSide: const BorderSide(
                                      color: Color(0xFFDC2626),
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                                validator: (v) =>
                                    LayananPengaturan.validasiPengali(
                                      v ?? '',
                                    ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            _tombolBulat(Icons.add, () => _ubah(0.5)),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ValueListenableBuilder<TextEditingValue>(
                          valueListenable: _pengali,
                          builder: (context, _, __) {
                            final sekarang = _nilai();
                            return Wrap(
                              spacing: 8,
                              children: [
                                for (final p in _pilihanCepat)
                                  ChoiceChip(
                                    label: Text('${_koma(p)}×'),
                                    selected: sekarang == p,
                                    showCheckmark: false,
                                    selectedColor: _hijau,
                                    backgroundColor: _isian,
                                    side: BorderSide.none,
                                    labelStyle: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: sekarang == p
                                          ? Colors.white
                                          : _teks,
                                    ),
                                    onSelected: (_) => setState(
                                          () => _pengali.text = _fmt(p),
                                    ),
                                  ),
                              ],
                            );
                          },
                        ),
                      ]),

                      // Contoh perhitungan
                      _contoh(),

                      if (_error != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFDECEC),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.error_outline,
                                size: 18,
                                color: Color(0xFFDC2626),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  _error!,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Color(0xFFB91C1C),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                      SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: _hijau,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: _menyimpan ? null : _simpan,
                          icon: _menyimpan
                              ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                              : const Icon(Icons.check, size: 20),
                          label: Text(
                            _menyimpan
                                ? 'Menyimpan...'
                                : 'Simpan Perubahan',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}