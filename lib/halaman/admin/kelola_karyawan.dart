// Paket untuk Firestore (database). Dipakai di sini untuk tipe Timestamp (tanggal).
import 'package:cloud_firestore/cloud_firestore.dart';
// Paket dasar Flutter untuk membuat tampilan.
import 'package:flutter/material.dart';

// File milik aplikasi sendiri (lapisan layanan = pengurus database).
import '../../layanan/dokumen.dart';
import '../../layanan/layanan_kategori.dart';
import '../../layanan/layanan_pengguna.dart';
import '../../layanan/layanan_profil.dart';
import '../../layanan/layanan_sesi.dart';
// Halaman lain yang dibuka dari layar ini.
import 'form_edit_karyawan.dart';
import 'form_karyawan.dart';

// Tiga pilihan untuk chip filter status: Semua, Aktif, Nonaktif.
enum _FilterStatus { semua, aktif, nonaktif }

// Layar ini StatefulWidget: isinya bisa berubah (hasil cari, filter, dll).
class KelolaKaryawan extends StatefulWidget {
  const KelolaKaryawan({super.key});

  @override
  State<KelolaKaryawan> createState() => _KelolaKaryawanState();
}

class _KelolaKaryawanState extends State<KelolaKaryawan> {
  // ---------- Warna tetap (konstanta), dipakai di seluruh layar ----------
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _latar = Color(0xFFF4F6FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);
  // Jumlah karyawan yang ditampilkan per "halaman" (awal 5, tiap muat lagi +5).
  static const _perHalaman = 5;

  // ---------- Keadaan layar (kalau berubah, layar digambar ulang) ----------
  // Kata yang diketik di kolom cari (sudah huruf kecil).
  String _kata = '';
  // Chip status yang sedang dipilih.
  _FilterStatus _status = _FilterStatus.semua;
  String _peran = 'semua'; // semua | admin | karyawan
  // Berapa karyawan yang sedang ditampilkan.
  int _tampil = _perHalaman;

