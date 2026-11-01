import 'package:flutter/material.dart';

import '../../layanan/dokumen.dart';
import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_kategori.dart';
import '../../layanan/layanan_pengguna.dart';

class FormKaryawan extends StatefulWidget {
  const FormKaryawan({super.key});

  @override
  State<FormKaryawan> createState() => _FormKaryawanState();
}

class _FormKaryawanState extends State<FormKaryawan> {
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
        SnackBar(content: Text('Karyawan ${_nama.text.trim()} berhasil ditambahkan.')),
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tambah Karyawan')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _kunci,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nama,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama lengkap',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final e = v?.trim() ?? '';
                  if (e.isEmpty) return 'Email wajib diisi';
                  if (!e.contains('@')) return 'Format email tidak valid';
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _password,
                obscureText: _sembunyi,
                decoration: InputDecoration(
                  labelText: 'Password awal',
                  helperText: 'Minimal 6 karakter. Sampaikan ke karyawan.',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _sembunyi ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () => setState(() => _sembunyi = !_sembunyi),
                  ),
                ),
                validator: (v) =>
                (v == null || v.length < 6) ? 'Minimal 6 karakter' : null,
              ),
              const SizedBox(height: 12),
              StreamBuilder<List<Dokumen>>(
                stream: LayananKategori.aktif(),
                builder: (context, snap) {
                  final dokumen = snap.data ?? const <Dokumen>[];
                  return DropdownButtonFormField<String>(
                    value: dokumen.any((d) => d.id == _idKategori)
                        ? _idKategori
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Kategori pekerjaan',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final d in dokumen)
                        DropdownMenuItem(
                          value: d.id,
                          child: Text('${d.data['nama']}'),
                        ),
                    ],
                    onChanged: (v) => setState(() => _idKategori = v),
                    validator: (v) => v == null ? 'Pilih kategori' : null,
                  );
                },
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _menyimpan ? null : _simpan,
                child: _menyimpan
                    ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
                    : const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}