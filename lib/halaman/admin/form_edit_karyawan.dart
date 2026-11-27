// ---------- 1. IMPORT: file dan paket yang dipakai ----------
import 'package:cloud_firestore/cloud_firestore.dart'; // database Firestore
import 'package:firebase_auth/firebase_auth.dart'; // login (dipakai untuk reset sandi)
import 'package:flutter/material.dart'; // tampilan bawaan Flutter

import '../../layanan/dokumen.dart'; // bentuk data: id + isi dokumen
import '../../layanan/layanan_kategori.dart'; // ambil daftar kategori pekerjaan
import '../../layanan/layanan_pengguna.dart'; // fungsi data karyawan (setAktif)
import '../../layanan/layanan_sesi.dart'; // tahu siapa yang sedang login
import '../../util/format.dart'; // format angka, misalnya rupiah

// ---------- 2. PINTU LAYAR ----------
// Layar ini WAJIB dibuka dengan membawa dua hal:
//   id   = kode dokumen karyawan di database
//   data = isi data karyawan (nama, email, peran, dst.)
class FormEditKaryawan extends StatefulWidget {
  const FormEditKaryawan({super.key, required this.id, required this.data});

  final String id;
  final Map<String, dynamic> data;

  @override
  State<FormEditKaryawan> createState() => _FormEditKaryawanState();
}

// ---------- 3. OTAK LAYAR ----------
class _FormEditKaryawanState extends State<FormEditKaryawan> {
  // ===== a. VARIABEL =====

  // Warna-warna yang dipakai di layar ini (nama warna = fungsinya).
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _latar = Color(0xFFF4F6FB);
  static const _isian = Color(0xFFEEF1FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);
  static const _merah = Color(0xFFB91C1C);

  // Kunci untuk mengecek isian form (dipakai di validate()).
  final _kunci = GlobalKey<FormState>();

  // Isi kolom nama. Awalnya diisi nama karyawan yang sedang diedit.
  late final TextEditingController _nama =
  TextEditingController(text: '${widget.data['nama'] ?? ''}');

  // Jabatan/divisi yang dipilih. Awalnya mengikuti data karyawan.
  late String? _idKategori = widget.data['id_kategori'] as String?;

  // Peran yang dipilih: 'admin' atau 'karyawan'.
  late String _peran =
  '${widget.data['peran']}' == 'admin' ? 'admin' : 'karyawan';

  // Status akun saat ini: true = aktif, false = nonaktif.
  late bool _aktif = widget.data['aktif'] == true;

  // Penanda "sedang bekerja", dipakai untuk mengunci tombol dan memutar loading.
  bool _menyimpan = false;
  bool _mengubahStatus = false;
  bool _mengirimReset = false;

  // Pesan kesalahan yang tampil di kotak merah (kosong = tidak ada error).
  String? _error;

  // true kalau yang sedang diedit adalah akun admin yang sedang login.
  // Dipakai untuk mengunci peran dan tombol nonaktifkan.
  bool get _diriSendiri => widget.id == LayananSesi.uidSaya;

  // Email karyawan, dirapikan dari spasi.
  String get _email => '${widget.data['email'] ?? ''}'.trim();

  // Dipanggil saat layar ditutup: bersihkan kolom nama dari memori.
  @override
  void dispose() {
    _nama.dispose();
    super.dispose();
  }

  // Menampilkan pesan singkat di bagian bawah layar (snackbar).
  void _info(String pesan) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  // Mengubah tanggal dari database menjadi tulisan, misalnya "5 Nov 2026".
  // Dipakai untuk tulisan "Bergabung ...".
  String _tanggal(dynamic v) {
    if (v is! Timestamp) return '';
    const bulan = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final t = v.toDate();
    return '${t.day} ${bulan[t.month - 1]} ${t.year}';
  }

  // ===== b. AKSI (LOGIKA) =====

