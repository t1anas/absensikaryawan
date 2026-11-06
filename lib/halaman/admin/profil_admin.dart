import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_kategori.dart';
import '../../layanan/layanan_profil.dart';
import '../../layanan/layanan_sesi.dart';

class ProfilAdmin extends StatefulWidget {
  const ProfilAdmin({super.key, required this.profil});

  final Map<String, dynamic> profil;

  @override
  State<ProfilAdmin> createState() => _ProfilAdminState();
}

class _ProfilAdminState extends State<ProfilAdmin> {
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _biru = Color(0xFF3B6FD4);
  static const _biruMuda = Color(0xFFE4ECFB);
  static const _kuning = Color(0xFFB45309);
  static const _kuningMuda = Color(0xFFFFF4E5);
  static const _latar = Color(0xFFF4F6FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);
  static const _merah = Color(0xFFB91C1C);

  final _picker = ImagePicker();
  bool _mengunggah = false;

  String get _uid => LayananSesi.uidSaya ?? '';

  /// Data terbaru dari Firestore (diperbarui oleh StreamBuilder di bawah).
  late Map<String, dynamic> _data = widget.profil;

  late final Stream<DocumentSnapshot<Map<String, dynamic>>> _dokumen =
  FirebaseFirestore.instance.collection('pengguna').doc(_uid).snapshots();

  @override
  void initState() {
    super.initState();
    // Kalau email baru sudah diverifikasi, samakan dengan data di Firestore.
    LayananProfil.sinkronEmail(_uid, widget.profil['email'] as String?);
  }

  void _info(String pesan) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  // ======================= Aksi =======================

