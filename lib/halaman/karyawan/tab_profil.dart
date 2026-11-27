import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_kategori.dart';
import '../../layanan/layanan_profil.dart';
import '../../layanan/layanan_sesi.dart';
import 'komponen.dart';

class TabProfil extends StatefulWidget {
  const TabProfil({super.key, required this.profil});

  final Map<String, dynamic> profil;

  @override
  State<TabProfil> createState() => _TabProfilState();
}

class _TabProfilState extends State<TabProfil> {
  final _picker = ImagePicker();
  bool _mengunggah = false;

  String get _uid => LayananSesi.uidSaya ?? '';

  @override
  void initState() {
    super.initState();
    // Kalau email baru sudah diverifikasi, samakan dengan data di Firestore.
    LayananProfil.sinkronEmail(_uid, widget.profil['email'] as String?);
  }

  void _info(String pesan) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  Future<void> _pilihFoto() async {
    if (_mengunggah) return;
    final adaFoto = LayananProfil.fotoDari(widget.profil) != null;

    final aksi = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Ambil foto'),
              onTap: () => Navigator.pop(ctx, 'kamera'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Pilih dari galeri'),
              onTap: () => Navigator.pop(ctx, 'galeri'),
            ),
            if (adaFoto)
              ListTile(
                leading: const Icon(Icons.delete_outline, color: Color(0xFF991B1B)),
                title: const Text(
                  'Hapus foto',
                  style: TextStyle(color: Color(0xFF991B1B)),
                ),
                onTap: () => Navigator.pop(ctx, 'hapus'),
              ),
          ],
        ),
      ),
    );
    if (aksi == null || !mounted) return;

    setState(() => _mengunggah = true);
    try {
      if (aksi == 'hapus') {
        await LayananProfil.hapusFoto(_uid);
        if (mounted) _info('Foto profil dihapus.');
      } else {
        final gambar = await _picker.pickImage(
          source: aksi == 'kamera' ? ImageSource.camera : ImageSource.gallery,
          maxWidth: 256,
          maxHeight: 256,
          imageQuality: 70,
        );
        if (gambar == null) return;
        await LayananProfil.ubahFoto(_uid, await gambar.readAsBytes());
        if (mounted) _info('Foto profil diperbarui.');
      }
    } on GalatLayanan catch (e) {
      if (mounted) _info(e.pesan);
    } catch (_) {
      if (mounted) _info('Foto tidak bisa diproses. Coba lagi.');
    } finally {
      if (mounted) setState(() => _mengunggah = false);
    }
  }

  Future<void> _ubahNama() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogIsian(
        judul: 'Ubah nama',
        isian: [_Isian('Nama lengkap', nilaiAwal: '${widget.profil['nama']}')],
        simpan: (n) => LayananProfil.ubahNama(_uid, n[0]),
      ),
    );
    if (ok == true && mounted) _info('Nama berhasil diperbarui.');
  }

  Future<void> _ubahEmail() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogIsian(
        judul: 'Ubah email',
        catatan: 'Tautan verifikasi akan dikirim ke email baru. Email berubah '
            'setelah tautan itu dibuka.',
        isian: [
          const _Isian('Email baru', tipe: TextInputType.emailAddress),
          const _Isian('Password saat ini', rahasia: true),
        ],
        simpan: (n) => LayananProfil.ubahEmail(n[0], n[1]),
      ),
    );
    if (ok == true && mounted) {
      _info('Tautan verifikasi dikirim. Buka email baru Anda untuk '
          'menyelesaikan perubahan.');
    }
  }

  Future<void> _ubahPassword() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => _DialogIsian(
        judul: 'Ubah password',
        isian: [
          const _Isian('Password saat ini', rahasia: true),
          const _Isian('Password baru', rahasia: true),
          const _Isian('Ulangi password baru', rahasia: true),
        ],
        simpan: (n) {
          if (n[1] != n[2]) {
            throw const GalatLayanan('Konfirmasi password tidak sama.');
          }
          return LayananProfil.ubahPassword(n[0], n[1]);
        },
      ),
    );
    if (ok == true && mounted) _info('Password berhasil diubah.');
  }

  Future<void> _konfirmasiKeluar() async {
    final ya = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar dari akun?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (ya == true) await LayananSesi.keluar();
  }

  Widget _avatar(String nama, Color warna) {
    final foto = LayananProfil.fotoDari(widget.profil);

    return GestureDetector(
      onTap: _pilihFoto,
      child: Stack(
        children: [
          CircleAvatar(
            radius: 38,
            backgroundColor: warna,
            backgroundImage: foto,
            child: foto == null
                ? Text(
              inisialNama(nama),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 26,
                fontWeight: FontWeight.w800,
              ),
            )
                : null,
          ),
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: warna,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.primary;
    final nama = '${widget.profil['nama']}';

    return Scaffold(
      backgroundColor: latarHalaman,
      body: Column(
        children: [
          const HeaderHalaman(judul: 'Profil'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                KartuPutih(
                  child: Column(
                    children: [
                      _avatar(nama, warna),
                      const SizedBox(height: 12),
                      Text(
                        nama,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.profil['email']}',
                        style: const TextStyle(color: warnaRedup, fontSize: 13),
                      ),
                      StreamBuilder<Map<String, dynamic>?>(
                        stream: LayananKategori.satu(
                          '${widget.profil['id_kategori']}',
                        ),
                        builder: (context, snap) {
                          final kategori = '${snap.data?['nama'] ?? ''}';
                          if (kategori.isEmpty) return const SizedBox.shrink();
                          return Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              kategori,
                              style: const TextStyle(
                                color: warnaRedup,
                                fontSize: 13,
                              ),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  color: Colors.white,
                  surfaceTintColor: Colors.transparent,
                  elevation: 1,
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      ListTile(
                        leading: const Icon(Icons.person_outline),
                        title: const Text('Ubah nama'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _ubahNama,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.email_outlined),
                        title: const Text('Ubah email'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _ubahEmail,
                      ),
                      const Divider(height: 1),
                      ListTile(
                        leading: const Icon(Icons.lock_outline),
                        title: const Text('Ubah password'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _ubahPassword,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  color: Colors.white,
                  surfaceTintColor: Colors.transparent,
                  elevation: 1,
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: ListTile(
                    leading: const Icon(Icons.logout, color: Color(0xFF991B1B)),
                    title: const Text(
                      'Keluar',
                      style: TextStyle(color: Color(0xFF991B1B)),
                    ),
                    onTap: _konfirmasiKeluar,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Isian {
  const _Isian(this.label, {this.rahasia = false, this.nilaiAwal = '', this.tipe});

  final String label;
  final bool rahasia;
  final String nilaiAwal;
  final TextInputType? tipe;
}

/// Dialog berisi beberapa kolom isian. Menutup dengan `true` kalau berhasil.
class _DialogIsian extends StatefulWidget {
  const _DialogIsian({
    required this.judul,
    required this.isian,
    required this.simpan,
    this.catatan,
  });

  final String judul;
  final String? catatan;
  final List<_Isian> isian;
  final Future<void> Function(List<String> nilai) simpan;

  @override
  State<_DialogIsian> createState() => _DialogIsianState();
}

class _DialogIsianState extends State<_DialogIsian> {
  final _kunci = GlobalKey<FormState>();
  late final List<TextEditingController> _kontrol = [
    for (final i in widget.isian) TextEditingController(text: i.nilaiAwal),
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

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.judul),
      content: Form(
        key: _kunci,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.catatan != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    widget.catatan!,
                    style: const TextStyle(fontSize: 12, color: warnaRedup),
                  ),
                ),
              for (var i = 0; i < widget.isian.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: TextFormField(
                    controller: _kontrol[i],
                    obscureText: widget.isian[i].rahasia,
                    keyboardType: widget.isian[i].tipe,
                    decoration: InputDecoration(
                      labelText: widget.isian[i].label,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (nilai) {
                      if (nilai == null || nilai.trim().isEmpty) {
                        return '${widget.isian[i].label} wajib diisi';
                      }
                      return null;
                    },
                  ),
                ),
              if (_galat != null)
                Text(
                  _galat!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _memuat ? null : () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _memuat ? null : _kirim,
          child: _memuat
              ? const SizedBox(
            height: 18,
            width: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
              : const Text('Simpan'),
        ),
      ],
    );
  }
}