  // TOMBOL "Simpan Perubahan".
  // Urutannya: cek isian -> kunci tombol -> simpan ke database -> tutup layar.
  Future<void> _simpan() async {
    // 1. Cek isian. Kalau ada yang salah (misal nama terlalu pendek), berhenti.
    if (!_kunci.currentState!.validate()) return;

    // 2. Kunci tombol supaya tidak terklik dua kali, dan hapus error lama.
    setState(() {
      _menyimpan = true;
      _error = null;
    });
    try {
      // 3. Ubah dokumen karyawan di Firestore. Hanya field yang disebut yang berubah.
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
      // 4. Berhasil: tampilkan pesan, lalu kembali ke daftar.
      _info('Data ${_nama.text.trim()} berhasil diperbarui.');
      Navigator.pop(context);
    } on FirebaseException catch (e) {
      // 5. Gagal: tampilkan pesan merah dan aktifkan tombol lagi.
      if (!mounted) return;
      setState(() {
        _error = 'Gagal menyimpan: ${e.message}';
        _menyimpan = false;
      });
    }
  }

  // DIALOG "YAKIN?". Dipakai ulang oleh reset sandi dan ubah status.
  // Hasilnya true kalau admin menekan tombol setuju, false kalau Batal.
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

  // TOMBOL "Nonaktifkan Akun" / "Aktifkan Akun".
  // Urutannya: tanya "yakin?" -> simpan status baru -> perbarui tampilan.
  Future<void> _ubahStatus() async {
    // Status baru = kebalikan dari status sekarang.
    final target = !_aktif;
    final nama = _nama.text.trim().isEmpty ? 'Karyawan ini' : _nama.text.trim();

    // Tanya admin dulu. Isi pertanyaan berbeda untuk aktifkan dan nonaktifkan.
    final ya = await _konfirmasi(
      target ? 'Aktifkan akun?' : 'Nonaktifkan akun?',
      target
          ? '$nama bisa masuk ke aplikasi lagi.'
          : '$nama tidak bisa masuk ke aplikasi sampai akunnya diaktifkan kembali.',
      target ? 'Aktifkan' : 'Nonaktifkan',
    );
    // Kalau admin menekan Batal, berhenti di sini.
    if (!ya) return;

    // Kunci tombol selama proses penyimpanan.
    setState(() => _mengubahStatus = true);
    try {
      // Simpan status baru ke database (fungsinya ada di layanan_pengguna.dart).
      await LayananPengguna.setAktif(widget.id, target);
      if (!mounted) return;
      // Perbarui label Aktif/Nonaktif di layar.
      setState(() => _aktif = target);
      _info(target ? 'Akun diaktifkan.' : 'Akun dinonaktifkan.');
    } catch (_) {
      _info('Status akun gagal diubah. Coba lagi.');
    } finally {
      // Apa pun hasilnya, buka kunci tombol lagi.
      if (mounted) setState(() => _mengubahStatus = false);
    }
  }

