// Paket untuk Firestore (database). Dipakai di sini untuk tipe Timestamp (tanggal).
import 'package:cloud_firestore/cloud_firestore.dart';
// Paket dasar Flutter untuk membuat tampilan.
import 'package:flutter/material.dart';

// File milik aplikasi sendiri (lapisan layanan = pengurus database).
import '../../layanan/dokumen.dart';
import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_pengajuan.dart';
import '../../layanan/layanan_pengguna.dart';
import '../../layanan/layanan_profil.dart';
// Fungsi pembantu format (tanggalSingkat, rentangTanggal, dll).
import '../../util/format.dart';
// Komponen bersama, di sini dipakai untuk ChipStatus.
import '../karyawan/komponen.dart';
// Halaman detail yang dibuka saat kartu diketuk.
import 'halaman_detail_validasi.dart';

// Layar ini StatefulWidget: isinya bisa berubah (filter, cari, proses).
class TabValidasi extends StatefulWidget {
  const TabValidasi({super.key});

  @override
  State<TabValidasi> createState() => _TabValidasiState();
}

class _TabValidasiState extends State<TabValidasi> {
  // ---------- Warna tetap (konstanta), dipakai di seluruh layar ----------
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _latar = Color(0xFFF4F6FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);
  static const _merah = Color(0xFFB91C1C);

  /// 'semua' = menunggu + disetujui + ditolak sekaligus (default).
  // Kode status -> tulisan di chip. Urutannya = urutan chip di layar.
  static const _labelStatus = {
    'semua': 'Semua',
    'menunggu': 'Menunggu',
    'disetujui': 'Disetujui',
    'ditolak': 'Ditolak',
  };

  /// Warna badge per jenis pengajuan: (latar, teks).
  // Jenis pengajuan -> pasangan warna (warna latar, warna tulisan).
  static const _warnaJenis = {
    'cuti': (Color(0xFFE3F4EE), Color(0xFF0B5D52)),
    'sakit': (Color(0xFFFEE2E2), Color(0xFFB91C1C)),
    'izin': (Color(0xFFFEF3C7), Color(0xFF92400E)),
    'dinas_luar': (Color(0xFFDBEAFE), Color(0xFF1D4ED8)),
    'lembur': (Color(0xFFEDE9FE), Color(0xFF6D28D9)),
  };

  // Dua aliran data (stream) dari database. Dibuat sekali saja (late final),
  // bukan di dalam build, supaya tidak membuat koneksi baru tiap layar digambar ulang.
  // Daftar pengajuan untuk admin.
  late final Stream<List<Dokumen>> _pengajuan =
  LayananPengajuan.semuaUntukAdmin();
  // Daftar karyawan (dibutuhkan untuk menampilkan nama, karena pengajuan hanya menyimpan kode karyawan).
  late final Stream<List<Dokumen>> _pengguna =
  LayananPengguna.semuaUrutNama();

  // Penampung tulisan di kolom cari.
  final _cariCtrl = TextEditingController();

  // ---------- Keadaan layar (kalau berubah, layar digambar ulang) ----------
  String _filter = 'semua'; // filter status
  // Kata yang sedang dicari.
  String _cari = '';
  // Kolom cari terlihat atau tidak.
  bool _tampilCari = false;
  // Kumpulan kode pengajuan yang sedang diproses (kartunya menampilkan lingkaran berputar).
  final Set<String> _sibuk = {};

  // ===================================================================
  // FUNGSI dispose: membuang controller saat layar ditutup (hemat memori)
  // ===================================================================
  @override
  void dispose() {
    _cariCtrl.dispose();
    super.dispose();
  }

