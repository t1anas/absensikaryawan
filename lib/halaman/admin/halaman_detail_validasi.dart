// Paket untuk Firestore (database). Dipakai di sini untuk tipe Timestamp (tanggal).
import 'package:cloud_firestore/cloud_firestore.dart';
// Paket dasar Flutter untuk membuat tampilan.
import 'package:flutter/material.dart';

// File milik aplikasi sendiri.
import '../../layanan/dokumen.dart';
import '../../layanan/galat_layanan.dart';
import '../../layanan/layanan_pengajuan.dart';
import '../../layanan/layanan_profil.dart';
import '../../util/format.dart';
import '../karyawan/komponen.dart';

/// Detail satu pengajuan untuk admin. Bisa dibuka dari status apa pun
/// (menunggu / disetujui / ditolak). Saat keputusan disimpan, halaman ini
/// menutup diri dan mengirim pesan hasilnya ke halaman sebelumnya.
class HalamanDetailValidasi extends StatefulWidget {
  const HalamanDetailValidasi({
    super.key,
    required this.pengajuan,
    required this.pengguna,
  });

  // Data yang diterima dari layar sebelumnya (tab_validasi.dart):
  // pengajuan yang sedang dilihat (kode + isi datanya).
  final Dokumen pengajuan;

  /// Semua pengguna (id -> data), dipakai untuk nama pemohon dan nama admin.
  final Map<String, Map<String, dynamic>> pengguna;

  @override
  State<HalamanDetailValidasi> createState() => _HalamanDetailValidasiState();
}

class _HalamanDetailValidasiState extends State<HalamanDetailValidasi> {
  // ---------- Warna tetap (konstanta), dipakai di seluruh layar ----------
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _latar = Color(0xFFF4F6FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);
  static const _merah = Color(0xFFB91C1C);
  static const _oranye = Color(0xFFB45309);

  // Singkatan nama bulan; urutannya sesuai nomor bulan 1-12.
  static const _bulan = [
    'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
    'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
  ];
  // Nama hari; urutannya sesuai nomor hari 1 (Senin) sampai 7 (Minggu).
  static const _hari = [
    'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
  ];

  // ---------- Keadaan layar ----------
  // Sedang menyimpan keputusan atau tidak (true = tombol diganti lingkaran berputar).
  bool _sibuk = false;

  // ---------- Jalan pintas (getter): dihitung setiap kali dipakai ----------
  // Isi data pengajuan.
  Map<String, dynamic> get _d => widget.pengajuan.data;
  // Status pengajuan: menunggu / disetujui / ditolak.
  String get _status => '${_d['status']}';
  // Jenis pengajuan: cuti, sakit, izin, dinas_luar, lembur.
  String get _jenis => '${_d['jenis']}';
  // Apakah ini pengajuan lembur?
  bool get _lembur => _jenis == 'lembur';

  // Data karyawan pemohon, dicari dari kode karyawan (id_pengguna).
  // Kalau tidak ketemu, dipakai data kosong.
  Map<String, dynamic> get _pemohon =>
      widget.pengguna['${_d['id_pengguna']}'] ?? const {};
  String get _namaPemohon =>
      '${_pemohon['nama'] ?? 'Karyawan tidak dikenal'}';
  // Nama jenis yang enak dibaca (dinas_luar jadi Dinas Luar).
  String get _namaJenis => namaJenisPengajuan[_jenis] ?? _jenis;

  // ---------- format ----------

  // ===================================================================
  // FUNGSI _tglPanjang: tanggal panjang, contoh "Selasa, 24 Nov 2026"
  // ===================================================================
  String _tglPanjang(DateTime d) =>
      '${_hari[d.weekday - 1]}, ${d.day} ${_bulan[d.month - 1]} ${d.year}';

  // ===================================================================
  // FUNGSI _cap: tanggal + jam dari database, contoh "24 Nov 2026, 09.05 WIB"
  // ===================================================================
  String _cap(dynamic v) {
    // Kalau bukan tanggal (Timestamp), kembalikan kosong.
    if (v is! Timestamp) return '';
    final d = v.toDate();
    // padLeft(2, '0'): angka satu digit diberi nol di depan (9 jadi 09).
    final j = d.hour.toString().padLeft(2, '0');
    final m = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${_bulan[d.month - 1]} ${d.year}, $j.$m WIB';
  }

