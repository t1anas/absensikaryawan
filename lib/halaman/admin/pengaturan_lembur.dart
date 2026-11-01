import 'package:flutter/material.dart';

import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_pengaturan.dart';

class PengaturanLembur extends StatefulWidget {
  const PengaturanLembur({super.key});

  @override
  State<PengaturanLembur> createState() => _PengaturanLemburState();
}

class _PengaturanLemburState extends State<PengaturanLembur> {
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pengali Lembur')),
      body: _memuat
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _kunci,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Tarif lembur per jam = gaji per jam × pengali. '
                    'Contoh: gaji Rp 20.000 dengan pengali 1,5 menjadi Rp 30.000 per jam lembur.',
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _pengali,
                keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Pengali lembur',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                    LayananPengaturan.validasiPengali(v ?? ''),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.error,
                  ),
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