import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../layanan/dokumen.dart';
import '../../layanan/layanan_kategori.dart';
import '../../layanan/layanan_pengguna.dart';
import '../../layanan/layanan_sesi.dart';
import '../../util/format.dart';

class FormEditKaryawan extends StatefulWidget {
  const FormEditKaryawan({super.key, required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  @override
  State<FormEditKaryawan> createState() => _FormEditKaryawanState();
}

class _FormEditKaryawanState extends State<FormEditKaryawan> {
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _latar = Color(0xFFF4F6FB);
  static const _isian = Color(0xFFEEF1FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);
  static const _merah = Color(0xFFB91C1C);

  final _kunci = GlobalKey<FormState>();
  late final TextEditingController _nama =
  TextEditingController(text: '${widget.data['nama'] ?? ''}');
  late String? _idKategori = widget.data['id_kategori'] as String?;
  late String _peran =
  '${widget.data['peran']}' == 'admin' ? 'admin' : 'karyawan';
  late bool _aktif = widget.data['aktif'] == true;

  bool _menyimpan = false;
  bool _mengubahStatus = false;
  bool _mengirimReset = false;
  String? _error;

  bool get _diriSendiri => widget.id == LayananSesi.uidSaya;
  String get _email => '${widget.data['email'] ?? ''}'.trim();

  @override
  void dispose() {
    _nama.dispose();
    super.dispose();
  }

  void _info(String pesan) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  String _tanggal(dynamic v) {
    if (v is! Timestamp) return '';
    const bulan = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final t = v.toDate();
    return '${t.day} ${bulan[t.month - 1]} ${t.year}';
  }

  // ======================= Aksi =======================

  Future<void> _simpan() async {
    if (!_kunci.currentState!.validate()) return;
    setState(() {
      _menyimpan = true;
      _error = null;
    });
    try {
      await FirebaseFirestore.instance
          .collection('pengguna')
          .doc(widget.id)
          .update({
        'nama': _nama.text.trim(),
        'id_kategori': _idKategori,
        // Admin tidak boleh mengubah peran akunnya sendiri.
        if (!_diriSendiri) 'peran': _peran,
      });
      if (!mounted) return;
      _info('Data ${_nama.text.trim()} berhasil diperbarui.');
      Navigator.pop(context);
    } on FirebaseException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Gagal menyimpan: ${e.message}';
        _menyimpan = false;
      });
    }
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

  Future<void> _ubahStatus() async {
    final target = !_aktif;
    final nama = _nama.text.trim().isEmpty ? 'Karyawan ini' : _nama.text.trim();
    final ya = await _konfirmasi(
      target ? 'Aktifkan akun?' : 'Nonaktifkan akun?',
      target
          ? '$nama bisa masuk ke aplikasi lagi.'
          : '$nama tidak bisa masuk ke aplikasi sampai akunnya diaktifkan kembali.',
      target ? 'Aktifkan' : 'Nonaktifkan',
    );
    if (!ya) return;

    setState(() => _mengubahStatus = true);
    try {
      await LayananPengguna.setAktif(widget.id, target);
      if (!mounted) return;
      setState(() => _aktif = target);
      _info(target ? 'Akun diaktifkan.' : 'Akun dinonaktifkan.');
    } catch (_) {
      _info('Status akun gagal diubah. Coba lagi.');
    } finally {
      if (mounted) setState(() => _mengubahStatus = false);
    }
  }