  // ===================================================================
  // FUNGSI _tgl: mengambil satu tanggal dari data pengajuan jadi DateTime
  //   kunci = nama kolom (tanggal_mulai / tanggal_selesai)
  // tryParse: kalau rusak, hasilnya null (tidak crash).
  // ===================================================================
  DateTime? _tgl(String kunci) => DateTime.tryParse('${_d[kunci]}');

  // ===================================================================
  // FUNGSI _pukul: jam dari data jadi tulisan, contoh "Pukul 18.00 WIB"
  // ===================================================================
  String _pukul(String kunci) =>
      'Pukul ${'${_d[kunci]}'.replaceAll(':', '.')} WIB';

  // ===================================================================
  // FUNGSI _durasi: menghitung lama pengajuan
  //   Lembur : jam dan menit (contoh "2 Jam 30 Menit")
  //   Lainnya: jumlah hari (contoh "3 Hari")
  // Sama dengan _durasi di tab_validasi.dart.
  // ===================================================================
  String _durasi() {
    try {
      if (_lembur) {
        // Fungsi kecil: mengubah "18:30" menjadi total menit (18*60 + 30).
        int menit(String s) {
          final b = s.split(':');
          return int.parse(b[0]) * 60 + int.parse(b[1]);
        }

        final total =
            menit('${_d['jam_selesai']}') - menit('${_d['jam_mulai']}');
        // Selisih nol atau negatif: tidak ada durasi.
        if (total <= 0) return '';
        // ~/ = bagi lalu buang desimal (jam penuh), % = sisa bagi (menit sisa).
        final jam = total ~/ 60;
        final sisa = total % 60;
        if (jam == 0) return '$sisa Menit';
        return sisa == 0 ? '$jam Jam' : '$jam Jam $sisa Menit';
      }
      final mulai = _tgl('tanggal_mulai')!;
      final selesai = _tgl('tanggal_selesai')!;
      // + 1 karena hari pertama ikut dihitung.
      return '${selesai.difference(mulai).inDays + 1} Hari';
    } catch (_) {
      // Data rusak: tampil kosong, aplikasi tidak crash.
      return '';
    }
  }

  // ---------- aksi ----------