  // ===================================================================
  // FUNGSI build: mengambil data dari database lalu menyerahkannya ke _isi
  // ===================================================================
  @override
  Widget build(BuildContext context) {
    // Kode akun admin yang sedang login (untuk mengenali "akun sendiri").
    final uidSaya = LayananSesi.uidSaya;

    return Scaffold(
      backgroundColor: _latar,
      // Tombol melayang "Tambah Karyawan" di pojok kanan bawah.
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _hijau,
        foregroundColor: Colors.white,
        // Saat ditekan: buka halaman FormKaryawan (form tambah).
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const FormKaryawan()),
        ),
        icon: const Icon(Icons.person_add_alt_1),
        label: const Text('Tambah Karyawan'),
      ),
      body: SafeArea(
        // StreamBuilder pertama: mengambil daftar kategori (jabatan/divisi).
        // Stream = data yang terus diperbarui otomatis dari database.
        child: StreamBuilder<List<Dokumen>>(
          stream: LayananKategori.semua(),
          builder: (context, snapKategori) {
            // Kamus: kode kategori -> nama kategori.
            final namaKategori = <String, String>{};
            // Kamus: kode kategori -> jam shift (contoh "08:00 – 16:00").
            final shiftKategori = <String, String>{};
            for (final d in snapKategori.data ?? const <Dokumen>[]) {
              namaKategori[d.id] = '${d.data['nama'] ?? d.id}';
              final masuk = d.data['jam_masuk'];
              final pulang = d.data['jam_pulang'];
              // Shift hanya disimpan kalau jam masuk dan pulang ada.
              if (masuk != null && pulang != null) {
                shiftKategori[d.id] = '$masuk – $pulang';
              }
            }

            // StreamBuilder kedua (di dalam yang pertama): mengambil daftar karyawan.
            return StreamBuilder<List<Dokumen>>(
              stream: LayananPengguna.semuaUrutNama(),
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
                return _isi(snap.data!, namaKategori, shiftKategori, uidSaya);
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
  Widget _isi(
      List<Dokumen> semua,
      Map<String, String> namaKategori,
      Map<String, String> shiftKategori,
      String? uidSaya,
      ) {
    // Hitung jumlah untuk angka di chip: semua, aktif, nonaktif.
    final total = semua.length;
    final jumlahAktif = semua.where((d) => d.data['aktif'] == true).length;
    final jumlahNon = total - jumlahAktif;

    // Menyaring daftar karyawan. Karyawan hanya lolos kalau memenuhi semua syarat.
    final hasil = semua.where((d) {
      final data = d.data;
      final aktif = data['aktif'] == true;
      // Syarat 1: sesuai chip status yang dipilih.
      if (_status == _FilterStatus.aktif && !aktif) return false;
      if (_status == _FilterStatus.nonaktif && aktif) return false;
      // Syarat 2: sesuai filter peran (admin/karyawan).
      if (_peran != 'semua' && '${data['peran']}' != _peran) return false;
      // Syarat 3: cocok dengan kata yang dicari (nama, email, NIP, atau jabatan).
      if (_kata.isNotEmpty) {
        final kategori =
            namaKategori[data['id_kategori']] ?? '${data['id_kategori'] ?? ''}';
        // Semua teks yang bisa dicari digabung jadi satu, huruf kecil.
        final gabung = '${data['nama'] ?? ''} ${data['email'] ?? ''} '
            '${data['nip'] ?? ''} $kategori'
            .toLowerCase();
        if (!gabung.contains(_kata)) return false;
      }
      return true;
    }).toList();

    // Ambil hanya sebanyak _tampil dari hasil (awal 5 karyawan pertama).
    final terlihat = hasil.take(_tampil).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 110),
      children: [
        // ---------- Header ----------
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
          'Kelola Akun Karyawan',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: _teks,
          ),
        ),
        const SizedBox(height: 16),

        // ---------- Pencarian + Filter ----------
        Row(
          children: [
            // Kolom cari.
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: TextField(
                  // Setiap huruf diketik: simpan ke _kata (huruf kecil) dan
                  // kembalikan jumlah tampil ke 5. Layar digambar ulang.
                  onChanged: (v) => setState(() {
                    _kata = v.trim().toLowerCase();
                    _tampil = _perHalaman;
                  }),
                  decoration: const InputDecoration(
                    hintText: 'Cari nama, NIP, atau email...',
                    hintStyle: TextStyle(fontSize: 13, color: _teksPudar),
                    prefixIcon: Icon(Icons.search, color: _teksPudar),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            // Tombol "Filter": membuka pilihan peran (fungsi _bukaFilter).
            InkWell(
              onTap: _bukaFilter,
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
                decoration: BoxDecoration(
                  // Putih kalau filter peran = semua, hijau muda kalau filter aktif.
                  color: _peran == 'semua' ? Colors.white : _hijauMuda,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.tune, size: 18, color: _teks),
                    SizedBox(width: 6),
                    Text(
                      'Filter',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: _teks,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // ---------- Chip status ----------
        // Bisa digeser ke samping kalau layar sempit.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              // Tiga chip: Semua, Aktif (titik hijau), Nonaktif (titik abu).
              _chip('Semua', total, _FilterStatus.semua, null),
              const SizedBox(width: 8),
              _chip('Aktif', jumlahAktif, _FilterStatus.aktif,
                  const Color(0xFF22C55E)),
              const SizedBox(width: 8),
              _chip('Nonaktif', jumlahNon, _FilterStatus.nonaktif,
                  const Color(0xFF9CA3AF)),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ---------- Daftar ----------
        // Kalau hasil kosong: tampil tulisan. Kalau ada: tampil kartu-kartu.
        if (hasil.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(
              child: Text(
                'Tidak ada karyawan yang cocok.',
                style: TextStyle(color: _teksPudar),
              ),
            ),
          )
        else
        // Satu kartu untuk tiap karyawan di daftar "terlihat".
          for (final d in terlihat) _kartuKaryawan(d, namaKategori, shiftKategori, uidSaya),

        // Bagian bawah daftar (hanya kalau ada hasil).
        if (hasil.isNotEmpty) ...[
          const SizedBox(height: 4),
          // Tulisan "Menampilkan x dari y karyawan".
          Center(
            child: Text(
              'Menampilkan ${terlihat.length} dari ${hasil.length} karyawan',
              style: const TextStyle(fontSize: 12, color: _teksPudar),
            ),
          ),
          // Tombol muat lagi hanya muncul kalau masih ada karyawan yang belum tampil.
          if (terlihat.length < hasil.length)
            Center(
              child: TextButton.icon(
                // Tambah 5 karyawan lagi.
                onPressed: () => setState(() => _tampil += _perHalaman),
                icon: const Icon(Icons.expand_more, color: _hijau),
                label: const Text(
                  'Muat Karyawan Lainnya',
                  style: TextStyle(color: _hijau, fontWeight: FontWeight.w600),
                ),
              ),
            ),
        ],
      ],
    );
  }

  // ======================= Komponen =======================

  // ===================================================================
  // FUNGSI _chip: membuat satu tombol filter status (Semua/Aktif/Nonaktif)
  //   label  = tulisan di chip
  //   jumlah = angka di sebelah tulisan
  //   nilai  = status yang dipilih kalau chip ini diketuk
  //   titik  = warna titik kecil (null = tanpa titik)
  // ===================================================================
  Widget _chip(String label, int jumlah, _FilterStatus nilai, Color? titik) {
    // Apakah chip ini yang sedang dipilih?
    final dipilih = _status == nilai;
    return GestureDetector(
      // Saat diketuk: ingat status yang dipilih dan kembali ke 5 karyawan.
      onTap: () => setState(() {
        _status = nilai;
        _tampil = _perHalaman;
      }),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          // Hijau kalau dipilih, putih kalau tidak.
          color: dipilih ? _hijau : Colors.white,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            // Titik warna (hanya kalau titik tidak null).
            if (titik != null) ...[
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: titik, shape: BoxShape.circle),
              ),
              const SizedBox(width: 6),
            ],
            // Tulisan chip.
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: dipilih ? Colors.white : _teks,
              ),
            ),
            const SizedBox(width: 6),
            // Angka jumlah.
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
  // FUNGSI _kartuKaryawan: membuat satu kartu karyawan (fungsi terpanjang)
  // ===================================================================
  Widget _kartuKaryawan(
      Dokumen d,
      Map<String, String> namaKategori,
      Map<String, String> shiftKategori,
      String? uidSaya,
      ) {
    // Ambil data karyawan dan siapkan nilai yang akan ditampilkan.
    final data = d.data;
    final nama = '${data['nama'] ?? '-'}';
    final email = '${data['email'] ?? ''}';
    final peran = '${data['peran'] ?? ''}';
    final aktif = data['aktif'] == true;
    // Apakah kartu ini milik admin yang sedang login?
    final diriSendiri = d.id == uidSaya;
    // Nama jabatan (kalau tidak ketemu, tampil kodenya).
    final kategori =
        namaKategori[data['id_kategori']] ?? '${data['id_kategori'] ?? '-'}';
    final nip = '${data['nip'] ?? ''}'.trim();
    // Foto profil (null kalau tidak ada foto).
    final foto = LayananProfil.fotoDari(data);
    // Shift mengikuti kategori pekerjaan karyawan.
    final shift = shiftKategori['${data['id_kategori']}'] ?? '';
    final bergabung = _tanggal(data['dibuat_pada']);
    // Tulisan di baris bawah: "Shift ..." kalau ada, kalau tidak "Bergabung ...".
    final info = shift.isNotEmpty
        ? 'Shift $shift'
        : (bergabung.isEmpty ? '' : 'Bergabung $bergabung');

    return GestureDetector(
      // Kartu diketuk: buka FormEditKaryawan sambil mengirim id dan data karyawan.
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FormEditKaryawan(id: d.id, data: data),
          ),
        ),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
          ),
          child: Column(
            children: [
              // ----- Baris atas: avatar + nama + jabatan + email -----
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Stack = menumpuk: avatar di bawah, titik status di atasnya.
                  Stack(
                    children: [
                      // Avatar: foto, atau huruf pertama nama kalau tidak ada foto.
                      CircleAvatar(
                        radius: 24,
                        backgroundColor: _hijauMuda,
                        backgroundImage: foto,
                        child: foto == null
                            ? Text(
                          nama.isEmpty ? '?' : nama[0].toUpperCase(),
                          style: const TextStyle(
                            color: _hijau,
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        )
                            : null,
                      ),
                      // Titik status di pojok kanan bawah avatar: hijau = aktif, abu = nonaktif.
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          width: 12,
                          height: 12,
                          decoration: BoxDecoration(
                            color: aktif
                                ? const Color(0xFF22C55E)
                                : const Color(0xFF9CA3AF),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Nama + label AKTIF/NONAKTIF (turun baris kalau tidak muat).
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            Text(
                              // Akun sendiri diberi tambahan "(Anda)".
                              diriSendiri ? '$nama (Anda)' : nama,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: _teks,
                              ),
                            ),
                            _badge(aktif),
                          ],
                        ),
                        const SizedBox(height: 3),
                        // Jabatan • peran.
                        Text(
                          '$kategori • $peran',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _hijau,
                          ),
                        ),
                        const SizedBox(height: 3),
                        // NIP dan email (kalau NIP kosong, hanya email). Dipotong "..." kalau panjang.
                        Text(
                          nip.isEmpty ? email : 'NIP: $nip  •  $email',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: _teksPudar),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              // Garis pemisah.
              const Divider(height: 1, color: Color(0xFFEDEFF5)),
              const SizedBox(height: 4),
              // ----- Baris bawah: jam shift/bergabung + switch Status Akun -----
              Row(
                children: [
                  // Kalau ada info: tampil ikon dan tulisannya.
                  if (info.isNotEmpty) ...[
                    Icon(
                      // Ikon jam kalau shift, ikon kalender kalau bergabung.
                      shift.isNotEmpty
                          ? Icons.schedule
                          : Icons.calendar_today_outlined,
                      size: 14,
                      color: _teksPudar,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        info,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: _teksPudar),
                      ),
                    ),
                  ] else
                  // Kalau tidak ada info: ruang kosong supaya switch tetap di kanan.
                    const Spacer(),
                  const Text(
                    'Status Akun',
                    style: TextStyle(fontSize: 12, color: _teksPudar),
                  ),
                  const SizedBox(width: 6),
                  // Switch aktif/nonaktif, diperkecil jadi 85%.
                  Transform.scale(
                    scale: 0.85,
                    child: Switch(
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      // Posisi switch mengikuti status aktif.
                      value: aktif,
                      thumbColor: WidgetStateProperty.all(Colors.white),
                      // Warna jalur: hijau kalau hidup, abu kalau mati.
                      trackColor: WidgetStateProperty.resolveWith(
                            (states) => states.contains(WidgetState.selected)
                            ? _hijau
                            : const Color(0xFFD1D5DB),
                      ),
                      trackOutlineColor:
                      WidgetStateProperty.all(Colors.transparent),
                      // Admin tidak boleh menonaktifkan akunnya sendiri.
                      // null = switch mati (tidak bisa digeser).
                      // Akun lain: ubah status di database lewat setAktif.
                      onChanged: diriSendiri
                          ? null
                          : (v) => LayananPengguna.setAktif(d.id, v),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ));
  }

  // ===================================================================
  // FUNGSI _tanggal: mengubah tanggal dari database jadi tulisan "5 Nov 2026"
  // ===================================================================
  String _tanggal(dynamic v) {
    // Kalau bukan tanggal (Timestamp), kembalikan tulisan kosong.
    if (v is! Timestamp) return '';
    // Singkatan nama bulan; urutannya sesuai nomor bulan 1-12.
    const bulan = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final t = v.toDate();
    // bulan[t.month - 1]: nomor bulan dikurangi 1 karena urutan daftar mulai dari 0.
    return '${t.day} ${bulan[t.month - 1]} ${t.year}';
  }

  // ===================================================================
  // FUNGSI _badge: label kecil AKTIF (hijau) atau NONAKTIF (abu) di samping nama
  // ===================================================================
  Widget _badge(bool aktif) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: aktif ? _hijauMuda : const Color(0xFFE6EAF5),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        aktif ? 'AKTIF' : 'NONAKTIF',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: aktif ? _hijau : const Color(0xFF4B5C8A),
        ),
      ),
    );
  }

  // ===================================================================
  // FUNGSI _bukaFilter: membuka panel dari bawah untuk memilih filter peran
  // ===================================================================
  void _bukaFilter() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        // Fungsi kecil: membuat satu pilihan (Semua / Admin / Karyawan).
        Widget pilihan(String label, String nilai) {
          return ChoiceChip(
            label: Text(label),
            // Tercentang kalau sama dengan peran yang sedang dipilih.
            selected: _peran == nilai,
            selectedColor: _hijauMuda,
            onSelected: (_) {
              // Simpan pilihan, kembali ke 5 karyawan, lalu tutup panel.
              setState(() {
                _peran = nilai;
                _tampil = _perHalaman;
              });
              Navigator.pop(ctx);
            },
          );
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Filter berdasarkan peran',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 12),
              // Tiga pilihan peran berjajar.
              Wrap(
                spacing: 8,
                children: [
                  pilihan('Semua', 'semua'),
                  pilihan('Admin', 'admin'),
                  pilihan('Karyawan', 'karyawan'),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}