  Future<void> _resetSandi() async {
    if (_email.isEmpty) {
      _info('Email karyawan tidak ditemukan.');
      return;
    }
    final ya = await _konfirmasi(
      'Reset kata sandi?',
      'Tautan untuk membuat kata sandi baru akan dikirim ke $_email.',
      'Kirim tautan',
    );
    if (!ya) return;

    setState(() => _mengirimReset = true);
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: _email);
      _info('Tautan reset dikirim ke $_email.');
    } on FirebaseAuthException catch (e) {
      _info('Tautan gagal dikirim (${e.code}).');
    } finally {
      if (mounted) setState(() => _mengirimReset = false);
    }
  }

  // ======================= Komponen =======================

  InputDecoration _dekor(String hint, IconData ikon) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF9AA3B5)),
      prefixIcon: Icon(ikon, size: 20, color: _teksPudar),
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

  Widget _label(String teks, {bool wajib = true}) {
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
          children: [
            if (wajib)
              const TextSpan(
                text: ' *',
                style: TextStyle(color: Color(0xFFDC2626)),
              ),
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

  Widget _badgeStatus() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _aktif ? _hijauMuda : const Color(0xFFE6EAF5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: _aktif ? const Color(0xFF22C55E) : const Color(0xFF9CA3AF),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            _aktif ? 'Aktif' : 'Nonaktif',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: _aktif ? _hijau : const Color(0xFF4B5C8A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _ringkasan() {
    final nama = _nama.text.trim();
    final bergabung = _tanggal(widget.data['dibuat_pada']);
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: _hijauMuda,
            child: Text(
              nama.isEmpty ? '?' : nama[0].toUpperCase(),
              style: const TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: _hijau,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            nama.isEmpty ? '-' : nama,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: _teks,
            ),
          ),
          if (bergabung.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'Bergabung $bergabung',
              style: const TextStyle(fontSize: 12, color: _teksPudar),
            ),
          ],
        ],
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

  Widget _pilihPeran(String nilai, String judul, IconData ikon) {
    final dipilih = _peran == nilai;
    return Expanded(
      child: Opacity(
        opacity: _diriSendiri ? 0.55 : 1,
        child: GestureDetector(
          onTap: _diriSendiri ? null : () => setState(() => _peran = nilai),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: dipilih ? _hijauMuda : _isian,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: dipilih ? _hijau : Colors.transparent,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                Icon(ikon, size: 18, color: _hijau),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    judul,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: _teks,
                    ),
                  ),
                ),
                Icon(
                  dipilih
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 18,
                  color: dipilih ? _hijau : _teksPudar,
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
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Edit Data Karyawan',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: _teks,
                          ),
                        ),
                        Text(
                          'Perbarui profil, jabatan, dan akses',
                          style: TextStyle(fontSize: 12, color: _teksPudar),
                        ),
                      ],
                    ),
                  ),
                  _badgeStatus(),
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
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _nama,
                        builder: (context, _, __) => _ringkasan(),
                      ),

                      _kartu(
                        'Informasi Pribadi & Akun',
                        Icons.badge_outlined,
                        [
                          _label('Nama Lengkap'),
                          TextFormField(
                            controller: _nama,
                            textCapitalization: TextCapitalization.words,
                            decoration: _dekor(
                              'Nama lengkap karyawan',
                              Icons.person_outline,
                            ),
                            validator: (v) => (v == null || v.trim().length < 2)
                                ? 'Nama minimal 2 karakter'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          _label('Email Perusahaan', wajib: false),
                          TextFormField(
                            initialValue: _email,
                            readOnly: true,
                            style: const TextStyle(color: _teksPudar),
                            decoration:
                            _dekor('', Icons.mail_outline).copyWith(
                              suffixIcon: const Icon(
                                Icons.lock_outline,
                                size: 18,
                                color: _teksPudar,
                              ),
                            ),
                          ),
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Text(
                              'Email dipakai untuk login, jadi tidak bisa diubah dari sini.',
                              style:
                              TextStyle(fontSize: 11.5, color: _teksPudar),
                            ),
                          ),
                        ],
                      ),

                      _kartu(
                        'Keamanan & Kredensial',
                        Icons.lock_outline,
                        [
                          const Text(
                            'Kirim tautan ke email karyawan supaya ia bisa '
                                'membuat kata sandi baru.',
                            style: TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              color: _teksPudar,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: OutlinedButton.icon(
                              onPressed: _mengirimReset ? null : _resetSandi,
                              icon: _mengirimReset
                                  ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                                  : const Icon(Icons.restart_alt, size: 18),
                              label: const Text('Reset Kata Sandi'),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _hijau,
                                side: const BorderSide(color: _hijau),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),

                      _kartu(
                        'Penugasan',
                        Icons.work_outline,
                        [
                          _label('Jabatan / Divisi'),
                          StreamBuilder<List<Dokumen>>(
                            stream: LayananKategori.semua(),
                            builder: (context, snap) {
                              final dokumen = [
                                for (final d in snap.data ?? const <Dokumen>[])
                                  if (d.data['aktif'] == true ||
                                      d.id == _idKategori)
                                    d,
                              ]..sort(
                                    (a, b) => '${a.data['nama']}'
                                    .compareTo('${b.data['nama']}'),
                              );
                              final terpilih = dokumen
                                  .where((d) => d.id == _idKategori)
                                  .toList();
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  DropdownButtonFormField<String>(
                                    value: terpilih.isNotEmpty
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

                      _kartu(
                        'Peran Akses Sistem',
                        Icons.shield_outlined,
                        [
                          Row(
                            children: [
                              _pilihPeran(
                                'karyawan',
                                'Karyawan',
                                Icons.phone_android,
                              ),
                              const SizedBox(width: 10),
                              _pilihPeran(
                                'admin',
                                'Admin',
                                Icons.admin_panel_settings_outlined,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text(
                            _diriSendiri
                                ? 'Peran akunmu sendiri tidak bisa diubah.'
                                : _peran == 'admin'
                                ? 'Admin: mengelola karyawan, memvalidasi '
                                'pengajuan, melihat rekap dan gaji.'
                                : 'Karyawan: absen lewat scan QR, mengajukan '
                                'izin atau cuti, melihat riwayat dan gaji.',
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              color: _teksPudar,
                            ),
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
                                    color: _merah,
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
                            _menyimpan ? 'Menyimpan...' : 'Simpan Perubahan',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 52,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: _aktif ? _merah : _hijau,
                            side: BorderSide(
                              color: _aktif
                                  ? const Color(0xFFF3C6C6)
                                  : _hijau,
                            ),
                            backgroundColor: _aktif
                                ? const Color(0xFFFDF2F2)
                                : Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          // Admin tidak boleh menonaktifkan akunnya sendiri.
                          onPressed: (_diriSendiri || _mengubahStatus)
                              ? null
                              : _ubahStatus,
                          icon: _mengubahStatus
                              ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                              : Icon(
                            _aktif
                                ? Icons.person_off_outlined
                                : Icons.person_outline,
                            size: 20,
                          ),
                          label: Text(
                            _aktif ? 'Nonaktifkan Akun' : 'Aktifkan Akun',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                      if (_diriSendiri)
                        const Padding(
                          padding: EdgeInsets.only(top: 8),
                          child: Text(
                            'Akunmu sendiri tidak bisa dinonaktifkan.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12, color: _teksPudar),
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