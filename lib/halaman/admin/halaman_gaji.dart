// lib/halaman/admin/halaman_gaji.dart
//
// Tab "Gaji" (Kalkulasi Gaji + Detail Estimasi Gaji) untuk Portal Admin.
// Data diambil dari Firestore:
//   - pengguna  : LayananPengguna.semuaUrutNama()
//   - kategori  : LayananKategori.semua()  (gaji_per_jam, jam_masuk, jam_pulang)
//   - pengajuan : LayananPengajuan.semuaUntukAdmin()  (cuti/sakit/izin/dinas/lembur)
//   - pengali   : LayananPengaturan.ambilPengaliLembur()
//   - absensi   : koleksi 'absensi' (field: tanggal, id_pengguna, jam_masuk, status_masuk)
//
// Cara hitung (per karyawan, per bulan):
//   gaji per hari  = gaji_per_jam x (jam_pulang - jam_masuk)
//   hari kerja     = Senin-Jumat dalam bulan itu
//   izin           = hari kerja yang tercakup pengajuan DISETUJUI
//                    (cuti, sakit, izin, dinas luar) -> tidak dipotong
//   absen (alpa)   = hari kerja SEBELUM hari ini tanpa jam_masuk dan tanpa izin
//   hari dibayar   = hari kerja - absen   (hari yang belum lewat dianggap hadir)
//   potongan       = absen x gaji per hari
//   upah lembur    = jam lembur disetujui x gaji_per_jam x pengali lembur
//   estimasi gaji  = hari dibayar x gaji per hari + upah lembur
//
//   ekspor        = tombol Ekspor membuat file CSV lalu membuka menu bagikan
//
// Hanya KalkulasiGajiPage yang public, jadi tidak bentrok dengan nama lain.

import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../layanan/dokumen.dart';
import '../../layanan/layanan_kategori.dart';
import '../../layanan/layanan_pengajuan.dart';
import '../../layanan/layanan_pengaturan.dart';
import '../../layanan/layanan_pengguna.dart';

// ====================================================================
// WARNA
// ====================================================================
const _hijau = Color(0xFF0B5D52);
const _hijauMuda = Color(0xFFE3F4EE);
const _biru = Color(0xFF3B6FD4);
const _biruMuda = Color(0xFFE4ECFB);
const _latar = Color(0xFFF4F6FB);
const _teks = Color(0xFF1B1F2A);
const _pudar = Color(0xFF6B7280);
const _oranye = Color(0xFFB45309);
const _oranyeMuda = Color(0xFFFFF4E5);
const _merah = Color(0xFFDC2626);

const _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

// ====================================================================
// HELPER
// ====================================================================

// 1500000 -> "Rp 1.500.000"
String _rp(int v) {
  final neg = v < 0;
  final s = v.abs().toString();
  final b = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '${neg ? '-' : ''}Rp $b';
}

// DateTime -> "yyyy-MM-dd" (format field 'tanggal' di Firestore)
String _kunci(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';

// 11 -> "Nov"
String _bulanPendek(int m) => _namaBulan[m - 1].substring(0, 3);

// Ubah nilai dinamis jadi angka, null kalau gagal
num? _angka(dynamic v) => v is num ? v : num.tryParse('$v');

/// "08:30" -> 510 menit. Kalau format salah -> 0.
int _menit(dynamic v) {
  final b = '$v'.split(':');
  if (b.length != 2) return 0;
  return (int.tryParse(b[0]) ?? 0) * 60 + (int.tryParse(b[1]) ?? 0);
}

/// 150 -> "2 jam 30 menit".
String _fmtJam(int menit) {
  final j = menit ~/ 60, m = menit % 60;
  if (j == 0) return '$m menit';
  return m == 0 ? '$j jam' : '$j jam $m menit';
}

// Dekorasi kartu putih
BoxDecoration _dekor() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(16),
  boxShadow: const [
    BoxShadow(
      color: Color(0x12000000),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ],
);

// Lencana kecil berbentuk pil
Widget _lencana(String t, Color fg, Color bg) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(
    color: bg,
    borderRadius: BorderRadius.circular(20),
  ),
  child: Text(
    t,
    style: TextStyle(fontSize: 10.5, color: fg, fontWeight: FontWeight.w700),
  ),
);

// Tombol ikon bulat; pudar dan nonaktif kalau onTap null
Widget _tombolBulat(IconData ikon, VoidCallback? onTap) => Opacity(
  opacity: onTap == null ? 0.35 : 1,
  child: Material(
    color: _hijauMuda,
    shape: const CircleBorder(),
    child: InkWell(
      customBorder: const CircleBorder(),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Icon(ikon, size: 20, color: _hijau),
      ),
    ),
  ),
);

