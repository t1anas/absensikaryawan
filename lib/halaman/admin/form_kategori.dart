import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_kategori.dart';
import '../../util/format.dart';

class FormKategori extends StatefulWidget {
  const FormKategori({super.key, this.id, this.data});

  /// Null = tambah baru. Terisi = edit.
  final String? id;
  final Map<String, dynamic>? data;

  @override
  State<FormKategori> createState() => _FormKategoriState();
}

class _FormKategoriState extends State<FormKategori> {
  final _kunci = GlobalKey<FormState>();
  late final TextEditingController _nama;
  late final TextEditingController _gaji;
  late TimeOfDay _masuk;
  late TimeOfDay _terlambat;
  late TimeOfDay _pulang;
  bool _menyimpan = false;
  String? _error;

  bool get _edit => widget.id != null;

  @override
  void initState() {
    super.initState();
    final d = widget.data;
    _nama = TextEditingController(text: d?['nama'] ?? '');
    _gaji = TextEditingController(
      text: d == null ? '' : (d['gaji_per_jam'] as num).round().toString(),
    );
    _masuk = jamDariString(d?['jam_masuk'] ?? '08:00');
    _terlambat = jamDariString(d?['batas_terlambat'] ?? '08:15');
    _pulang = jamDariString(d?['jam_pulang'] ?? '17:00');
  }

  @override
  void dispose() {
    _nama.dispose();
    _gaji.dispose();
    super.dispose();
  }

  Future<TimeOfDay?> _pilihJam(TimeOfDay awal) {
    return showTimePicker(
      context: context,
      initialTime: awal,
      builder: (c, child) => MediaQuery(
        data: MediaQuery.of(c).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
  }

  void _gagal(String pesan) {
    if (!mounted) return;
    setState(() {
      _error = pesan;
      _menyimpan = false;
    });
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
        nama: _nama.text,
        jamMasuk: _masuk,
        batasTerlambat: _terlambat,
        jamPulang: _pulang,
        gajiPerJam: int.parse(_gaji.text),
      );
      if (mounted) Navigator.pop(context);
    } on GalatLayanan catch (e) {
      _gagal(e.pesan);
    }
  }

  Widget _barisJam(String label, TimeOfDay nilai, ValueChanged<TimeOfDay> ubah) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: Text(
        jamKeString(nilai),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      onTap: () async {
        final hasil = await _pilihJam(nilai);
        if (hasil != null) setState(() => ubah(hasil));
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_edit ? 'Ubah Kategori' : 'Tambah Kategori'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _kunci,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nama,
                decoration: const InputDecoration(
                  labelText: 'Nama kategori',
                  border: OutlineInputBorder(),
                ),
                validator: (v) =>
                (v == null || v.trim().isEmpty) ? 'Nama wajib diisi' : null,
              ),
              const SizedBox(height: 12),
              _barisJam('Jam masuk', _masuk, (t) => _masuk = t),
              _barisJam('Batas terlambat', _terlambat, (t) => _terlambat = t),
              _barisJam('Jam pulang', _pulang, (t) => _pulang = t),
              const SizedBox(height: 12),
              TextFormField(
                controller: _gaji,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Gaji per jam (Rp)',
                  border: OutlineInputBorder(),
                ),
                validator: (v) {
                  final n = int.tryParse(v ?? '');
                  if (n == null || n <= 0) return 'Isi dengan angka lebih dari 0';
                  return null;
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