  // TOMBOL "Reset Kata Sandi".
  // Admin tidak mengetik password baru. Aplikasi mengirim TAUTAN ke email
  // karyawan, dan karyawan sendiri yang membuat sandi barunya.
  Future<void> _resetSandi() async {
    // Tanpa email, tidak ada tujuan pengiriman.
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
      // Perintah Firebase Authentication untuk mengirim email reset.
      await FirebaseAuth.instance.sendPasswordResetEmail(email: _email);
      _info('Tautan reset dikirim ke $_email.');
    } on FirebaseAuthException catch (e) {
      _info('Tautan gagal dikirim (${e.code}).');
    } finally {
      if (mounted) setState(() => _mengirimReset = false);
    }
  }

  // ===== c. KOMPONEN (POTONGAN TAMPILAN) =====

  // Gaya kolom isian: latar biru muda, tanpa garis tepi, dengan ikon di kiri.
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

  // Tulisan kecil di atas kolom. Kalau wajib, ada tanda bintang merah (*).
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

  // Kartu putih berjudul. Dipakai untuk mengelompokkan isi layar
  // (Informasi, Keamanan, Penugasan, Peran).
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

  // Label bulat "Aktif" / "Nonaktif" di pojok kanan atas.
  // Warnanya mengikuti variabel _aktif.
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
          // Titik kecil: hijau kalau aktif, abu-abu kalau nonaktif.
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

  // Kartu ringkasan di paling atas: huruf avatar, nama, dan tanggal bergabung.
  // Nama ikut berubah saat admin mengetik di kolom nama.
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
          // Lingkaran avatar berisi huruf pertama nama.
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
          // Tulisan "Bergabung ..." hanya muncul kalau tanggalnya ada.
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

  // Satu pilihan peran (kotak "Karyawan" atau "Admin").
  // Kalau yang diedit akun sendiri, kotaknya dipudarkan dan tidak bisa diketuk.
  Widget _pilihPeran(String nilai, String judul, IconData ikon) {
    final dipilih = _peran == nilai; // apakah kotak ini yang sedang terpilih?
    return Expanded(
      child: Opacity(
        // Pudar (0.55) kalau akun sendiri, normal (1) kalau bukan.
        opacity: _diriSendiri ? 0.55 : 1,
        child: GestureDetector(
          // onTap diisi null = tidak bisa diketuk. Kalau bukan akun sendiri,
          // ketukan menyimpan pilihan baru ke _peran dan menggambar ulang layar.
          onTap: _diriSendiri ? null : () => setState(() => _peran = nilai),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              // Kotak terpilih: latar hijau muda dan garis hijau.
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
                // Bulatan radio: terisi kalau terpilih.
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

  // ===== d. BUILD: MERANGKAI SEMUA POTONGAN MENJADI SATU LAYAR =====
  // Susunan dari atas ke bawah:
  //   Header (tombol kembali, judul, label status)
  //   -> Ringkasan (avatar dan nama)
  //   -> Kartu Informasi (nama, email)
  //   -> Kartu Keamanan (reset kata sandi)
  //   -> Kartu Penugasan (jabatan)
  //   -> Kartu Peran
  //   -> Kotak error (kalau ada)
  //   -> Tombol Simpan Perubahan
  //   -> Tombol Nonaktifkan / Aktifkan Akun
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

            // ---------- Isi (bisa di-scroll) ----------
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                child: Form(
                  key: _kunci,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Ringkasan digambar ulang setiap isi kolom nama berubah.
                      ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _nama,
                        builder: (context, _, __) => _ringkasan(),
                      ),

                      // ----- Kartu 1: Informasi Pribadi & Akun -----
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
                            // Aturan isian: nama minimal 2 karakter.
                            validator: (v) => (v == null || v.trim().length < 2)
                                ? 'Nama minimal 2 karakter'
                                : null,
                          ),
                          const SizedBox(height: 14),
                          _label('Email Perusahaan', wajib: false),
                          // Email hanya dibaca (readOnly), tidak bisa diubah
                          // karena dipakai untuk login.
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

                      // ----- Kartu 2: Keamanan (tombol reset kata sandi) -----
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
                              // Dikunci (null) selama email reset sedang dikirim.
                              onPressed: _mengirimReset ? null : _resetSandi,
                              // Ikon berubah jadi lingkaran putar saat mengirim.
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

                      // ----- Kartu 3: Penugasan (dropdown jabatan) -----
                      _kartu(
                        'Penugasan',
                        Icons.work_outline,
                        [
                          _label('Jabatan / Divisi'),
                          // StreamBuilder = terhubung langsung ke database,
                          // jadi daftar jabatan ikut berubah kalau kategori berubah.
                          StreamBuilder<List<Dokumen>>(
                            stream: LayananKategori.semua(),
                            builder: (context, snap) {
                              // Daftar jabatan yang boleh dipilih: yang aktif,
                              // ditambah jabatan karyawan ini sekarang (walau nonaktif).
                              final dokumen = [
                                for (final d in snap.data ?? const <Dokumen>[])
                                  if (d.data['aktif'] == true ||
                                      d.id == _idKategori)
                                    d,
                              ]..sort(
                                    (a, b) => '${a.data['nama']}'
                                    .compareTo('${b.data['nama']}'),
                              );
                              // Jabatan yang sedang terpilih (untuk kotak hijau).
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
                                    // Pilihan baru disimpan ke _idKategori.
                                    onChanged: (v) =>
                                        setState(() => _idKategori = v),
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

                      // ----- Kartu 4: Peran (Karyawan atau Admin) -----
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
                          // Penjelasan kecil di bawah pilihan peran.
                          // Isinya berubah sesuai peran yang terpilih.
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

                      // ----- Kotak error merah (hanya muncul kalau _error terisi) -----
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

                      // ----- TOMBOL "Simpan Perubahan" -----
                      // Memanggil fungsi _simpan. Dikunci saat sedang menyimpan.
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

                      // ----- TOMBOL "Nonaktifkan Akun" / "Aktifkan Akun" -----
                      // Memanggil fungsi _ubahStatus. Warna dan tulisannya
                      // berubah mengikuti status akun (_aktif).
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
                          // null = tombol mati (akun sendiri, atau sedang proses).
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
                      // Keterangan kecil, hanya muncul kalau akun sendiri.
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