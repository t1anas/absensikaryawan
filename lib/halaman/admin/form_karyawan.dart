// ---------- 1. IMPORT: file dan paket yang dipakai ----------
import 'package:flutter/material.dart'; // tampilan bawaan Flutter

import '../../layanan/dokumen.dart'; // bentuk data: id + isi dokumen
import '../../layanan/galat_layanan.dart'; // jenis kesalahan buatan aplikasi (GalatLayanan)
import '../../layanan/layanan_kategori.dart'; // ambil daftar kategori pekerjaan
import '../../layanan/layanan_pengguna.dart'; // fungsi data karyawan (tambahKaryawan)
import '../../util/format.dart'; // format angka, misalnya rupiah

// ---------- 2. PINTU LAYAR ----------
// Layar ini dibuka tanpa membawa data, karena isinya form kosong.
class FormKaryawan extends StatefulWidget {
  const FormKaryawan({super.key});

  @override
  State<FormKaryawan> createState() => _FormKaryawanState();
}

// ---------- 3. OTAK LAYAR ----------
class _FormKaryawanState extends State<FormKaryawan> {
  // ===== a. VARIABEL =====

  // Warna-warna yang dipakai di layar ini (nama warna = fungsinya).
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _latar = Color(0xFFF4F6FB);
  static const _isian = Color(0xFFEEF1FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);

  // Kunci untuk mengecek isian form (dipakai di validate()).
  final _kunci = GlobalKey<FormState>();

  // Tiga kolom isian: nama, email, kata sandi sementara.
  final _nama = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  // Jabatan/divisi yang dipilih. Kosong (null) sebelum admin memilih.
  String? _idKategori;

  // true = kata sandi disembunyikan (titik-titik). Berubah saat ikon mata diketuk.
  bool _sembunyi = true;

  // true = sedang menyimpan. Dipakai untuk mengunci tombol Simpan.
  bool _menyimpan = false;

  // Pesan kesalahan yang tampil di kotak merah (kosong = tidak ada error).
  String? _error;