// Avatar bulat berisi huruf pertama nama
Widget _avatar(String nama, double radius, {Color? latar, Color? warna}) {
  final n = nama.trim();
  return CircleAvatar(
    radius: radius,
    backgroundColor: latar ?? _hijauMuda,
    child: Text(
      n.isEmpty ? '?' : n[0].toUpperCase(),
      style: TextStyle(
        fontWeight: FontWeight.w800,
        fontSize: radius * 0.8,
        color: warna ?? _hijau,
      ),
    ),
  );
}

// ====================================================================
// MODEL HASIL HITUNG
// ====================================================================
// Hasil hitung gaji satu karyawan untuk satu bulan
class _Ringkasan {
  _Ringkasan({
    required this.id,
    required this.nama,
    required this.email,
    required this.kategori,
    required this.gajiJam,
    required this.jamKerja,
    required this.rate,
    required this.hariKerja,
    required this.hadir,
    required this.terlambat,
    required this.absen,
    required this.izin,
    required this.lemburMenit,
    required this.upahLembur,
    required this.status,
  });

  final String id, nama, email, kategori;

  /// gajiJam = gaji per jam dari kategori, rate = gaji per hari kerja.
  final int gajiJam, rate, hariKerja, hadir, terlambat, absen, izin;
  final int lemburMenit, upahLembur;

  /// Jam kerja per hari (jam_pulang - jam_masuk).
  final double jamKerja;

  /// tanggal (1..31) -> 'hadir' | 'terlambat' | 'izin' | 'alpa' | 'libur' | 'belum'
  final Map<int, String> status;

  int get dibayar => hariKerja - absen;
  int get potongan => rate * absen;
  int get penuh => rate * hariKerja;
  int get diterima => rate * dibayar + upahLembur;
}

// Jumlah hari Senin-Jumat dalam bulan
int _hitungHariKerja(DateTime bulan) {
  final n = DateTime(bulan.year, bulan.month + 1, 0).day;
  int c = 0;
  for (int d = 1; d <= n; d++) {
    if (DateTime(bulan.year, bulan.month, d).weekday <= DateTime.friday) c++;
  }
  return c;
}

