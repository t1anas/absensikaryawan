import 'package:flutter/material.dart';

import '../../layanan/dokumen.dart';
import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_kategori.dart';
import '../../layanan/layanan_pengguna.dart';
import '../../util/format.dart';

class FormKaryawan extends StatefulWidget {
  const FormKaryawan({super.key});

  @override
  State<FormKaryawan> createState() => _FormKaryawanState();
}

class _FormKaryawanState extends State<FormKaryawan> {
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _latar = Color(0xFFF4F6FB);
  static const _isian = Color(0xFFEEF1FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);

  final _kunci = GlobalKey<FormState>();
  final _nama = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  String? _idKategori;
  bool _sembunyi = true;
  bool _menyimpan = false;
  String? _error;

  @override
  void dispose() {
    _nama.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    if (!_kunci.currentState!.validate()) return;
    setState(() {
      _menyimpan = true;
      _error = null;
    });

    try {
      await LayananPengguna.tambahKaryawan(
        nama: _nama.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
        idKategori: _idKategori!,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Karyawan ${_nama.text.trim()} berhasil ditambahkan.'),
        ),
      );
      Navigator.pop(context);
    } on GalatLayanan catch (e) {
      _gagal(e.pesan);
    }
  }

  void _gagal(String pesan) {
    if (!mounted) return;
    setState(() {
      _error = pesan;
      _menyimpan = false;
    });
  }

  // ======================= Komponen =======================

  InputDecoration _dekor(String hint, IconData ikon, {Widget? akhir}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF9AA3B5)),
      prefixIcon: Icon(ikon, size: 20, color: _teksPudar),
      suffixIcon: akhir,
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

  Widget _bantuan(String teks) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(Icons.info_outline, size: 14, color: _teksPudar),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              teks,
              style: const TextStyle(fontSize: 11.5, color: _teksPudar),
            ),
          ),
        ],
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

  Widget _avatar() {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Center(
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _nama,
          builder: (context, v, _) {
            final huruf = v.text.trim().isEmpty
                ? null
                : v.text.trim()[0].toUpperCase();
            return CircleAvatar(
              radius: 40,
              backgroundColor: _hijauMuda,
              child: huruf == null
                  ? const Icon(Icons.person_outline, size: 40, color: _hijau)
                  : Text(
                huruf,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: _hijau,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _infoKategori(Map<String, dynamic> k) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _hijauMuda,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.schedule, size: 18, color: _hijau),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Jam kerja ${k['jam_masuk']} – ${k['jam_pulang']}'
                  ' · batas terlambat ${k['batas_terlambat']}\n'
                  'Gaji ${rupiah(k['gaji_per_jam'] ?? 0)} / jam',
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.4,
                color: _hijau,
                fontWeight: FontWeight.w600,
              ),
            ),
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
            // ---------- Header ----------
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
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
                          'Tambah Karyawan Baru',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: _teks,
                          ),
                        ),
                        Text(
                          'Lengkapi profil akses & presensi anggota tim',
                          style: TextStyle(fontSize: 12, color: _teksPudar),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // ---------- Isi form ----------
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Form(
                  key: _kunci,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _avatar(),
                      _kartu(
                        'Informasi Pribadi & Akun',
                        Icons.badge_outlined,
                        [
                          _label('Nama Lengkap'),
                          TextFormField(
                            controller: _nama,
                            textCapitalization: TextCapitalization.words,
                            decoration: _dekor(
                              'cth. Rian Hidayat, S.Kom',
                              Icons.person_outline,
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Nama wajib diisi'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          _label('Email Perusahaan'),
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: _dekor(
                              'cth. rian.hidayat@perusahaan.co.id',
                              Icons.mail_outline,
                            ),
                            validator: (v) {
                              final e = v?.trim() ?? '';
                              if (e.isEmpty) return 'Email wajib diisi';
                              if (!e.contains('@')) {
                                return 'Format email tidak valid';
                              }
                              return null;
                            },
                          ),
                          _bantuan('Digunakan untuk login ke aplikasi'),
                          const SizedBox(height: 14),
                          _label('Kata Sandi Sementara'),
                          TextFormField(
                            controller: _password,
                            obscureText: _sembunyi,
                            decoration: _dekor(
                              'Minimal 6 karakter',
                              Icons.lock_outline,
                              akhir: IconButton(
                                icon: Icon(
                                  _sembunyi
                                      ? Icons.visibility_off_outlined
                                      : Icons.visibility_outlined,
                                  size: 20,
                                  color: _teksPudar,
                                ),
                                onPressed: () =>
                                    setState(() => _sembunyi = !_sembunyi),
                              ),
                            ),
                            validator: (v) => (v == null || v.length < 6)
                                ? 'Minimal 6 karakter'
                                : null,
                          ),
                          _bantuan(
                            'Minimal 6 karakter. Sampaikan ke karyawan.',
                          ),
                        ],
                      ),
                      _kartu(
                        'Penugasan',
                        Icons.work_outline,
                        [
                          _label('Jabatan / Divisi'),
                          StreamBuilder<List<Dokumen>>(
                            stream: LayananKategori.aktif(),
                            builder: (context, snap) {
                              final dokumen = snap.data ?? const <Dokumen>[];
                              final terpilih = dokumen
                                  .where((d) => d.id == _idKategori)
                                  .toList();
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  DropdownButtonFormField<String>(
                                    value: dokumen.any((d) => d.id == _idKategori)
                                        ? _idKategori
                                        : null,
                                    isExpanded: true,
                                    icon: const Icon(Icons.expand_more),
                                    decoration: _dekor(
                                      'Pilih Jabatan',
                                      Icons.business_center_outlined,
                                    ),
                                    items: [
                                      for (final d in dokumen)
                                        DropdownMenuItem(
                                          value: d.id,
                                          child: Text('${d.data['nama']}'),
                                        ),
                                    ],
                                    onChanged: (v) =>
                                        setState(() => _idKategori = v),
                                    validator: (v) =>
                                    v == null ? 'Pilih jabatan' : null,
                                  ),
                                  if (terpilih.isNotEmpty)
                                    _infoKategori(terpilih.first.data),
                                ],
                              );
                            },
                          ),
                        ],
                      ),
                      if (_error != null) ...[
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
                      ],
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
                              : const Icon(Icons.person_add_alt_1, size: 20),
                          label: Text(
                            _menyimpan ? 'Menyimpan...' : 'Simpan & Buat Akun',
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