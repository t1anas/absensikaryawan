import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_kategori.dart';
import '../../util/format.dart';

class FormKategori extends StatefulWidget {
  const FormKategori({super.key, this.id, this.data});

  /// Kosong = tambah kategori baru, terisi = ubah kategori yang ada.
  final String? id;
  final Map<String, dynamic>? data;

  @override
  State<FormKategori> createState() => _FormKategoriState();
}

class _FormKategoriState extends State<FormKategori> {
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _kuning = Color(0xFFB45309);
  static const _kuningMuda = Color(0xFFFFF4E5);
  static const _kuningSangatMuda = Color(0xFFFFF9EF);
  static const _biru = Color(0xFF2F5DB8);
  static const _biruMuda = Color(0xFFE4ECFB);
  static const _latar = Color(0xFFF4F6FB);
  static const _isian = Color(0xFFEEF1FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);

  final _kunci = GlobalKey<FormState>();
  late final TextEditingController _nama;
  late final TextEditingController _gaji;
  late TimeOfDay _masuk;
  late TimeOfDay _batas;
  late TimeOfDay _pulang;

  bool _menyimpan = false;
  String? _error;

  bool get _edit => widget.id != null;

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    _nama = TextEditingController(text: '${d?['nama'] ?? ''}');
    _gaji = TextEditingController(
      text: d?['gaji_per_jam'] == null ? '' : '${d?['gaji_per_jam']}',
    );
    _masuk = _jam(d?['jam_masuk'], const TimeOfDay(hour: 8, minute: 0));
    _batas = _jam(d?['batas_terlambat'], const TimeOfDay(hour: 8, minute: 15));
    _pulang = _jam(d?['jam_pulang'], const TimeOfDay(hour: 17, minute: 0));
  }

  @override
  void dispose() {
    _nama.dispose();
    _gaji.dispose();
    super.dispose();
  }

  /// Membaca teks "HH:mm"; kalau tidak valid dipakai [awal].
  TimeOfDay _jam(dynamic nilai, TimeOfDay awal) {
    final bagian = '${nilai ?? ''}'.split(':');
    if (bagian.length == 2) {
      final h = int.tryParse(bagian[0]);
      final m = int.tryParse(bagian[1]);
      if (h != null && m != null && h >= 0 && h < 24 && m >= 0 && m < 60) {
        return TimeOfDay(hour: h, minute: m);
      }
    }
    return awal;
  }

  Future<void> _pilihJam(TimeOfDay sekarang, ValueChanged<TimeOfDay> hasil) async {
    final dipilih = await showTimePicker(
      context: context,
      initialTime: sekarang,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (dipilih != null) setState(() => hasil(dipilih));
  }

  Future<void> _simpan() async {
    if (!_kunci.currentState!.validate()) return;
    setState(() {
      _menyimpan = true;
      _error = null;
    });
    try {
      await LayananKategori.simpan(
        id: widget.id,
        nama: _nama.text.trim(),
        jamMasuk: _masuk,
        batasTerlambat: _batas,
        jamPulang: _pulang,
        gajiPerJam: int.parse(_gaji.text.trim()),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _edit ? 'Kategori diperbarui.' : 'Kategori ditambahkan.',
          ),
        ),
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

  // ======================= Komponen =======================

  InputDecoration _dekor(String hint, {Widget? awal, String? akhir}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF9AA3B5)),
      prefixIcon: awal,
      suffixText: akhir,
      suffixStyle: const TextStyle(fontSize: 12.5, color: _teksPudar),
      filled: true,
      fillColor: _isian,
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _hijau, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFDC2626)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFDC2626), width: 1.5),
      ),
    );
  }

  Widget _label(String teks) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: RichText(
        text: TextSpan(
          text: teks,
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            color: _teksPudar,
          ),
          children: const [
            TextSpan(text: ' *', style: TextStyle(color: Color(0xFFDC2626))),
          ],
        ),
      ),
    );
  }

  Widget _kartu(String judul, IconData ikon, List<Widget> isi) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ikon, size: 18, color: _hijau),
              const SizedBox(width: 8),
              Text(
                judul,
                style: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w700,
                  color: _teks,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...isi,
        ],
      ),
    );
  }

  Widget _kotakJam({
    required String label,
    required TimeOfDay nilai,
    required Color warna,
    required Color latar,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: latar,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            child: Column(
              children: [
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: warna),
                ),
                const SizedBox(height: 4),
                Text(
                  jamKeString(nilai),
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: warna,
                  ),
                ),
              ],
            ),
          ),
        ),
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
            // ---------- Header ----------
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
              child: Row(
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.arrow_back, color: _teks),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _edit ? 'Edit Kategori' : 'Tambah Kategori',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: _teks,
                          ),
                        ),
                        const Text(
                          'Atur jam kerja dan gaji per jam',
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Form(
                  key: _kunci,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _kartu(
                        'Informasi Kategori',
                        Icons.work_outline,
                        [
                          _label('Nama Kategori'),
                          TextFormField(
                            controller: _nama,
                            textCapitalization: TextCapitalization.words,
                            decoration: _dekor(
                              'cth. Customer Service',
                              awal: const Icon(
                                Icons.work_outline,
                                size: 20,
                                color: _teksPudar,
                              ),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Nama kategori wajib diisi'
                                : null,
                          ),
                        ],
                      ),

                      _kartu(
                        'Jam Kerja',
                        Icons.schedule,
                        [
                          Row(
                            children: [
                              _kotakJam(
                                label: 'Jam masuk',
                                nilai: _masuk,
                                warna: _hijau,
                                latar: _hijauMuda,
                                onTap: () => _pilihJam(
                                  _masuk,
                                      (v) => _masuk = v,
                                ),
                              ),
                              const SizedBox(width: 8),
                              _kotakJam(
                                label: 'Batas terlambat',
                                nilai: _batas,
                                warna: _kuning,
                                latar: _kuningMuda,
                                onTap: () => _pilihJam(
                                  _batas,
                                      (v) => _batas = v,
                                ),
                              ),
                              const SizedBox(width: 8),
                              _kotakJam(
                                label: 'Jam pulang',
                                nilai: _pulang,
                                warna: _biru,
                                latar: _biruMuda,
                                onTap: () => _pilihJam(
                                  _pulang,
                                      (v) => _pulang = v,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _kuningSangatMuda,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Padding(
                                  padding: EdgeInsets.only(top: 1),
                                  child: Icon(
                                    Icons.info_outline,
                                    size: 16,
                                    color: _kuning,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Karyawan yang absen masuk setelah '
                                        '${jamKeString(_batas)} dihitung terlambat.',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      height: 1.4,
                                      color: Color(0xFF92600F),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      _kartu(
                        'Gaji',
                        Icons.payments_outlined,
                        [
                          _label('Gaji per jam'),
                          TextFormField(
                            controller: _gaji,
                            keyboardType: TextInputType.number,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: _dekor(
                              '20000',
                              awal: Padding(
                                padding: const EdgeInsets.all(10),
                                child: Container(
                                  alignment: Alignment.center,
                                  width: 34,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFDCE3F6),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: const Text(
                                    'Rp',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF4B5C8A),
                                    ),
                                  ),
                                ),
                              ),
                              akhir: '/ jam',
                            ),
                            validator: (v) {
                              final nilai = int.tryParse((v ?? '').trim());
                              if (nilai == null || nilai <= 0) {
                                return 'Isi gaji per jam dengan angka lebih dari 0';
                              }
                              return null;
                            },
                          ),
                        ],
                      ),

                      if (_error != null)
                        Container(
                          margin: const EdgeInsets.only(bottom: 14),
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
                                : (_edit
                                ? 'Simpan Perubahan'
                                : 'Simpan Kategori'),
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