// Fungsi inti: gabungkan semua data jadi daftar gaji per karyawan aktif
List<_Ringkasan> _hitung({
  required List<Dokumen> pengguna,
  required List<Dokumen> kategori,
  required List<Dokumen> pengajuan,
  required List<QueryDocumentSnapshot<Map<String, dynamic>>> absensi,
  required double pengaliLembur,
  required DateTime bulan,
}) {
  final jumlahHari = DateTime(bulan.year, bulan.month + 1, 0).day;
  final hariKerja = _hitungHariKerja(bulan);
  final now = DateTime.now();
  final hariIni = DateTime(now.year, now.month, now.day);

  final dataKategori = <String, Map<String, dynamic>>{
    for (final k in kategori) k.id: k.data,
  };

  // uid -> { tanggal -> terlambat? }
  final catatan = <String, Map<int, bool>>{};
  for (final d in absensi) {
    final m = d.data();
    if (m['jam_masuk'] is! Timestamp) continue; // belum absen masuk
    final tgl = '${m['tanggal']}';
    final hari = tgl.length >= 10 ? int.tryParse(tgl.substring(8, 10)) : null;
    if (hari == null) continue;
    final uid = '${m['id_pengguna']}';
    (catatan[uid] ??= {})[hari] = m['status_masuk'] == 'terlambat';
  }

  // Pengajuan DISETUJUI: hari izin (cuti/sakit/izin/dinas) dan menit lembur.
  final hariIzin = <String, Set<int>>{};
  final menitLembur = <String, int>{};
  for (final p in pengajuan) {
    final d = p.data;
    if (d['status'] != 'disetujui') continue;
    final uid = '${d['id_pengguna']}';
    final mulai = DateTime.tryParse('${d['tanggal_mulai']}');
    if (mulai == null) continue;

    if (d['jenis'] == 'lembur') {
      if (mulai.year != bulan.year || mulai.month != bulan.month) continue;
      final total = _menit(d['jam_selesai']) - _menit(d['jam_mulai']);
      if (total > 0) menitLembur[uid] = (menitLembur[uid] ?? 0) + total;
    } else {
      // Telusuri tiap hari dari tanggal mulai sampai selesai
      final selesai = DateTime.tryParse('${d['tanggal_selesai']}') ?? mulai;
      for (var t = DateTime(mulai.year, mulai.month, mulai.day);
      !t.isAfter(selesai);
      t = DateTime(t.year, t.month, t.day + 1)) {
        if (t.year == bulan.year && t.month == bulan.month) {
          (hariIzin[uid] ??= {}).add(t.day);
        }
      }
    }
  }

  final hasil = <_Ringkasan>[];
  for (final p in pengguna) {
    // Hanya karyawan aktif (sama dengan logika di beranda admin).
    if (p.data['aktif'] != true || '${p.data['peran']}' != 'karyawan') continue;

    final kat = dataKategori['${p.data['id_kategori']}'];

    // Sama dengan Form Kategori: gaji_per_jam, jam_masuk, jam_pulang.
    final gajiJam = (_angka(kat?['gaji_per_jam']) ?? 0).round();
    var menitKerja = _menit(kat?['jam_pulang']) - _menit(kat?['jam_masuk']);
    if (menitKerja <= 0) menitKerja = 8 * 60; // cadangan kalau jam tak valid
    final jamKerja = menitKerja / 60;
    final rate = (gajiJam * jamKerja).round(); // gaji per hari kerja

    final ada = catatan[p.id] ?? const <int, bool>{};
    final izinUser = hariIzin[p.id] ?? const <int>{};
    final status = <int, String>{};
    int hadir = 0, terlambat = 0, absen = 0, izin = 0;

    // Tentukan status tiap tanggal
    for (int d = 1; d <= jumlahHari; d++) {
      final tgl = DateTime(bulan.year, bulan.month, d);
      final kerja = tgl.weekday <= DateTime.friday;
      final rec = ada[d];
      if (rec != null) {
        status[d] = rec ? 'terlambat' : 'hadir';
        if (kerja) {
          hadir++;
          if (rec) terlambat++;
        }
      } else if (!kerja) {
        status[d] = 'libur';
      } else if (izinUser.contains(d)) {
        status[d] = 'izin'; // disetujui: tidak dipotong
        izin++;
      } else if (tgl.isBefore(hariIni)) {
        status[d] = 'alpa';
        absen++;
      } else {
        status[d] = 'belum';
      }
    }

    final lembur = menitLembur[p.id] ?? 0;
    final upahLembur = (gajiJam * (lembur / 60) * pengaliLembur).round();

    hasil.add(_Ringkasan(
      id: p.id,
      nama: '${p.data['nama'] ?? '-'}',
      email: '${p.data['email'] ?? ''}',
      kategori: '${kat?['nama'] ?? p.data['id_kategori'] ?? ''}',
      gajiJam: gajiJam,
      jamKerja: jamKerja,
      rate: rate,
      hariKerja: hariKerja,
      hadir: hadir,
      terlambat: terlambat,
      absen: absen,
      izin: izin,
      lemburMenit: lembur,
      upahLembur: upahLembur,
      status: status,
    ));
  }
  return hasil;
}

// ====================================================================
// EKSPOR CSV
// ====================================================================

// Bungkus sel dengan kutip bila mengandung ; " atau baris baru
String _selCsv(Object? v) {
  final s = '$v';
  if (s.contains(';') || s.contains('"') || s.contains('\n')) {
    return '"${s.replaceAll('"', '""')}"';
  }
  return s;
}

/// Pemisah titik koma supaya langsung rapi di Excel versi Indonesia.
String _buatCsv(List<_Ringkasan> data, DateTime bulan) {
  final b = StringBuffer('\uFEFF'); // BOM agar Excel membaca UTF-8
  b.writeln('Rekap Gaji ${_namaBulan[bulan.month - 1]} ${bulan.year}');
  // Header kolom
  b.writeln([
    'Nama', 'Kategori', 'Email', 'Gaji per Jam', 'Gaji per Hari',
    'Hari Kerja', 'Hadir', 'Terlambat', 'Izin/Cuti', 'Alpa',
    'Hari Dibayar', 'Potongan Absen', 'Lembur (menit)', 'Upah Lembur',
    'Estimasi Diterima',
  ].map(_selCsv).join(';'));

  // Satu baris per karyawan
  for (final r in data) {
    b.writeln([
      r.nama, r.kategori, r.email, r.gajiJam, r.rate,
      r.hariKerja, r.hadir, r.terlambat, r.izin, r.absen,
      r.dibayar, r.potongan, r.lemburMenit, r.upahLembur, r.diterima,
    ].map(_selCsv).join(';'));
  }

  // Baris total
  final total = data.fold<int>(0, (s, e) => s + e.diterima);
  b.writeln(
    ['TOTAL', '', '', '', '', '', '', '', '', '', '', '', '', '', total]
        .map(_selCsv)
        .join(';'),
  );
  return b.toString();
}