  // Dipanggil saat layar ditutup: bersihkan ketiga kolom dari memori.
  @override
  void dispose() {
    _nama.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  // ===== b. AKSI (LOGIKA) =====

  // TOMBOL "Simpan & Buat Akun".
  // Urutannya: cek isian -> kunci tombol -> kirim data ke layanan
  //            -> berhasil: tutup layar / gagal: tampilkan pesan merah.
  Future<void> _simpan() async {
    // 1. Cek isian. Kalau ada yang salah (misal nama kosong), berhenti di sini.
    if (!_kunci.currentState!.validate()) return;

    // 2. Kunci tombol supaya tidak terklik dua kali, dan hapus error lama.
    setState(() {
      _menyimpan = true;
      _error = null;
    });

    try {
      // 3. Kirim data ke fungsi tambahKaryawan (ada di layanan_pengguna.dart).
      //    Fungsi itulah yang benar-benar membuat akun dan menyimpannya.
      await LayananPengguna.tambahKaryawan(
        nama: _nama.text.trim(),
        email: _email.text.trim(),
        password: _password.text,
        idKategori: _idKategori!,
      );
      if (!mounted) return;
      // 4. Berhasil: tampilkan pesan di bawah layar.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Karyawan ${_nama.text.trim()} berhasil ditambahkan.'),
        ),
      );
      // 5. Kembali ke daftar karyawan.
      Navigator.pop(context);
    } on GalatLayanan catch (e) {
      // 6. Gagal (misalnya email sudah terdaftar): layanan melempar GalatLayanan.
      //    Pesannya diteruskan ke _gagal supaya tampil di kotak merah.
      _gagal(e.pesan);
    }
  }

  // Menampilkan pesan error di kotak merah dan membuka kunci tombol lagi,
  // jadi admin bisa memperbaiki isian dan mencoba ulang tanpa pindah halaman.
  void _gagal(String pesan) {
    if (!mounted) return;
    setState(() {
      _error = pesan;
      _menyimpan = false;
    });
  }

  // ===== c. KOMPONEN (POTONGAN TAMPILAN) =====

  // Gaya kolom isian: latar biru muda, tanpa garis tepi, ikon di kiri,
  // dan (opsional) widget di kanan, misalnya ikon mata untuk password.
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
      // Garis hijau saat kolom sedang dipakai.
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: _hijau, width: 1.5),
      ),
      // Garis merah saat isian salah.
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

  // Tulisan kecil di atas kolom, selalu dengan tanda bintang merah (*)
  // karena semua kolom di form ini wajib diisi.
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

  // Keterangan kecil di bawah kolom, dengan ikon "i" di depannya.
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

  // Kartu putih berjudul. Dipakai untuk mengelompokkan isi form
  // (Informasi Pribadi & Akun, Penugasan).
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

  // Lingkaran avatar di bagian atas. Kosong: ikon orang.
  // Setelah nama diketik: huruf pertama nama (berubah langsung saat mengetik).
  Widget _avatar() {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.symmetric(vertical: 20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Center(
        // Digambar ulang setiap isi kolom nama berubah.
        child: ValueListenableBuilder<TextEditingValue>(
          valueListenable: _nama,
          builder: (context, v, _) {
            // Huruf pertama nama (kosong kalau belum mengetik).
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

  // Kotak hijau di bawah dropdown jabatan: jam kerja dan gaji dari kategori
  // yang dipilih. Datanya (k) adalah isi dokumen kategori pekerjaan.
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

  // ===== d. BUILD: MERANGKAI SEMUA POTONGAN MENJADI SATU LAYAR =====
  // Susunan dari atas ke bawah:
  //   Header (tombol kembali dan judul)
  //   -> Avatar
  //   -> Kartu "Informasi Pribadi & Akun" (nama, email, kata sandi)
  //   -> Kartu "Penugasan" (jabatan, dan kotak hijau jam kerja)
  //   -> Kotak error merah (kalau ada)
  //   -> Tombol "Simpan & Buat Akun"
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
                  // Tombol kembali ke daftar karyawan.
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

            // ---------- Isi form (bisa di-scroll) ----------
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Form(
                  key: _kunci,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _avatar(),

                      // ----- Kartu 1: Informasi Pribadi & Akun -----
                      _kartu(
                        'Informasi Pribadi & Akun',
                        Icons.badge_outlined,
                        [
                          // Kolom 1: Nama
                          _label('Nama Lengkap'),
                          TextFormField(
                            controller: _nama,
                            textCapitalization: TextCapitalization.words,
                            decoration: _dekor(
                              'cth. Rian Hidayat, S.Kom',
                              Icons.person_outline,
                            ),
                            // Aturan isian: nama tidak boleh kosong.
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Nama wajib diisi'
                                : null,
                          ),
                          const SizedBox(height: 14),

                          // Kolom 2: Email
                          _label('Email Perusahaan'),
                          TextFormField(
                            controller: _email,
                            keyboardType: TextInputType.emailAddress,
                            decoration: _dekor(
                              'cth. rian.hidayat@perusahaan.co.id',
                              Icons.mail_outline,
                            ),
                            // Aturan isian: tidak boleh kosong dan harus ada tanda @.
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

                          // Kolom 3: Kata sandi sementara
                          _label('Kata Sandi Sementara'),
                          TextFormField(
                            controller: _password,
                            // Titik-titik kalau _sembunyi true.
                            obscureText: _sembunyi,
                            decoration: _dekor(
                              'Minimal 6 karakter',
                              Icons.lock_outline,
                              // Ikon mata di kanan kolom. Diketuk = balik status
                              // _sembunyi lalu layar digambar ulang.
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
                            // Aturan isian: minimal 6 karakter.
                            validator: (v) => (v == null || v.length < 6)
                                ? 'Minimal 6 karakter'
                                : null,
                          ),
                          _bantuan(
                            'Minimal 6 karakter. Sampaikan ke karyawan.',
                          ),
                        ],
                      ),

                      // ----- Kartu 2: Penugasan (dropdown jabatan) -----
                      _kartu(
                        'Penugasan',
                        Icons.work_outline,
                        [
                          _label('Jabatan / Divisi'),
                          // StreamBuilder = terhubung langsung ke database.
                          // Hanya kategori yang AKTIF yang bisa dipilih.
                          StreamBuilder<List<Dokumen>>(
                            stream: LayananKategori.aktif(),
                            builder: (context, snap) {
                              final dokumen = snap.data ?? const <Dokumen>[];
                              // Jabatan yang sedang terpilih (untuk kotak hijau).
                              final terpilih = dokumen
                                  .where((d) => d.id == _idKategori)
                                  .toList();
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  DropdownButtonFormField<String>(
                                    // Tampilkan pilihan hanya kalau masih ada di daftar.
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
                                    // Pilihan baru disimpan ke _idKategori.
                                    onChanged: (v) =>
                                        setState(() => _idKategori = v),
                                    // Aturan isian: jabatan wajib dipilih.
                                    validator: (v) =>
                                    v == null ? 'Pilih jabatan' : null,
                                  ),
                                  // Kotak hijau jam kerja dan gaji,
                                  // hanya muncul kalau ada jabatan terpilih.
                                  if (terpilih.isNotEmpty)
                                    _infoKategori(terpilih.first.data),
                                ],
                              );
                            },
                          ),
                        ],
                      ),

                      // ----- Kotak error merah (hanya muncul kalau _error terisi) -----
                      // Isinya datang dari fungsi _gagal.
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

                      // ----- TOMBOL "Simpan & Buat Akun" -----
                      // Memanggil fungsi _simpan. Dikunci (null) saat sedang menyimpan.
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
                          // Ikon berubah jadi lingkaran putar saat menyimpan.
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
                          // Tulisan tombol berubah saat menyimpan.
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