  // ===================================================================
  // FUNGSI _putuskan: menyetujui atau menolak pengajuan
  //   setuju = true berarti setujui, false berarti tolak
  // Beda dengan _putuskan di tab_validasi.dart: setelah berhasil,
  // halaman ini TERTUTUP dan mengirim pesan ke halaman sebelumnya.
  // ===================================================================
  Future<void> _putuskan(bool setuju) async {
    // 1. Tampilkan kotak konfirmasi. Hasilnya true (tombol aksi) atau false (Batal).
    final ya = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(setuju ? 'Setujui pengajuan?' : 'Tolak pengajuan?'),
        content: Text('$_namaJenis · $_namaPemohon'),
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

    // 3. Tandai sedang menyimpan (tombol diganti lingkaran berputar).
    setState(() => _sibuk = true);
    try {
      // 4. Ubah status pengajuan di database.
      await LayananPengajuan.putuskan(widget.pengajuan.id, setuju: setuju);
      // Kalau layar sudah ditutup selama menunggu, berhenti.
      if (!mounted) return;
      // 5. Tutup halaman ini sambil mengirim pesan ke halaman sebelumnya.
      //    Pesan itu ditampilkan oleh _bukaDetail di tab_validasi.dart.
      Navigator.pop(
        context,
        setuju ? 'Pengajuan disetujui.' : 'Pengajuan ditolak.',
      );
    } on GalatLayanan catch (e) {
      if (!mounted) return;
      // Gagal: tombol kembali normal dan pesan galat muncul di bawah layar.
      setState(() => _sibuk = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.pesan)));
    }
  }

  // ---------- tampilan ----------

  // ===================================================================
  // FUNGSI build: menyusun seluruh layar
  // Urutan dari atas: AppBar, breadcrumb, kartu pemohon, kartu detail,
  // lalu bilah tombol aksi menempel di bagian bawah layar.
  // ===================================================================
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _latar,
      // Bilah judul di atas, ada tombol kembali otomatis.
      appBar: AppBar(
        backgroundColor: _latar,
        surfaceTintColor: _latar,
        elevation: 0,
        title: const Text(
          'Validasi',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: _teks,
          ),
        ),
      ),
      // Isi layar, bisa digulir.
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _breadcrumb(),
          const SizedBox(height: 12),
          _kartuPemohon(),
          const SizedBox(height: 12),
          _kartuDetail(),
        ],
      ),
      // Tombol Setujui/Tolak menempel di bawah layar.
      bottomNavigationBar: _bilahAksi(),
    );
  }

  // ===================================================================
  // FUNGSI _breadcrumb: kotak kecil di atas: "Validasi › Pengajuan Cuti" + "ID: #ABC12345"
  // ===================================================================
  Widget _breadcrumb() {
    final id = widget.pengajuan.id;
    // ID dipersingkat jadi 8 karakter pertama, huruf besar.
    final singkat = (id.length > 8 ? id.substring(0, 8) : id).toUpperCase();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'Validasi › Pengajuan $_namaJenis',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: _teksPudar),
            ),
          ),
          Text(
            'ID: #$singkat',
            style: const TextStyle(fontSize: 12, color: _teksPudar),
          ),
        ],
      ),
    );
  }

  // ===================================================================
  // FUNGSI _kartu: kotak putih pembungkus isi (dipakai kartu pemohon dan kartu detail)
  // ===================================================================
  Widget _kartu({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    );
  }

  // ===================================================================
  // FUNGSI _kartuPemohon: kartu berisi avatar, nama, dan email karyawan pemohon
  // ===================================================================
  Widget _kartuPemohon() {
    // Foto profil (null kalau tidak ada foto).
    final foto = LayananProfil.fotoDari(_pemohon);
    final email = '${_pemohon['email'] ?? ''}'.trim();
    return _kartu(
      child: Row(
        children: [
          // Avatar: foto, atau huruf pertama nama kalau tidak ada foto.
          CircleAvatar(
            radius: 28,
            backgroundColor: _hijauMuda,
            backgroundImage: foto,
            child: foto == null
                ? Text(
              _namaPemohon.isEmpty ? '?' : _namaPemohon[0].toUpperCase(),
              style: const TextStyle(
                color: _hijau,
                fontSize: 20,
                fontWeight: FontWeight.w800,
              ),
            )
                : null,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _namaPemohon,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: _teks,
                  ),
                ),
                // Email hanya ditampilkan kalau ada.
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    email,
                    style: const TextStyle(fontSize: 12.5, color: _teksPudar),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===================================================================
  // FUNGSI _badgeStatus: label status di kanan atas kartu detail
  //   disetujui = hijau, ditolak = merah, lainnya = kuning "Menunggu Persetujuan"
  // ===================================================================
  Widget _badgeStatus() {
    // late final: nilainya diisi sekali, tepat di dalam switch di bawah.
    late final Color latar;
    late final Color teks;
    late final String label;
    switch (_status) {
      case 'disetujui':
        latar = const Color(0xFFE3F5EA);
        teks = const Color(0xFF166534);
        label = 'Disetujui';
      case 'ditolak':
        latar = const Color(0xFFFEE2E2);
        teks = _merah;
        label = 'Ditolak';
      default:
        latar = const Color(0xFFFEF3C7);
        teks = const Color(0xFF92400E);
        label = 'Menunggu Persetujuan';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: teks,
        ),
      ),
    );
  }

  // ===================================================================
  // FUNGSI _judulBagian: judul kecil dengan ikon (contoh "ALASAN & KETERANGAN PENGAJUAN")
  // ===================================================================
  Widget _judulBagian(IconData ikon, String teks) {
    return Row(
      children: [
        Icon(ikon, size: 14, color: _teksPudar),
        const SizedBox(width: 6),
        Text(
          teks,
          style: const TextStyle(
            fontSize: 11,
            letterSpacing: 0.6,
            fontWeight: FontWeight.w700,
            color: _teksPudar,
          ),
        ),
      ],
    );
  }

  // ===================================================================
  // FUNGSI _kolomTanggal: satu kolom tanggal (dipakai dua kali: Mulai dan Selesai)
  //   judul = "Tanggal Mulai" / "Tanggal Selesai"
  //   tgl   = tanggalnya (null berarti tampil "-")
  //   pukul = tulisan jam (hanya untuk lembur, selain itu null)
  // ===================================================================
  Widget _kolomTanggal(String judul, DateTime? tgl, String? pukul) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            judul,
            style: const TextStyle(fontSize: 11.5, color: _teksPudar),
          ),
          const SizedBox(height: 2),
          Text(
            tgl == null ? '-' : _tglPanjang(tgl),
            style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: _teks,
            ),
          ),
          // Jam hanya ditampilkan kalau ada (lembur).
          if (pukul != null)
            Text(
              pukul,
              style: const TextStyle(fontSize: 11.5, color: _teksPudar),
            ),
        ],
      ),
    );
  }

  // ===================================================================
  // FUNGSI _kartuDetail: kartu utama berisi seluruh rincian pengajuan
  // Isinya dari atas: tipe + status, tanggal + durasi, waktu pengajuan,
  // alasan, dan jejak audit.
  // ===================================================================
  Widget _kartuDetail() {
    final durasi = _durasi();
    final keterangan = '${_d['keterangan'] ?? ''}'.trim();

    return _kartu(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Tipe + status
          Row(
            children: [
              // Kotak ikon hijau muda.
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: _hijauMuda,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.event_note_outlined, color: _hijau),
              ),
              const SizedBox(width: 10),
              // Tulisan "TIPE PENGAJUAN" dan nama jenisnya.
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'TIPE PENGAJUAN',
                      style: TextStyle(
                        fontSize: 10.5,
                        letterSpacing: 0.6,
                        fontWeight: FontWeight.w700,
                        color: _teksPudar,
                      ),
                    ),
                    Text(
                      _namaJenis,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: _teks,
                      ),
                    ),
                  ],
                ),
              ),
              // Label status di kanan.
              _badgeStatus(),
            ],
          ),
          const SizedBox(height: 14),

          // Tanggal + durasi
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F4FB),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                // Dua kolom berdampingan: tanggal mulai dan tanggal selesai.
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _kolomTanggal(
                      'Tanggal Mulai',
                      _tgl('tanggal_mulai'),
                      _lembur ? _pukul('jam_mulai') : null,
                    ),
                    _kolomTanggal(
                      'Tanggal Selesai',
                      _tgl('tanggal_selesai'),
                      _lembur ? _pukul('jam_selesai') : null,
                    ),
                  ],
                ),
                // Baris "Total Durasi", hanya kalau durasinya bisa dihitung.
                if (durasi.isNotEmpty) ...[
                  const Divider(height: 20),
                  Row(
                    children: [
                      const Icon(Icons.timelapse, size: 16, color: _hijau),
                      const SizedBox(width: 6),
                      const Expanded(
                        child: Text(
                          'Total Durasi',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w700,
                            color: _hijau,
                          ),
                        ),
                      ),
                      // Label hijau berisi durasi ("3 Hari" / "2 Jam").
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: _hijau,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          durasi,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Waktu pengajuan
          Row(
            children: [
              const Icon(Icons.schedule, size: 16, color: _teksPudar),
              const SizedBox(width: 6),
              const Text(
                'Waktu Pengajuan',
                style: TextStyle(fontSize: 12.5, color: _teksPudar),
              ),
              // Spacer mendorong tulisan waktu ke kanan.
              const Spacer(),
              Text(
                // Kalau waktu tidak ada, tampil "-".
                _cap(_d['dibuat_pada']).isEmpty ? '-' : _cap(_d['dibuat_pada']),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: _teks,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Alasan
          _judulBagian(Icons.notes, 'ALASAN & KETERANGAN PENGAJUAN'),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F4FB),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              // Kalau keterangan kosong, tampil tulisan pengganti.
              keterangan.isEmpty ? 'Tidak ada keterangan.' : keterangan,
              style: const TextStyle(fontSize: 13.5, height: 1.5, color: _teks),
            ),
          ),
          const SizedBox(height: 16),

          // Jejak audit
          _judulBagian(Icons.history, 'JEJAK AUDIT PERSETUJUAN'),
          const SizedBox(height: 10),
          // ... = memasukkan seluruh isi daftar dari _jejak() ke sini.
          ..._jejak(),
        ],
      ),
    );
  }

  // ===================================================================
  // FUNGSI _jejak: menyusun "jejak audit" = riwayat langkah pengajuan
  //   Langkah 1 (selalu ada): Pengajuan Dibuat, oleh siapa dan kapan.
  //   Langkah 2: Menunggu Verifikasi Admin, atau Disetujui/Ditolak Admin
  //              (beserta nama admin pemutus dan waktunya).
  // ===================================================================
  List<Widget> _jejak() {
    // Nama admin yang memutuskan, dicari dari kode (diputuskan_oleh). Kalau tidak ketemu: "Admin".
    final namaAdmin = '${widget.pengguna['${_d['diputuskan_oleh']}']?['nama'] ?? 'Admin'}';
    final diajukan = _cap(_d['dibuat_pada']);
    final diputuskan = _cap(_d['diputuskan_pada']);

    // Daftar langkah, awalnya berisi langkah 1.
    final item = <Widget>[
      _barisJejak(
        warna: _hijau,
        judul: 'Pengajuan Dibuat',
        // join(' • '): menggabungkan nama dan waktu dengan titik pemisah.
        sub: [_namaPemohon, if (diajukan.isNotEmpty) diajukan].join(' • '),
      ),
    ];

    if (_status == 'menunggu') {
      // Belum diputuskan: tambah langkah "Menunggu" berwarna oranye.
      item.add(_barisJejak(
        warna: _oranye,
        judul: 'Menunggu Verifikasi Admin (Anda)',
        judulWarna: _oranye,
        sub: 'Belum ada keputusan',
      ));
    } else {
      // Sudah diputuskan: tambah langkah Disetujui (hijau) atau Ditolak (merah).
      final setuju = _status == 'disetujui';
      item.add(_barisJejak(
        warna: setuju ? _hijau : _merah,
        judul: setuju ? 'Disetujui Admin' : 'Ditolak Admin',
        sub: [namaAdmin, if (diputuskan.isNotEmpty) diputuskan].join(' • '),
      ));
    }
    return item;
  }

  // ===================================================================
  // FUNGSI _barisJejak: satu baris langkah di jejak audit (titik berwarna + judul + keterangan)
  //   warna      = warna titik
  //   judul      = tulisan tebal
  //   sub        = tulisan kecil di bawah judul
  //   judulWarna = warna judul (bawaan: warna teks biasa)
  // ===================================================================
  Widget _barisJejak({
    required Color warna,
    required String judul,
    required String sub,
    Color judulWarna = _teks,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Titik bulat berwarna.
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Container(
              width: 9,
              height: 9,
              decoration: BoxDecoration(color: warna, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  judul,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: judulWarna,
                  ),
                ),
                Text(
                  sub,
                  style: const TextStyle(fontSize: 12, color: _teksPudar),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===================================================================
  // FUNGSI _bilahAksi: bilah tombol di bagian bawah layar
  // Isinya berubah menurut keadaan:
  //   sibuk      -> lingkaran berputar
  //   menunggu   -> dua tombol: Tolak (merah) dan Setujui (hijau)
  //   sudah putus-> satu tombol untuk membalik keputusan
  // ===================================================================
  Widget _bilahAksi() {
    Widget isi;
    if (_sibuk) {
      // Sedang menyimpan: tampil lingkaran berputar.
      isi = const SizedBox(
        height: 48,
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    } else if (_status == 'menunggu') {
      // Masih menunggu: tombol Tolak dan Setujui.
      isi = Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              // false = tolak.
              onPressed: () => _putuskan(false),
              icon: const Icon(Icons.close, size: 18),
              label: const Text('Tolak'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _merah,
                backgroundColor: const Color(0xFFFEF2F2),
                minimumSize: const Size.fromHeight(48),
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
              onPressed: () => _putuskan(true),
              icon: const Icon(Icons.check, size: 18),
              label: const Text('Setujui'),
              style: FilledButton.styleFrom(
                backgroundColor: _hijau,
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ],
      );
    } else {
      // Sudah diputuskan: satu tombol untuk membalik keputusan.
      // Kalau sekarang ditolak, tombolnya "Ubah menjadi Disetujui", dan sebaliknya.
      final setujuiLagi = _status == 'ditolak';
      isi = OutlinedButton(
        onPressed: () => _putuskan(setujuiLagi),
        style: OutlinedButton.styleFrom(
          foregroundColor: setujuiLagi ? _hijau : _merah,
          minimumSize: const Size.fromHeight(48),
          side: BorderSide(color: setujuiLagi ? _hijau : _merah),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        child: Text(
          setujuiLagi ? 'Ubah menjadi Disetujui' : 'Ubah menjadi Ditolak',
        ),
      );
    }

    // Latar putih; SafeArea menjaga tombol tidak tertutup tepi bawah HP.
    return Container(
      color: Colors.white,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: isi,
        ),
      ),
    );
  }
}