// ====================================================================
// HALAMAN 1 - KALKULASI GAJI
// ====================================================================
// Halaman daftar gaji semua karyawan
class KalkulasiGajiPage extends StatefulWidget {
  const KalkulasiGajiPage({super.key});

  @override
  State<KalkulasiGajiPage> createState() => _KalkulasiGajiPageState();
}

class _KalkulasiGajiPageState extends State<KalkulasiGajiPage> {
  late final Stream<List<Dokumen>> _pengguna = LayananPengguna.semuaUrutNama();
  late final Stream<List<Dokumen>> _kategori = LayananKategori.semua();
  late final Stream<List<Dokumen>> _pengajuan =
  LayananPengajuan.semuaUntukAdmin();
  late Stream<QuerySnapshot<Map<String, dynamic>>> _absensi;
  late DateTime _bulan;

  double _pengaliLembur = 1.5; // bawaan, ditimpa nilai dari pengaturan
  List<_Ringkasan> _terakhir = const []; // hasil hitung terbaru, untuk ekspor

  final _cari = TextEditingController();
  int _filter = 0; // 0 semua, 1 gaji utuh, 2 ada potongan
  String _query = '';

  @override
  void initState() {
    super.initState();
    final n = DateTime.now();
    _bulan = DateTime(n.year, n.month);
    _absensi = _bukaAbsensi();
    _muatPengali();
  }

  @override
  void dispose() {
    _cari.dispose();
    super.dispose();
  }

  // Ambil pengali lembur dari pengaturan
  Future<void> _muatPengali() async {
    try {
      final v = _angka(await LayananPengaturan.ambilPengaliLembur());
      if (v != null && v > 0 && mounted) {
        setState(() => _pengaliLembur = v.toDouble());
      }
    } catch (_) {
      // Gagal memuat: tetap pakai bawaan 1,5.
    }
  }

