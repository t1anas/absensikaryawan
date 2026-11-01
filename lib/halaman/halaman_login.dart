import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class HalamanLogin extends StatefulWidget {
  const HalamanLogin({super.key});

  @override
  State<HalamanLogin> createState() => _HalamanLoginState();
}

class _HalamanLoginState extends State<HalamanLogin> {
  final _kunciForm = GlobalKey<FormState>();
  final _kontrolEmail = TextEditingController();
  final _kontrolPassword = TextEditingController();
  bool _sembunyikanPassword = true;
  bool _sedangMemuat = false;
  String? _pesanError;

  @override
  void dispose() {
    _kontrolEmail.dispose();
    _kontrolPassword.dispose();
    super.dispose();
  }

  Future<void> _masuk() async {
    if (!_kunciForm.currentState!.validate()) return;

    setState(() {
      _sedangMemuat = true;
      _pesanError = null;
    });

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _kontrolEmail.text.trim(),
        password: _kontrolPassword.text,
      );
      // Berhasil: GerbangAuth otomatis mengganti halaman.
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      setState(() {
        _pesanError = _terjemahkanError(e.code);
        _sedangMemuat = false;
      });
    }
  }

  String _terjemahkanError(String kode) {
    switch (kode) {
      case 'invalid-email':
        return 'Format email tidak valid.';
      case 'user-disabled':
        return 'Akun ini dinonaktifkan.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email atau password salah.';
      case 'too-many-requests':
        return 'Terlalu banyak percobaan. Coba lagi beberapa saat.';
      case 'network-request-failed':
        return 'Tidak ada koneksi internet.';
      default:
        return 'Login gagal. Silakan coba lagi.';
    }
  }

  OutlineInputBorder _garis(Color warna, [double lebar = 1]) {
    return OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: BorderSide(color: warna, width: lebar),
    );
  }

  InputDecoration _dekorasi(String petunjuk, {Widget? akhiran}) {
    final warna = Theme.of(context).colorScheme.primary;
    return InputDecoration(
      hintText: petunjuk,
      suffixIcon: akhiran,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: _garis(const Color(0xFFCBD5E1)),
      enabledBorder: _garis(const Color(0xFFCBD5E1)),
      focusedBorder: _garis(warna, 1.5),
    );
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
    final warna = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: const Color(0xFFF1F5F9),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              color: warna,
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
              child: SafeArea(
                bottom: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 36),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.black.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.qr_code_2,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Absensi QR',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Catat kehadiran harian dengan memindai QR Code, '
                          'dan ajukan izin langsung dari ponsel.',
                      style: TextStyle(color: Colors.white70, height: 1.4),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _kunciForm,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Masuk ke akun Anda',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 20),
                    _label('Email'),
                    TextFormField(
                      controller: _kontrolEmail,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: _dekorasi('nama@perusahaan.com'),
                      validator: (nilai) {
                        if (nilai == null || nilai.trim().isEmpty) {
                          return 'Email wajib diisi';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 16),
                    _label('Kata sandi'),
                    TextFormField(
                      controller: _kontrolPassword,
                      obscureText: _sembunyikanPassword,
                      onFieldSubmitted: (_) => _masuk(),
                      decoration: _dekorasi(
                        'Masukkan kata sandi',
                        akhiran: IconButton(
                          icon: Icon(
                            _sembunyikanPassword
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined,
                          ),
                          onPressed: () => setState(
                                () => _sembunyikanPassword = !_sembunyikanPassword,
                          ),
                        ),
                      ),
                      validator: (nilai) {
                        if (nilai == null || nilai.isEmpty) {
                          return 'Password wajib diisi';
                        }
                        return null;
                      },
                    ),
                    if (_pesanError != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        _pesanError!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _sedangMemuat ? null : _masuk,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _sedangMemuat
                          ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                          : const Text(
                        'Masuk',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Akun dibuat dan dikelola oleh admin perusahaan. '
                          'Tampilan setelah masuk menyesuaikan peran Anda.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}