  Future<void> _ubahNama() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogIsian(
        judul: 'Ubah nama',
        ikon: Icons.person_outline,
        warna: _hijau,
        latar: _hijauMuda,
        isian: [
          _Isian(
            'Nama lengkap',
            Icons.person_outline,
            hint: 'Nama lengkap',
            nilaiAwal: '${_data['nama'] ?? ''}',
          ),
        ],
        simpan: (n) => LayananProfil.ubahNama(_uid, n[0]),
      ),
    );
    if (ok == true) _info('Nama berhasil diperbarui.');
  }

  Future<void> _ubahEmail() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogIsian(
        judul: 'Ubah email',
        ikon: Icons.mail_outline,
        warna: _biru,
        latar: _biruMuda,
        catatan: 'Tautan verifikasi akan dikirim ke email baru. Email berubah '
            'setelah tautan itu dibuka.',
        isian: const [
          _Isian(
            'Email baru',
            Icons.mail_outline,
            hint: 'nama@email.com',
            tipe: TextInputType.emailAddress,
          ),
          _Isian(
            'Password saat ini',
            Icons.lock_outline,
            hint: 'Masukkan password',
            rahasia: true,
          ),
        ],
        simpan: (n) => LayananProfil.ubahEmail(n[0], n[1]),
      ),
    );
    if (ok == true) {
      _info('Tautan verifikasi dikirim. Buka email baru Anda untuk '
          'menyelesaikan perubahan.');
    }
  }

  Future<void> _ubahPassword() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogIsian(
        judul: 'Ubah password',
        ikon: Icons.lock_outline,
        warna: _kuning,
        latar: _kuningMuda,
        catatan: 'Password baru minimal 6 karakter.',
        isian: const [
          _Isian(
            'Password saat ini',
            Icons.lock_outline,
            hint: 'Masukkan password lama',
            rahasia: true,
          ),
          _Isian(
            'Password baru',
            Icons.lock_reset,
            hint: 'Minimal 6 karakter',
            rahasia: true,
          ),
          _Isian(
            'Ulangi password baru',
            Icons.lock_reset,
            hint: 'Ketik ulang password baru',
            rahasia: true,
          ),
        ],
        simpan: (n) {
          if (n[1] != n[2]) {
            throw const GalatLayanan('Konfirmasi password tidak sama.');
          }
          return LayananProfil.ubahPassword(n[0], n[1]);
        },
      ),
    );
    if (ok == true) _info('Password berhasil diubah.');
  }

  Future<void> _keluar() async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ya != true || !mounted) return;
    // Tutup halaman ini dulu supaya tidak tertinggal di atas layar masuk.
    Navigator.of(context).popUntil((route) => route.isFirst);
    await LayananSesi.keluar();
  }

  Future<void> _pilihFoto() async {
    if (_mengunggah) return;
    final adaFoto = LayananProfil.fotoDari(_data) != null;

    final aksi = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Foto profil',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: _teks,
                ),
              ),
              const SizedBox(height: 2),
              const Text(
                'Foto dikecilkan otomatis supaya ringan.',
                style: TextStyle(fontSize: 12, color: _teksPudar),
              ),
              const SizedBox(height: 8),
              _pilihanFoto(
                ctx,
                'kamera',
                'Ambil foto',
                Icons.photo_camera_outlined,
                _hijau,
                _hijauMuda,
              ),
              _pilihanFoto(
                ctx,
                'galeri',
                'Pilih dari galeri',
                Icons.photo_library_outlined,
                _biru,
                _biruMuda,
              ),
              if (adaFoto)
                _pilihanFoto(
                  ctx,
                  'hapus',
                  'Hapus foto',
                  Icons.delete_outline,
                  _merah,
                  const Color(0xFFFDECEC),
                  warnaTeks: _merah,
                ),
            ],
          ),
        ),
      ),
    );
    if (aksi == null || !mounted) return;

    setState(() => _mengunggah = true);
    try {
      if (aksi == 'hapus') {
        await LayananProfil.hapusFoto(_uid);
        _info('Foto profil dihapus.');
      } else {
        final gambar = await _picker.pickImage(
          source: aksi == 'kamera' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 256,
          maxHeight: 256,
          imageQuality: 70,
        );
        if (gambar == null) return;
        await LayananProfil.ubahFoto(_uid, await gambar.readAsBytes());
        _info('Foto profil diperbarui.');
      }
    } on GalatLayanan catch (e) {
      _info(e.pesan);
    } catch (_) {
      _info('Foto tidak bisa diproses. Coba lagi.');
    } finally {
      if (mounted) setState(() => _mengunggah = false);
    }
  }

  Widget _pilihanFoto(
      BuildContext ctx,
      String nilai,
      String judul,
      IconData ikon,
      Color warna,
      Color latar, {
        Color warnaTeks = _teks,
      }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.pop(ctx, nilai),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: latar,
                borderRadius: BorderRadius.circular(11),
              ),
              child: Icon(ikon, size: 20, color: warna),
            ),
            const SizedBox(width: 12),
            Text(
              judul,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: warnaTeks,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _avatar(String inisial, ImageProvider? foto) {
    return Column(
      children: [
        GestureDetector(
          onTap: _pilihFoto,
          child: Stack(
            children: [
              CircleAvatar(
                radius: 40,
                backgroundColor: _hijauMuda,
                backgroundImage: foto,
                child: foto == null
                    ? Text(
                  inisial,
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w800,
                    color: _hijau,
                  ),
                )
                    : null,
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: _hijau,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2.5),
                  ),
                  child: _mengunggah
                      ? const SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                      : const Icon(
                    Icons.photo_camera,
                    size: 14,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Ketuk avatar untuk mengganti foto',
          style: TextStyle(fontSize: 11.5, color: _hijau),
        ),
      ],
    );
  }

  // ======================= Komponen =======================

  Widget _baris({
    required IconData ikon,
    required Color warna,
    required Color latar,
    required String judul,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color: latar,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(ikon, size: 18, color: warna),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                judul,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: _teks,
                ),
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF9AA3B5)),
          ],
        ),
      ),
    );
  }

  Widget _label(String teks, Color warna, Color latar) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        teks,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: warna,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _latar,
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: _dokumen,
        builder: (context, snap) {
          final data = snap.data?.data() ?? widget.profil;
          _data = data;

          final nama = '${data['nama'] ?? ''}'.trim();
          final email = '${data['email'] ?? ''}';
          final inisial = nama.isEmpty ? '?' : nama[0].toUpperCase();
          final peran = '${data['peran']}' == 'admin' ? 'Administrator' : 'Karyawan';

          return SingleChildScrollView(
            child: Column(
              children: [
                // ---------- Header ----------
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.only(bottom: 70),
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF0B5D52), Color(0xFF13806F)],
                    ),
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.pop(context),
                            icon: const Icon(
                              Icons.arrow_back,
                              color: Colors.white,
                            ),
                          ),
                          const Text(
                            'Profil',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // ---------- Isi (naik menimpa header) ----------
                Transform.translate(
                  offset: const Offset(0, -48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 20,
                            horizontal: 16,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            children: [
                              _avatar(inisial, LayananProfil.fotoDari(data)),
                              const SizedBox(height: 12),
                              Text(
                                nama.isEmpty ? '-' : nama,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: _teks,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                email,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: _teksPudar,
                                ),
                              ),
                              const SizedBox(height: 10),
                              StreamBuilder<Map<String, dynamic>?>(
                                stream: LayananKategori.satu(
                                  '${data['id_kategori']}',
                                ),
                                builder: (context, snapKategori) {
                                  final kategori =
                                      '${snapKategori.data?['nama'] ?? ''}';
                                  return Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    alignment: WrapAlignment.center,
                                    children: [
                                      _label(peran, _hijau, _hijauMuda),
                                      if (kategori.isNotEmpty)
                                        _label(
                                          kategori,
                                          const Color(0xFF4B5C8A),
                                          const Color(0xFFEEF1FB),
                                        ),
                                    ],
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        const Padding(
                          padding: EdgeInsets.only(left: 4, bottom: 8),
                          child: Text(
                            'AKUN',
                            style: TextStyle(
                              fontSize: 11.5,
                              letterSpacing: 0.8,
                              fontWeight: FontWeight.w600,
                              color: _teksPudar,
                            ),
                          ),
                        ),
                        Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(18),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              _baris(
                                ikon: Icons.person_outline,
                                warna: _hijau,
                                latar: _hijauMuda,
                                judul: 'Ubah nama',
                                onTap: _ubahNama,
                              ),
                              const Divider(height: 1, color: Color(0xFFEDEFF5)),
                              _baris(
                                ikon: Icons.mail_outline,
                                warna: _biru,
                                latar: _biruMuda,
                                judul: 'Ubah email',
                                onTap: _ubahEmail,
                              ),
                              const Divider(height: 1, color: Color(0xFFEDEFF5)),
                              _baris(
                                ikon: Icons.lock_outline,
                                warna: _kuning,
                                latar: _kuningMuda,
                                judul: 'Ubah password',
                                onTap: _ubahPassword,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        SizedBox(
                          height: 50,
                          child: OutlinedButton.icon(
                            onPressed: _keluar,
                            icon: const Icon(Icons.logout, size: 20),
                            label: const Text(
                              'Keluar',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _merah,
                              backgroundColor: const Color(0xFFFDF2F2),
                              side: const BorderSide(color: Color(0xFFF3C6C6)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _Isian {
  const _Isian(
      this.label,
      this.ikon, {
        this.hint = '',
        this.rahasia = false,
        this.nilaiAwal = '',
        this.tipe,
      });

  final String label;
  final IconData ikon;
  final String hint;
  final bool rahasia;
  final String nilaiAwal;
  final TextInputType? tipe;
}

/// Dialog berisi beberapa kolom isian. Menutup dengan `true` kalau berhasil.
class _DialogIsian extends StatefulWidget {
  const _DialogIsian({
    required this.judul,
    required this.ikon,
    required this.warna,
    required this.latar,
    required this.isian,
    required this.simpan,
    this.catatan,
  });

  final String judul;
  final IconData ikon;
  final Color warna;
  final Color latar;
  final String? catatan;
  final List<_Isian> isian;
  final Future<void> Function(List<String> nilai) simpan;

  @override
  State<_DialogIsian> createState() => _DialogIsianState();
}

class _DialogIsianState extends State<_DialogIsian> {
  static const _hijau = Color(0xFF0B5D52);
  static const _isian = Color(0xFFEEF1FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);

  final _kunci = GlobalKey<FormState>();
  late final List<TextEditingController> _kontrol = [
    for (final i in widget.isian) TextEditingController(text: i.nilaiAwal),
  ];
  // true = isian disembunyikan (titik-titik). Hanya dipakai untuk password.
  late final List<bool> _sembunyi = [
    for (final i in widget.isian) i.rahasia,
  ];
  bool _memuat = false;
  String? _galat;

  @override
  void dispose() {
    for (final k in _kontrol) {
      k.dispose();
    }
    super.dispose();
  }

  Future<void> _kirim() async {
    if (!_kunci.currentState!.validate()) return;

    setState(() {
      _memuat = true;
      _galat = null;
    });

    try {
      await widget.simpan([for (final k in _kontrol) k.text]);
      if (!mounted) return;
      Navigator.pop(context, true);
    } on GalatLayanan catch (e) {
      if (!mounted) return;
      setState(() {
        _galat = e.pesan;
        _memuat = false;
      });
    }
  }

  InputDecoration _dekor(int i) {
    final isian = widget.isian[i];
    return InputDecoration(
      hintText: isian.hint,
      hintStyle: const TextStyle(fontSize: 14, color: Color(0xFF9AA3B5)),
      prefixIcon: Icon(isian.ikon, size: 20, color: _teksPudar),
      suffixIcon: isian.rahasia
          ? IconButton(
        tooltip: _sembunyi[i] ? 'Tampilkan' : 'Sembunyikan',
        icon: Icon(
          _sembunyi[i]
              ? Icons.visibility_off_outlined
              : Icons.visibility_outlined,
          size: 20,
          color: _teksPudar,
        ),
        onPressed: () => setState(() => _sembunyi[i] = !_sembunyi[i]),
      )
          : null,
      filled: true,
      fillColor: _isian,
      contentPadding: const EdgeInsets.symmetric(vertical: 15, horizontal: 12),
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

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Form(
          key: _kunci,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---------- Judul ----------
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: widget.latar,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(widget.ikon, size: 21, color: widget.warna),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      widget.judul,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _teks,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // ---------- Catatan ----------
              if (widget.catatan != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 14),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: widget.latar,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Icon(
                          Icons.info_outline,
                          size: 16,
                          color: widget.warna,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.catatan!,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.4,
                            color: widget.warna,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // ---------- Isian ----------
              for (var i = 0; i < widget.isian.length; i++) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    widget.isian[i].label,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _teksPudar,
                    ),
                  ),
                ),
                TextFormField(
                  controller: _kontrol[i],
                  obscureText: _sembunyi[i],
                  keyboardType: widget.isian[i].tipe,
                  autocorrect: !widget.isian[i].rahasia,
                  enableSuggestions: !widget.isian[i].rahasia,
                  decoration: _dekor(i),
                  validator: (nilai) {
                    if (nilai == null || nilai.trim().isEmpty) {
                      return '${widget.isian[i].label} wajib diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 14),
              ],

              // ---------- Galat ----------
              if (_galat != null)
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
                          _galat!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFFB91C1C),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // ---------- Tombol ----------
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 46,
                      child: OutlinedButton(
                        onPressed:
                        _memuat ? null : () => Navigator.pop(context, false),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _teks,
                          side: const BorderSide(color: Color(0xFFD1D5DB)),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Text('Batal'),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 46,
                      child: FilledButton(
                        onPressed: _memuat ? null : _kirim,
                        style: FilledButton.styleFrom(
                          backgroundColor: _hijau,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: _memuat
                            ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                            : const Text(
                          'Simpan',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}