  // Tulis CSV ke folder sementara lalu bagikan
  Future<void> _ekspor() async {
    final pesan = ScaffoldMessenger.of(context);
    if (_terakhir.isEmpty) {
      pesan.showSnackBar(
        const SnackBar(content: Text('Belum ada data untuk diekspor.')),
      );
      return;
    }
    try {
      final dir = await getTemporaryDirectory();
      final nama =
          'gaji_${_bulan.year}-${_bulan.month.toString().padLeft(2, '0')}.csv';
      final file = File('${dir.path}/$nama');
      await file.writeAsString(_buatCsv(_terakhir, _bulan));
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: 'text/csv')],
          subject:
          'Rekap gaji ${_namaBulan[_bulan.month - 1]} ${_bulan.year}',
        ),
      );
    } catch (e) {
      pesan.showSnackBar(SnackBar(content: Text('Gagal ekspor: $e')));
    }
  }

  // Stream absensi untuk bulan yang dipilih (rentang tanggal string)
  Stream<QuerySnapshot<Map<String, dynamic>>> _bukaAbsensi() {
    final awal = DateTime(_bulan.year, _bulan.month, 1);
    final akhir = DateTime(_bulan.year, _bulan.month + 1, 0);
    return FirebaseFirestore.instance
        .collection('absensi')
        .where('tanggal', isGreaterThanOrEqualTo: _kunci(awal))
        .where('tanggal', isLessThanOrEqualTo: _kunci(akhir))
        .snapshots();
  }

  bool get _bulanBerjalan {
    final n = DateTime.now();
    return _bulan.year == n.year && _bulan.month == n.month;
  }

  // Ganti bulan: -1 mundur, +1 maju
  void _geser(int arah) {
    final baru = DateTime(_bulan.year, _bulan.month + arah);
    final n = DateTime.now();
    if (baru.isAfter(DateTime(n.year, n.month))) return; // tidak ke masa depan
    setState(() {
      _bulan = baru;
      _absensi = _bukaAbsensi();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _latar,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _header(),
            const SizedBox(height: 14),
            _barisPeriode(),
            const SizedBox(height: 10),
            _kartuTanggal(),
            const SizedBox(height: 12),
            // Tunggu keempat stream siap, lalu hitung gaji
            StreamBuilder<List<Dokumen>>(
              stream: _kategori,
              builder: (context, sk) => StreamBuilder<List<Dokumen>>(
                stream: _pengguna,
                builder: (context, sp) => StreamBuilder<List<Dokumen>>(
                  stream: _pengajuan,
                  builder: (context, sj) =>
                      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: _absensi,
                        builder: (context, sa) {
                          final err = sa.error ?? sp.error ?? sk.error ?? sj.error;
                          if (err != null) {
                            return _pesan('Gagal memuat data gaji.\n$err');
                          }
                          if (!sa.hasData ||
                              !sp.hasData ||
                              !sk.hasData ||
                              !sj.hasData) {
                            return const Padding(
                              padding: EdgeInsets.symmetric(vertical: 48),
                              child:
                              Center(child: CircularProgressIndicator()),
                            );
                          }
                          final semua = _hitung(
                            pengguna: sp.data!,
                            kategori: sk.data!,
                            pengajuan: sj.data!,
                            absensi: sa.data!.docs,
                            pengaliLembur: _pengaliLembur,
                            bulan: _bulan,
                          );
                          _terakhir = semua; // disimpan untuk ekspor
                          return _konten(semua);
                        },
                      ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------- bagian atas -------------------------

  Widget _header() {
    return const Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PORTAL ADMIN',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1,
                  color: _pudar,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Gaji',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: _teks,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // Status periode, bulan-tahun, dan tombol Ekspor
  Widget _barisPeriode() {
    final berjalan = _bulanBerjalan;
    return Row(
      children: [
        _lencana(
          berjalan ? '● Periode Berjalan' : '● Periode Selesai',
          berjalan ? _hijau : _pudar,
          berjalan ? _hijauMuda : const Color(0xFFEEF0F4),
        ),
        const SizedBox(width: 8),
        Text(
          '${_bulanPendek(_bulan.month)} ${_bulan.year}',
          style: const TextStyle(color: _pudar, fontSize: 12),
        ),
        const Spacer(),
        OutlinedButton.icon(
          onPressed: _ekspor,
          icon: const Icon(Icons.file_download_outlined, size: 16),
          label: const Text('Ekspor'),
          style: OutlinedButton.styleFrom(
            foregroundColor: _biru,
            backgroundColor: Colors.white,
            visualDensity: VisualDensity.compact,
            side: const BorderSide(color: Color(0xFFE6EAF2)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );
  }

  // Pemilih bulan + info hari kerja efektif
  Widget _kartuTanggal() {
    final akhir = DateTime(_bulan.year, _bulan.month + 1, 0);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: _dekor(),
      child: Column(
        children: [
          Row(
            children: [
              _tombolBulat(Icons.chevron_left, () => _geser(-1)),
              Expanded(
                child: Center(
                  child: Text(
                    '1 - ${akhir.day} ${_namaBulan[_bulan.month - 1]} ${_bulan.year}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _teks,
                    ),
                  ),
                ),
              ),
              _tombolBulat(
                Icons.chevron_right,
                _bulanBerjalan ? null : () => _geser(1),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: _biruMuda,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.info_outline, size: 14, color: _biru),
                const SizedBox(width: 6),
                Text(
                  '${_hitungHariKerja(_bulan)} Hari Kerja Efektif  •  '
                      'Cut-off ${akhir.day} ${_bulanPendek(akhir.month)}',
                  style: const TextStyle(fontSize: 12, color: _biru),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------- konten data -------------------------

  // Kartu total, pencarian, filter, dan daftar karyawan
  Widget _konten(List<_Ringkasan> semua) {
    final utuh = semua.where((e) => e.absen == 0).length;
    final potongan = semua.length - utuh;

    // Terapkan filter chip dan pencarian
    final q = _query.trim().toLowerCase();
    final tampil = semua.where((e) {
      final cocokFilter = _filter == 0 ||
          (_filter == 1 && e.absen == 0) ||
          (_filter == 2 && e.absen > 0);
      final cocokCari = q.isEmpty ||
          e.nama.toLowerCase().contains(q) ||
          e.kategori.toLowerCase().contains(q);
      return cocokFilter && cocokCari;
    }).toList();

    final label = [
      'Semua (${semua.length})',
      'Gaji Utuh ($utuh)',
      'Ada Potongan ($potongan)',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _kartuTotal(semua),
        const SizedBox(height: 14),
        TextField(
          controller: _cari,
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: 'Cari nama karyawan atau kategori...',
            hintStyle: const TextStyle(fontSize: 13, color: _pudar),
            prefixIcon: const Icon(Icons.search, color: _pudar),
            filled: true,
            fillColor: Colors.white,
            contentPadding: EdgeInsets.zero,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        const SizedBox(height: 10),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (int i = 0; i < label.length; i++)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(label[i]),
                    selected: _filter == i,
                    showCheckmark: false,
                    selectedColor: _hijau,
                    backgroundColor: Colors.white,
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _filter == i ? Colors.white : _teks,
                    ),
                    onSelected: (_) => setState(() => _filter = i),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (semua.isEmpty)
          _pesan('Belum ada karyawan aktif.')
        else if (tampil.isEmpty)
          _pesan('Tidak ada karyawan yang cocok.'),
        for (final r in tampil) _kartuKaryawan(r),
      ],
    );
  }

  // Teks pesan di tengah (error/kosong)
  Widget _pesan(String t) => Padding(
    padding: const EdgeInsets.all(32),
    child: Center(
      child: Text(
        t,
        textAlign: TextAlign.center,
        style: const TextStyle(color: _pudar, fontSize: 13),
      ),
    ),
  );

  // Kartu hijau: total estimasi gaji, jumlah karyawan, total potongan
  Widget _kartuTotal(List<_Ringkasan> semua) {
    final total = semua.fold<int>(0, (s, e) => s + e.diterima);
    final potongan = semua.fold<int>(0, (s, e) => s + e.potongan);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: const LinearGradient(
          colors: [Color(0xFF0B5D52), Color(0xFF13806F)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'TOTAL ESTIMASI GAJI KARYAWAN',
                  style: TextStyle(
                    color: Color(0xFFBFE3DA),
                    fontSize: 10.5,
                    letterSpacing: 0.8,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              _lencana(
                _bulanBerjalan ? 'Estimasi Berjalan' : 'Siap Dicairkan',
                Colors.white,
                const Color(0x2EFFFFFF),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _rp(total),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              _miniStat(
                  Icons.groups_outlined, 'Cakupan', '${semua.length} Karyawan'),
              const SizedBox(width: 10),
              _miniStat(
                  Icons.remove_circle_outline, 'Potongan Absen', _rp(potongan)),
            ],
          ),
        ],
      ),
    );
  }

  // Kotak statistik kecil di kartu total
  Widget _miniStat(IconData ikon, String label, String nilai) => Expanded(
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0x1FFFFFFF),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Icon(ikon, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: Color(0xFFBFE3DA),
                    fontSize: 10,
                  ),
                ),
                Text(
                  nilai,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  // Kartu satu karyawan; ditekan untuk buka halaman detail
  Widget _kartuKaryawan(_Ringkasan r) {
    final penuh = r.absen == 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        elevation: 0.5,
        shadowColor: const Color(0x33000000),
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => _DetailGajiPage(r: r, bulan: _bulan),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    _avatar(r.nama, 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.nama,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14.5,
                              color: _teks,
                            ),
                          ),
                          if (r.kategori.isNotEmpty)
                            Text(
                              r.kategori,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: _pudar,
                              ),
                            ),
                        ],
                      ),
                    ),
                    _lencana(
                      penuh ? 'Hadir Penuh' : 'Ada Potongan',
                      penuh ? _hijau : _oranye,
                      penuh ? _hijauMuda : _oranyeMuda,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: _latar,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      _kv('Hari Dibayar', '${r.dibayar} Hari'),
                      _kv('Absen', '${r.absen} Hari'),
                      _kv(
                        'Potongan',
                        _rp(r.potongan),
                        warna: penuh ? _teks : _merah,
                      ),
                    ],
                  ),
                ),
                // Lencana izin/lembur, hanya jika ada
                if (r.izin > 0 || r.lemburMenit > 0) ...[
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      if (r.izin > 0)
                        _lencana('Izin/Cuti ${r.izin} hari', _biru, _biruMuda),
                      if (r.izin > 0 && r.lemburMenit > 0)
                        const SizedBox(width: 6),
                      if (r.lemburMenit > 0)
                        _lencana(
                          'Lembur ${_fmtJam(r.lemburMenit)}',
                          _hijau,
                          _hijauMuda,
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Estimasi Diterima',
                            style: TextStyle(fontSize: 11, color: _pudar),
                          ),
                          Text(
                            _rp(r.diterima),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: _hijau,
                            ),
                          ),
                          if (r.gajiJam == 0)
                            const Padding(
                              padding: EdgeInsets.only(top: 2),
                              child: Text(
                                'Gaji kategori belum diatur',
                                style: TextStyle(fontSize: 11, color: _oranye),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: _pudar),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Label kecil di atas nilai tebal
  Widget _kv(String l, String v, {Color warna = _teks}) => Expanded(
    child: Column(
      children: [
        Text(l, style: const TextStyle(fontSize: 10.5, color: _pudar)),
        const SizedBox(height: 2),
        Text(
          v,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: warna,
          ),
        ),
      ],
    ),
  );
}

// ====================================================================
// HALAMAN 2 - DETAIL ESTIMASI GAJI
// ====================================================================
// Detail satu karyawan: periode, profil, kalender, rincian
class _DetailGajiPage extends StatelessWidget {
  const _DetailGajiPage({required this.r, required this.bulan});

  final _Ringkasan r;
  final DateTime bulan;

  bool get _berjalan {
    final n = DateTime.now();
    return bulan.year == n.year && bulan.month == n.month;
  }

  // Jumlah tanggal dengan status tertentu (untuk legenda)
  int _jumlah(String s) => r.status.values.where((e) => e == s).length;

  /// 8.0 -> "8", 7.5 -> "7,5".
  String _fmtJamKerja(double v) {
    final s = v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(1);
    return s.replaceAll('.', ',');
  }

  @override
  Widget build(BuildContext context) {
    final akhir = DateTime(bulan.year, bulan.month + 1, 0);
    final namaBulan = _namaBulan[bulan.month - 1];

    return Scaffold(
      backgroundColor: _latar,
      appBar: AppBar(
        backgroundColor: _latar,
        elevation: 0,
        scrolledUnderElevation: 0,
        foregroundColor: _teks,
        titleSpacing: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'PORTAL ADMIN',
              style: TextStyle(fontSize: 10, color: _pudar, letterSpacing: 1),
            ),
            Text(
              'Detail Estimasi Gaji',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          // ---- periode ----
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _dekor(),
            child: Row(
              children: [
                const Icon(Icons.event_note_outlined, color: _biru),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'PERIODE PENGGAJIAN',
                        style: TextStyle(
                          fontSize: 10,
                          color: _pudar,
                          letterSpacing: 0.5,
                        ),
                      ),
                      Text(
                        '$namaBulan ${bulan.year} (1 - ${akhir.day} ${_bulanPendek(bulan.month)})',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
                _lencana(
                  _berjalan ? 'Berjalan' : 'Selesai',
                  _berjalan ? _hijau : _pudar,
                  _berjalan ? _hijauMuda : const Color(0xFFEEF0F4),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // ---- profil ----
          Container(
            padding: const EdgeInsets.all(14),
            decoration: _dekor(),
            child: Column(
              children: [
                Row(
                  children: [
                    _avatar(r.nama, 27),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.nama,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          if (r.kategori.isNotEmpty)
                            Text(
                              r.kategori,
                              style: const TextStyle(
                                fontSize: 12,
                                color: _pudar,
                              ),
                            ),
                          if (r.email.isNotEmpty)
                            Text(
                              r.email,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: _pudar,
                              ),
                            ),
                        ],
                      ),
                    ),
                    _lencana('Karyawan Aktif', _biru, _biruMuda),
                  ],
                ),
                const SizedBox(height: 12),
                // Rate harian; oranye jika gaji kategori belum diatur
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: r.gajiJam == 0 ? _oranyeMuda : _biruMuda,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        r.gajiJam == 0
                            ? Icons.warning_amber
                            : Icons.payments_outlined,
                        size: 18,
                        color: r.gajiJam == 0 ? _oranye : _biru,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          r.gajiJam == 0
                              ? 'Gaji kategori belum diatur'
                              : 'Rate Pokok Harian\n'
                              '${_rp(r.gajiJam)}/jam × ${_fmtJamKerja(r.jamKerja)} jam',
                          style: TextStyle(
                            fontSize: 12,
                            color: r.gajiJam == 0 ? _oranye : _biru,
                          ),
                        ),
                      ),
                      if (r.gajiJam > 0)
                        Text(
                          '${_rp(r.rate)} / hari',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 12,
                            color: _biru,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          _kalender(),
          const SizedBox(height: 12),
          _rincian(),
        ],
      ),
    );
  }

  // ------------------------- kalender -------------------------

  // Kalender bulan dengan titik warna status per tanggal
  Widget _kalender() {
    const hari = ['SEN', 'SEL', 'RAB', 'KAM', 'JUM', 'SAB', 'MIN'];
    final jumlahHari = DateTime(bulan.year, bulan.month + 1, 0).day;
    final offset = DateTime(bulan.year, bulan.month, 1).weekday - 1; // kotak kosong sebelum tgl 1
    final baris = ((offset + jumlahHari) / 7).ceil();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _dekor(),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.calendar_month, size: 18, color: _biru),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Kalender Presensi Bulan Ini',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
              Text(
                '$jumlahHari Hari',
                style: const TextStyle(fontSize: 11, color: _pudar),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Legenda warna
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              _legenda(_warna('hadir'), 'Hadir (${_jumlah('hadir')})'),
              _legenda(
                  _warna('terlambat'), 'Terlambat (${_jumlah('terlambat')})'),
              _legenda(_warna('izin'), 'Izin/Cuti (${_jumlah('izin')})'),
              _legenda(_warna('alpa'), 'Alpa (${_jumlah('alpa')})'),
              _legenda(_warna('libur'), 'Libur Pekan (${_jumlah('libur')})'),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final h in hari)
                Expanded(
                  child: Center(
                    child: Text(
                      h,
                      style: const TextStyle(
                        fontSize: 10,
                        color: _pudar,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          // Grid tanggal per minggu
          for (int w = 0; w < baris; w++)
            Row(
              children: [
                for (int c = 0; c < 7; c++)
                  _sel(w * 7 + c - offset + 1, jumlahHari),
              ],
            ),
        ],
      ),
    );
  }

  // Status -> warna titik
  Color _warna(String s) {
    switch (s) {
      case 'hadir':
        return const Color(0xFF22A06B);
      case 'terlambat':
        return const Color(0xFFF5A524);
      case 'izin':
        return _biru;
      case 'alpa':
        return _merah;
      case 'libur':
        return const Color(0xFF9CA3AF);
      default:
        return Colors.transparent; // 'belum'
    }
  }

  // Satu sel tanggal; kosong jika di luar bulan
  Widget _sel(int d, int jumlahHari) {
    if (d < 1 || d > jumlahHari) {
      return const Expanded(child: SizedBox(height: 40));
    }
    final s = r.status[d] ?? 'belum';
    final n = DateTime.now();
    final hariIni =
        bulan.year == n.year && bulan.month == n.month && d == n.day;

    return Expanded(
      child: SizedBox(
        height: 40,
        child: Center(
          child: Container(
            width: 32,
            padding: const EdgeInsets.symmetric(vertical: 3),
            decoration: hariIni
                ? BoxDecoration(
              color: _hijauMuda,
              borderRadius: BorderRadius.circular(8),
            )
                : null,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$d',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: s == 'libur' ? _pudar : _teks,
                  ),
                ),
                const SizedBox(height: 2),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    color: _warna(s),
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _legenda(Color c, String t) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      ),
      const SizedBox(width: 4),
      Text(t, style: const TextStyle(fontSize: 11, color: _teks)),
    ],
  );

  // ------------------------- rincian -------------------------

  // Rincian kalkulasi, urutannya mengikuti rumus di atas file
  Widget _rincian() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: _dekor(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long_outlined, size: 18, color: _biru),
              const SizedBox(width: 6),
              const Expanded(
                child: Text(
                  'Rincian Kalkulasi Gaji',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
              ),
              _lencana('Otomatisasi Sistem', _hijau, _hijauMuda),
            ],
          ),
          const SizedBox(height: 12),
          _baris('Gaji per Jam', '${_rp(r.gajiJam)} / jam'),
          _baris('Gaji Pokok Harian', '${_rp(r.rate)} / hari'),
          _baris('Hari Kerja Efektif', '${r.hariKerja} hari'),
          _baris('Gaji Penuh (${r.hariKerja} hari)', _rp(r.penuh)),
          _baris(
            'Potongan Absen (${r.absen} hari)',
            r.potongan == 0 ? 'Rp 0' : '-${_rp(r.potongan)}',
            warna: r.potongan == 0 ? _teks : _merah,
          ),
          if (r.izin > 0)
            _baris(
              'Izin/Cuti disetujui (${r.izin} hari)',
              'Tidak dipotong',
              warna: _biru,
            ),
          if (r.lemburMenit > 0)
            _baris(
              'Lembur (${_fmtJam(r.lemburMenit)})',
              '+${_rp(r.upahLembur)}',
              warna: _hijau,
            ),
          // Terlambat hanya info, tidak memotong gaji
          if (r.terlambat > 0)
            _baris('Info: terlambat', '${r.terlambat} kali', warna: _oranye),
          const Divider(height: 24),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Estimasi Diterima',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
              Text(
                _rp(r.diterima),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: _hijau,
                ),
              ),
            ],
          ),
          if (_berjalan)
            const Padding(
              padding: EdgeInsets.only(top: 10),
              child: Text(
                'Periode masih berjalan: hari kerja yang belum lewat '
                    'dianggap hadir, jadi angka ini bisa berubah.',
                style: TextStyle(fontSize: 11, color: _pudar),
              ),
            ),
        ],
      ),
    );
  }

  // Satu baris rincian: label kiri, nilai kanan
  Widget _baris(String l, String v, {Color warna = _teks}) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          child: Text(
            l,
            style: const TextStyle(fontSize: 12, color: _pudar),
          ),
        ),
        Text(
          v,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: warna,
          ),
        ),
      ],
    ),
  );
}