  // ===================================================================
  // FUNGSI _info: menampilkan pesan kecil (SnackBar) di bawah layar
  // ===================================================================
  void _info(String pesan) {
    // Kalau layar sudah ditutup, jangan lakukan apa-apa.
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(pesan)));
  }

  // ===================================================================
  // FUNGSI _namaJenis: mengubah kode jenis (dinas_luar) jadi tulisan yang enak dibaca.
  // Kalau tidak ada di daftar, tampil kode aslinya.
  // ===================================================================
  String _namaJenis(String jenis) => namaJenisPengajuan[jenis] ?? jenis;

  // ===================================================================
  // FUNGSI _waktu: membuat tulisan tanggal/jam untuk kartu
  //   Lembur : "tanggal · jam mulai–jam selesai"
  //   Lainnya: rentang tanggal mulai sampai selesai
  // ===================================================================
  String _waktu(Dokumen p) {
    // try-catch: kalau data rusak, kembalikan kosong dan aplikasi tidak crash.
    try {
      if (p.data['jenis'] == 'lembur') {
        return '${tanggalSingkat(DateTime.parse('${p.data['tanggal_mulai']}'))}'
            ' · ${p.data['jam_mulai']}–${p.data['jam_selesai']}';
      }
      return rentangTanggal(
        '${p.data['tanggal_mulai']}',
        '${p.data['tanggal_selesai']}',
      );
    } catch (_) {
      return '';
    }
  }

  /// "3 Hari" untuk cuti/sakit/izin/dinas, "2 Jam" untuk lembur.
  // ===================================================================
  // FUNGSI _durasi: menghitung lama pengajuan
  // ===================================================================
  String _durasi(Dokumen p) {
    try {
      // ----- Lembur: hitung dalam jam dan menit -----
      if (p.data['jenis'] == 'lembur') {
        // Fungsi kecil: mengubah "18:30" menjadi total menit (18*60 + 30).
        int menit(String s) {
          final bagian = s.split(':');
          return int.parse(bagian[0]) * 60 + int.parse(bagian[1]);
        }

        // Selisih menit antara jam selesai dan jam mulai.
        final total = menit('${p.data['jam_selesai']}') -
            menit('${p.data['jam_mulai']}');
        // Kalau selisih nol atau negatif, tidak ada durasi yang ditampilkan.
        if (total <= 0) return '';
        // ~/ = bagi lalu buang desimal (jumlah jam penuh).
        final jam = total ~/ 60;
        // % = sisa bagi (menit sisa).
        final sisa = total % 60;
        if (jam == 0) return '$sisa Menit';
        return sisa == 0 ? '$jam Jam' : '$jam Jam $sisa Menit';
      }
      // ----- Jenis lain: hitung dalam hari -----
      final mulai = DateTime.parse('${p.data['tanggal_mulai']}');
      final selesai = DateTime.parse('${p.data['tanggal_selesai']}');
      // + 1 karena hari pertama ikut dihitung.
      return '${selesai.difference(mulai).inDays + 1} Hari';
    } catch (_) {
      return '';
    }
  }

  // ===================================================================
  // FUNGSI _tanggalCap: mengubah tanggal dari database jadi tulisan singkat.
  // Dipakai untuk "Diajukan ..." dan "Diputuskan ...".
  // ===================================================================
  String _tanggalCap(dynamic v) {
    // Kalau bukan tanggal (Timestamp), kembalikan kosong.
    if (v is! Timestamp) return '';
    return tanggalSingkat(v.toDate());
  }

  // ===================================================================
  // FUNGSI _putuskan: menyetujui atau menolak pengajuan (logika utama file ini)
  //   p     = pengajuan yang diputuskan
  //   nama  = nama karyawan (untuk ditampilkan di kotak konfirmasi)
  //   setuju = true berarti setujui, false berarti tolak
  // ===================================================================
  Future<void> _putuskan(Dokumen p, String nama, bool setuju) async {
    final jenis = _namaJenis('${p.data['jenis']}');
    // 1. Tampilkan kotak konfirmasi. Hasilnya true (tombol aksi) atau false (Batal).
    final ya = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(setuju ? 'Setujui pengajuan?' : 'Tolak pengajuan?'),
        content: Text('$jenis · $nama\n${_waktu(p)}'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: setuju ? _hijau : _merah,
            ),
            child: Text(setuju ? 'Setujui' : 'Tolak'),
          ),
        ],
      ),
    );
    // 2. Kalau admin menekan Batal atau menutup kotak, berhenti.
    if (ya != true) return;

    // 3. Tandai kartu ini sedang diproses (muncul lingkaran berputar).
    setState(() => _sibuk.add(p.id));
    try {
      // 4. Ubah status pengajuan di database.
      await LayananPengajuan.putuskan(p.id, setuju: setuju);
      _info(setuju ? 'Pengajuan disetujui.' : 'Pengajuan ditolak.');
    } on GalatLayanan catch (e) {
      // Kalau gagal: tampilkan pesan galat dari layanan.
      _info(e.pesan);
    } finally {
      // 5. Apa pun hasilnya (berhasil atau gagal), lepaskan tanda sibuk.
      if (mounted) setState(() => _sibuk.remove(p.id));
    }
  }

  // ===================================================================
  // FUNGSI build: mengambil data dari database lalu menyerahkannya ke _isi
  // ===================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _latar,
      body: SafeArea(
        // StreamBuilder pertama: mengambil daftar karyawan.
        child: StreamBuilder<List<Dokumen>>(
          stream: _pengguna,
          builder: (context, snapPengguna) {
            // Kamus: kode karyawan -> data karyawan (supaya nama mudah dicari dari kode).
            final pengguna = <String, Map<String, dynamic>>{
              for (final d in snapPengguna.data ?? const <Dokumen>[])
                d.id: d.data,
            };

            // StreamBuilder kedua (di dalam yang pertama): mengambil daftar pengajuan.
            return StreamBuilder<List<Dokumen>>(
              stream: _pengajuan,
              builder: (context, snap) {
                // Kalau gagal memuat: tampil tulisan galat.
                if (snap.hasError) {
                  return const Center(child: Text('Gagal memuat data.'));
                }
                // Kalau data belum datang: tampil lingkaran berputar.
                if (!snap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                // Data sudah ada: serahkan ke _isi untuk disusun jadi tampilan.
                return _isi(snap.data!, pengguna);
              },
            );
          },
        ),
      ),
    );
  }

  // ===================================================================
  // FUNGSI _isi: bagian utama layar. Menghitung, menyaring, menyusun daftar.
  // ===================================================================
  Widget _isi(List<Dokumen> semua, Map<String, Map<String, dynamic>> pengguna) {
    // Fungsi kecil: menghitung jumlah pengajuan per status (untuk angka di chip).
    int hitung(String s) => s == 'semua'
        ? semua.length
        : semua.where((d) => d.data['status'] == s).length;
    // Angka untuk label hijau "N Menunggu" di header.
    final jumlahMenunggu = hitung('menunggu');

    // Kata cari: buang spasi, jadi huruf kecil.
    final q = _cari.trim().toLowerCase();
    // Menyaring daftar pengajuan.
    var daftar = semua.where((d) {
      // Syarat 1: sesuai chip status yang dipilih.
      if (_filter != 'semua' && d.data['status'] != _filter) return false;
      // Syarat 2: kalau ada kata cari, harus cocok dengan nama karyawan atau keterangan.
      if (q.isNotEmpty) {
        final nama =
        '${pengguna['${d.data['id_pengguna']}']?['nama'] ?? ''}'
            .toLowerCase();
        final ket = '${d.data['keterangan'] ?? ''}'.toLowerCase();
        if (!nama.contains(q) && !ket.contains(q)) return false;
      }
      return true;
    }).toList();

    // Di tab "Semua", yang masih menunggu ditaruh paling atas
    // supaya admin langsung melihat yang perlu diputuskan.
    if (_filter == 'semua') {
      final menunggu = daftar.where((d) => d.data['status'] == 'menunggu');
      final lain = daftar.where((d) => d.data['status'] != 'menunggu');
      // Gabungkan: yang menunggu dulu, lalu sisanya.
      daftar = [...menunggu, ...lain];
    }

    // Tulisan kalau daftar kosong: beda antara "memang kosong" dan "tidak cocok filter".
    final adaFilter = _filter != 'semua' || q.isNotEmpty;
    final pesanKosong = !adaFilter
        ? 'Belum ada pengajuan.'
        : 'Tidak ada pengajuan yang cocok dengan filter.';

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        // Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'PORTAL ADMIN',
                    style: TextStyle(
                      fontSize: 11,
                      letterSpacing: 1,
                      color: _teksPudar,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Validasi Pengajuan',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: _teks,
                    ),
                  ),
                  // Label hijau "N Menunggu": hanya muncul kalau ada yang menunggu.
                  if (jumlahMenunggu > 0) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: _hijauMuda,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '$jumlahMenunggu Menunggu',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: _hijau,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            // Tombol bulat kaca pembesar untuk membuka/menutup kolom cari.
            Material(
              color: Colors.white,
              shape: const CircleBorder(),
              child: IconButton(
                tooltip: 'Cari',
                // Ikon X kalau kolom cari terbuka, kaca pembesar kalau tertutup.
                icon: Icon(
                  _tampilCari ? Icons.close : Icons.search,
                  color: _teks,
                ),
                onPressed: () => setState(() {
                  // Balik: terlihat <-> tersembunyi.
                  _tampilCari = !_tampilCari;
                  // Kalau ditutup: hapus kata cari dan isi kolomnya.
                  if (!_tampilCari) {
                    _cari = '';
                    _cariCtrl.clear();
                  }
                }),
              ),
            ),
          ],
        ),

        // Kolom cari: hanya muncul kalau _tampilCari bernilai true.
        if (_tampilCari) ...[
          const SizedBox(height: 12),
          TextField(
            controller: _cariCtrl,
            // Langsung siap diketik begitu muncul.
            autofocus: true,
            // Setiap huruf diketik: simpan ke _cari, layar digambar ulang.
            onChanged: (v) => setState(() => _cari = v),
            decoration: InputDecoration(
              hintText: 'Cari nama karyawan atau alasan',
              prefixIcon: const Icon(Icons.search, size: 20),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],

        const SizedBox(height: 14),

        // Tab status
        // Baris chip, bisa digeser ke samping kalau layar sempit.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              // Satu chip untuk tiap status di _labelStatus, lengkap dengan jumlahnya.
              for (final s in _labelStatus.keys) ...[
                _chip(s, hitung(s)),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),

        const SizedBox(height: 14),

        // Daftar: kalau kosong tampil tulisan, kalau ada tampil kartu-kartu.
        if (daftar.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 48),
            child: Center(
              child: Text(
                pesanKosong,
                textAlign: TextAlign.center,
                style: const TextStyle(color: _teksPudar),
              ),
            ),
          )
        else
        // Satu kartu untuk tiap pengajuan. Data karyawannya dicari dari kode
        // karyawan (id_pengguna); kalau tidak ketemu, dipakai data kosong.
          for (final p in daftar)
            _kartu(p, pengguna['${p.data['id_pengguna']}'] ?? const {}, pengguna),
      ],
    );
  }

  // ===================================================================
  // FUNGSI _chip: membuat satu tombol filter status
  //   status = kode status chip ini
  //   jumlah = angka di sebelah tulisan
  // ===================================================================
  Widget _chip(String status, int jumlah) {
    // Apakah chip ini yang sedang dipilih?
    final dipilih = _filter == status;
    return GestureDetector(
      // Saat diketuk: ingat status yang dipilih, layar digambar ulang.
      onTap: () => setState(() => _filter = status),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          // Hijau kalau dipilih, putih kalau tidak.
          color: dipilih ? _hijau : Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            // Tulisan chip (diambil dari _labelStatus).
            Text(
              _labelStatus[status]!,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: dipilih ? Colors.white : _teks,
              ),
            ),
            const SizedBox(width: 6),
            // Angka jumlah pengajuan.
            Text(
              '$jumlah',
              style: TextStyle(
                fontSize: 12,
                color: dipilih ? Colors.white70 : _teksPudar,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===================================================================
  // FUNGSI _badgeJenis: label kecil berwarna untuk jenis pengajuan (Cuti, Sakit, dst.)
  // ===================================================================
  Widget _badgeJenis(String jenis) {
    // w = pasangan warna (latar, teks). Kalau jenis tidak dikenal, pakai warna hijau.
    final w = _warnaJenis[jenis] ?? (_hijauMuda, _hijau);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        // w.$1 = warna pertama (latar).
        color: w.$1,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        _namaJenis(jenis),
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          // w.$2 = warna kedua (tulisan).
          color: w.$2,
        ),
      ),
    );
  }

  // ===================================================================
  // FUNGSI _bukaDetail: membuka halaman detail saat kartu diketuk
  // ===================================================================
  Future<void> _bukaDetail(
      Dokumen p,
      Map<String, Map<String, dynamic>> semuaPengguna,
      ) async {
    // Buka halaman detail dan tunggu sampai ditutup. Halaman itu boleh
    // mengirim pesan balik (misalnya setelah memutuskan di sana).
    final pesan = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            HalamanDetailValidasi(pengajuan: p, pengguna: semuaPengguna),
      ),
    );
    // Kalau ada pesan balik, tampilkan.
    if (pesan != null) _info(pesan);
  }

  // ===================================================================
  // FUNGSI _kartu: membuat satu kartu pengajuan (fungsi terpanjang)
  //   p              = pengajuan
  //   pengguna       = data karyawan pemilik pengajuan
  //   semuaPengguna  = data semua karyawan (dikirim ke halaman detail)
  // ===================================================================
  Widget _kartu(
      Dokumen p,
      Map<String, dynamic> pengguna,
      Map<String, Map<String, dynamic>> semuaPengguna,
      ) {
    // Siapkan nilai yang akan ditampilkan di kartu.
    final nama = '${pengguna['nama'] ?? 'Karyawan tidak dikenal'}';
    final jenis = '${p.data['jenis']}';
    final status = '${p.data['status']}';
    final keterangan = '${p.data['keterangan'] ?? ''}'.trim();
    // Foto profil (null kalau tidak ada foto).
    final foto = LayananProfil.fotoDari(pengguna);
    // Apakah kartu ini sedang diproses?
    final sibuk = _sibuk.contains(p.id);
    final diajukan = _tanggalCap(p.data['dibuat_pada']);
    final diputuskan = _tanggalCap(p.data['diputuskan_pada']);
    final durasi = _durasi(p);

    // Bagian "aksi" (paling bawah kartu). Isinya berubah menurut keadaan:
    Widget aksi;
    if (sibuk) {
      // Sedang diproses: tampil lingkaran berputar.
      aksi = const Center(
        child: Padding(
          padding: EdgeInsets.all(6),
          child: SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    } else if (status == 'menunggu') {
      // Masih menunggu: dua tombol, Tolak (merah) dan Setujui (hijau).
      aksi = Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              // false = tolak.
              onPressed: () => _putuskan(p, nama, false),
              icon: const Icon(Icons.close, size: 18),
              label: const Text('Tolak'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _merah,
                backgroundColor: const Color(0xFFFEF2F2),
                minimumSize: const Size.fromHeight(44),
                side: const BorderSide(color: Color(0xFFF3C6C6)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              // true = setujui.
              onPressed: () => _putuskan(p, nama, true),
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Setujui'),
              style: FilledButton.styleFrom(
                backgroundColor: _hijau,
                minimumSize: const Size.fromHeight(44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      );
    } else {
      // Sudah diputuskan: satu tombol teks untuk membalik keputusan.
      // Kalau sekarang ditolak, tombolnya "Ubah menjadi Disetujui", dan sebaliknya.
      final setujuiLagi = status == 'ditolak';
      aksi = Align(
        alignment: Alignment.centerRight,
        child: TextButton(
          onPressed: () => _putuskan(p, nama, setujuiLagi),
          child: Text(
            setujuiLagi ? 'Ubah menjadi Disetujui' : 'Ubah menjadi Ditolak',
            style: TextStyle(
              fontSize: 12.5,
              color: setujuiLagi ? _hijau : _merah,
            ),
          ),
        ),
      );
    }

    // Kotak putih pembungkus kartu.
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      // Material + InkWell: membuat kartu bisa diketuk (ada efek riak).
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          // Kartu diketuk: buka halaman detail.
          onTap: () => _bukaDetail(p, semuaPengguna),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Avatar, nama, badge tipe
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Avatar: foto, atau huruf pertama nama kalau tidak ada foto.
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: _hijauMuda,
                      backgroundImage: foto,
                      child: foto == null
                          ? Text(
                        nama.isEmpty ? '?' : nama[0].toUpperCase(),
                        style: const TextStyle(
                          color: _hijau,
                          fontWeight: FontWeight.w800,
                        ),
                      )
                          : null,
                    ),
                    const SizedBox(width: 10),
                    // Nama karyawan, dipotong "..." kalau terlalu panjang.
                    Expanded(
                      child: Text(
                        nama,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w700,
                          color: _teks,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Label jenis pengajuan (Cuti, Sakit, dst.).
                    _badgeJenis(jenis),
                  ],
                ),
                const SizedBox(height: 12),

                // Tanggal + durasi
                // Kotak hijau muda berisi tanggal, durasi, dan keterangan.
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF0F7F5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.calendar_today_outlined,
                            size: 14,
                            color: _hijau,
                          ),
                          const SizedBox(width: 6),
                          // Tulisan tanggal/jam.
                          Expanded(
                            child: Text(
                              _waktu(p),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w700,
                                color: _hijau,
                              ),
                            ),
                          ),
                          // Label durasi ("3 Hari" / "2 Jam"), hanya kalau ada.
                          if (durasi.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                durasi,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: _teksPudar,
                                ),
                              ),
                            ),
                        ],
                      ),
                      // Keterangan/alasan dari karyawan (miring, dalam tanda kutip), hanya kalau ada.
                      if (keterangan.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          '"$keterangan"',
                          style: const TextStyle(
                            fontSize: 12.5,
                            height: 1.4,
                            fontStyle: FontStyle.italic,
                            color: _teks,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),

                // Info waktu + status
                Row(
                  children: [
                    // Tulisan "Diajukan ... · Diputuskan ...", hanya bagian yang ada isinya.
                    Expanded(
                      child: Text(
                        [
                          if (diajukan.isNotEmpty) 'Diajukan $diajukan',
                          if (diputuskan.isNotEmpty) 'Diputuskan $diputuskan',
                        ].join(' · '),
                        style: const TextStyle(fontSize: 11.5, color: _teksPudar),
                      ),
                    ),
                    // Label status (Disetujui/Ditolak), tidak ditampilkan kalau masih menunggu.
                    if (status != 'menunggu') ChipStatus(status: status),
                  ],
                ),
                const SizedBox(height: 10),
                // Bagian aksi yang sudah disiapkan di atas.
                aksi,
              ],
            ),
          ),
        ),
      ),
    );
  }
}