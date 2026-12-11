// lib/halaman/admin/rekap_kehadiran.dart
//
// Halaman Rekap Kehadiran (admin).
//
// Sumber data dan aturan hitung SAMA PERSIS dengan halaman Gaji
// (halaman_gaji.dart), supaya angka Hadir / Izin / Alpa di sini sama dengan
// angka yang dipakai untuk menghitung gaji:
//   - hanya karyawan aktif (aktif == true, peran == 'karyawan')
//   - hari kerja = Senin-Jumat (tanpa tabel hari libur, sama dengan Gaji)
//   - Hadir = ada absen masuk (jam_masuk) pada hari kerja
//   - Izin/Sakit/Dinas = pengajuan DISETUJUI pada hari kerja tanpa absen
//   - Alpa = hari kerja SEBELUM hari ini tanpa absen masuk dan tanpa izin
//   - hari ini: dihitung hadir kalau sudah absen, belum dihitung kalau belum
// Data live (stream), jadi ikut berubah saat ada absen atau pengajuan baru.

import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../layanan/dokumen.dart';
import '../../layanan/layanan_kategori.dart';
import '../../layanan/layanan_pengajuan.dart';
import '../../layanan/layanan_pengguna.dart';
import 'ekspor_rekap.dart';

class _Cfg {
  // Target kehadiran (%)
  static const targetPersen = 90.0;
}

// ============================================================================
// WARNA (sama dengan halaman admin lain)
// ============================================================================
class _W {
  static const bg = Color(0xFFF4F6FB);
  static const teks = Color(0xFF1B1F2A);
  static const abu = Color(0xFF6B7280);
  static const garis = Color(0xFFE2E8F0);
  static const teal = Color(0xFF0B5D52);
  static const tealMuda = Color(0xFFE3F4EE);
  static const tealBar = Color(0xFF9CCFC3);
  static const biru = Color(0xFF3B6FD4);
  static const biruMuda = Color(0xFFE4ECFB);
  static const kuning = Color(0xFFB45309);
  static const kuningMuda = Color(0xFFFFF4E5);
  static const merah = Color(0xFFDC2626);
  static const merahMuda = Color(0xFFFDECEC);
  static const kotak = Color(0xFFEEF0F4);
}

const _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];
const _singkatBulan = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

// ============================================================================
// MODEL
// ============================================================================
class RekapKaryawan {
  RekapKaryawan({
    required this.nama,
    required this.kategori,
    required this.hariKerja,
    required this.hariKerjaBulan,
    required this.hadir,
    required this.izin,
    required this.sakit,
    required this.dinas,
    required this.alpa,
  });
  final String nama;
  final String kategori;

  /// Semua hari kerja (Senin-Jumat) dalam bulan, sama dengan "Hari Kerja
  /// Efektif" di halaman Gaji.
  final int hariKerjaBulan;

  /// Hari dibayar, rumus sama dengan Gaji: hari kerja bulan - alpa.
  int get dibayar => hariKerjaBulan - alpa;

  /// Hari yang dihitung = hadir + izin + sakit + dinas + alpa.
  final int hariKerja;
  final int hadir;
  final int izin;
  final int sakit;
  final int dinas;
  final int alpa;

  double? get persen => hariKerja == 0 ? null : hadir / hariKerja * 100;
}

class _HasilBulan {
  _HasilBulan({
    required this.rekap,
    required this.hariKerjaTotal,
    required this.terlewat,
    required this.tren,
  });
  final List<RekapKaryawan> rekap;
  final int hariKerjaTotal; // Senin-Jumat dalam bulan (sama dengan Gaji)
  final List<DateTime> terlewat; // hari kerja sebelum hari ini
  final List<double?> tren; // 4 minggu, null = belum ada data

  int get jumlahTerlewat => terlewat.length;
  int get totalHadir => rekap.fold(0, (a, r) => a + r.hadir);
  int get totalIzin => rekap.fold(0, (a, r) => a + r.izin);
  int get totalSakit => rekap.fold(0, (a, r) => a + r.sakit);
  int get totalAlpa => rekap.fold(0, (a, r) => a + r.alpa);
  int get totalHariKerja => rekap.fold(0, (a, r) => a + r.hariKerja);
  bool get adaData => totalHariKerja > 0;

  double? get rata {
    if (!adaData) return null;
    return totalHadir / totalHariKerja * 100;
  }
}

// ============================================================================
// HELPER
// ============================================================================
String _f1(double v) => v.toStringAsFixed(1);

String _kunciTgl(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';

// Jumlah hari Senin-Jumat dalam bulan (sama dengan Gaji)
int _hariKerjaBulan(DateTime bulan) {
  final n = DateTime(bulan.year, bulan.month + 1, 0).day;
  var c = 0;
  for (var d = 1; d <= n; d++) {
    if (DateTime(bulan.year, bulan.month, d).weekday <= DateTime.friday) c++;
  }
  return c;
}

// ============================================================================
// PERHITUNGAN (mengikuti _hitung di halaman Gaji)
// ============================================================================
/// [batasHari]: kalau diisi, tanggal di atasnya diabaikan (dipakai untuk
/// membandingkan bulan lalu pada rentang hari yang sama).
_HasilBulan _hitungBulan({
  required DateTime bulan,
  required List<Dokumen> pengguna,
  required List<Dokumen> kategori,
  required List<Dokumen> pengajuan,
  required List<QueryDocumentSnapshot<Map<String, dynamic>>> absensi,
  int? batasHari,
}) {
  final jumlahHari = DateTime(bulan.year, bulan.month + 1, 0).day;
  final now = DateTime.now();
  final hariIni = DateTime(now.year, now.month, now.day);

  final namaKategori = <String, String>{
    for (final k in kategori) k.id: '${k.data['nama'] ?? ''}',
  };

  // uid -> hari (1..31) yang tercatat absen masuk
  final catatan = <String, Set<int>>{};
  for (final d in absensi) {
    final m = d.data();
    if (m['jam_masuk'] is! Timestamp) continue; // belum absen masuk
    final tgl = '${m['tanggal']}';
    final hari = tgl.length >= 10 ? int.tryParse(tgl.substring(8, 10)) : null;
    if (hari == null) continue;
    (catatan['${m['id_pengguna']}'] ??= <int>{}).add(hari);
  }

  // Pengajuan DISETUJUI (bukan lembur): uid -> { hari -> jenis }
  final izinHari = <String, Map<int, String>>{};
  for (final p in pengajuan) {
    final d = p.data;
    if (d['status'] != 'disetujui' || d['jenis'] == 'lembur') continue;
    final mulai = DateTime.tryParse('${d['tanggal_mulai']}');
    if (mulai == null) continue;
    final selesai = DateTime.tryParse('${d['tanggal_selesai']}') ?? mulai;
    final jenis = '${d['jenis']}'.toLowerCase();
    final uid = '${d['id_pengguna']}';
    for (var t = DateTime(mulai.year, mulai.month, mulai.day);
    !t.isAfter(selesai);
    t = DateTime(t.year, t.month, t.day + 1)) {
      if (t.year == bulan.year && t.month == bulan.month) {
        (izinHari[uid] ??= <int, String>{}).putIfAbsent(t.day, () => jenis);
      }
    }
  }

  final rekap = <RekapKaryawan>[];
  final hadirHari = <Set<int>>[]; // untuk tren mingguan
  final terhitung = <Set<int>>[];

  for (final p in pengguna) {
    // Hanya karyawan aktif (sama dengan Gaji dan Beranda admin).
    if (p.data['aktif'] != true || '${p.data['peran']}' != 'karyawan') continue;

    final ada = catatan[p.id] ?? const <int>{};
    final izinUser = izinHari[p.id] ?? const <int, String>{};
    final hadirSet = <int>{};
    final hitungSet = <int>{};
    int hadir = 0, izin = 0, sakit = 0, dinas = 0, alpa = 0;

    for (var d = 1; d <= jumlahHari; d++) {
      if (batasHari != null && d > batasHari) break;
      final tgl = DateTime(bulan.year, bulan.month, d);
      if (tgl.weekday > DateTime.friday) continue; // Sabtu/Minggu
      if (ada.contains(d)) {
        hadir++;
        hadirSet.add(d);
        hitungSet.add(d);
      } else if (izinUser.containsKey(d)) {
        final j = izinUser[d]!;
        if (j.contains('sakit')) {
          sakit++;
        } else if (j.contains('dinas')) {
          dinas++;
        } else {
          izin++;
        }
        hitungSet.add(d);
      } else if (tgl.isBefore(hariIni)) {
        alpa++;
        hitungSet.add(d);
      }
      // selain itu: hari ini/mendatang tanpa absen = belum dihitung
    }

    final idKat = '${p.data['id_kategori']}';
    rekap.add(RekapKaryawan(
      nama: '${p.data['nama'] ?? '-'}',
      kategori: namaKategori[idKat] ?? '',
      hariKerja: hitungSet.length,
      hariKerjaBulan: _hariKerjaBulan(bulan),
      hadir: hadir,
      izin: izin,
      sakit: sakit,
      dinas: dinas,
      alpa: alpa,
    ));
    hadirHari.add(hadirSet);
    terhitung.add(hitungSet);
  }

  // Hari kerja yang sudah lewat (sebelum hari ini) di bulan ini.
  final terlewat = <DateTime>[];
  for (var d = 1; d <= jumlahHari; d++) {
    if (batasHari != null && d > batasHari) break;
    final tgl = DateTime(bulan.year, bulan.month, d);
    if (tgl.weekday <= DateTime.friday && tgl.isBefore(hariIni)) {
      terlewat.add(tgl);
    }
  }

  // Tren mingguan: 1-7, 8-14, 15-21, 22-akhir
  final minggu = [
    [1, 7],
    [8, 14],
    [15, 21],
    [22, jumlahHari],
  ];
  final tren = <double?>[];
  for (final b in minggu) {
    var hadir = 0, penyebut = 0;
    for (var i = 0; i < rekap.length; i++) {
      hadir += hadirHari[i].where((x) => x >= b[0] && x <= b[1]).length;
      penyebut += terhitung[i].where((x) => x >= b[0] && x <= b[1]).length;
    }
    tren.add(penyebut == 0 ? null : hadir / penyebut * 100);
  }

  return _HasilBulan(
    rekap: rekap,
    hariKerjaTotal: _hariKerjaBulan(bulan),
    terlewat: terlewat,
    tren: tren,
  );
}

// ============================================================================
// HALAMAN
// ============================================================================
class HalamanRekapKehadiran extends StatefulWidget {
  const HalamanRekapKehadiran({super.key});

  @override
  State<HalamanRekapKehadiran> createState() => _HalamanRekapKehadiranState();
}

class _HalamanRekapKehadiranState extends State<HalamanRekapKehadiran> {
  // Sumber data yang sama dengan halaman Gaji.
  late final Stream<List<Dokumen>> _pengguna = LayananPengguna.semuaUrutNama();
  late final Stream<List<Dokumen>> _kategori = LayananKategori.semua();
  late final Stream<List<Dokumen>> _pengajuan =
  LayananPengajuan.semuaUntukAdmin();
  late Stream<QuerySnapshot<Map<String, dynamic>>> _absensi;
  late Stream<QuerySnapshot<Map<String, dynamic>>> _absensiLalu;
  late DateTime _bulan;
  JenisEkspor? _mengekspor;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _bulan = DateTime(now.year, now.month);
    _bukaSemua();
  }

  // Stream absensi satu bulan (rentang tanggal string), sama dengan Gaji.
  Stream<QuerySnapshot<Map<String, dynamic>>> _bukaAbsensi(DateTime bulan) {
    final awal = DateTime(bulan.year, bulan.month, 1);
    final akhir = DateTime(bulan.year, bulan.month + 1, 0);
    return FirebaseFirestore.instance
        .collection('absensi')
        .where('tanggal', isGreaterThanOrEqualTo: _kunciTgl(awal))
        .where('tanggal', isLessThanOrEqualTo: _kunciTgl(akhir))
        .snapshots();
  }

  void _bukaSemua() {
    _absensi = _bukaAbsensi(_bulan);
    _absensiLalu = _bukaAbsensi(DateTime(_bulan.year, _bulan.month - 1));
  }

  bool get _bulanBerjalan {
    final n = DateTime.now();
    return _bulan.year == n.year && _bulan.month == n.month;
  }

  // --------------------------------------------------------------------------
  // AKSI
  // --------------------------------------------------------------------------
  void _gantiBulan(int delta) {
    final baru = DateTime(_bulan.year, _bulan.month + delta);
    final n = DateTime.now();
    // Tidak ke masa depan (sama dengan halaman Gaji).
    if (baru.isAfter(DateTime(n.year, n.month))) return;
    setState(() {
      _bulan = baru;
      _bukaSemua();
    });
  }

  Future<void> _pilihBulan() async {
    final p = await showDatePicker(
      context: context,
      initialDate: _bulan,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Pilih bulan',
    );
    if (p == null) return;
    setState(() {
      _bulan = DateTime(p.year, p.month);
      _bukaSemua();
    });
  }

  Future<void> _ekspor(_HasilBulan h, JenisEkspor jenis) async {
    if (_mengekspor != null) return;
    setState(() => _mengekspor = jenis);
    try {
      final data = DataEkspor(
        bulan: _bulan,
        hariKerjaBulan: h.hariKerjaTotal,
        hariKerjaTerhitung: h.jumlahTerlewat,
        sampaiTanggal: h.terlewat.isEmpty ? null : h.terlewat.last,
        target: _Cfg.targetPersen,
        dicetakOleh: FirebaseAuth.instance.currentUser?.email ?? 'Admin',
        baris: [
          for (final r in h.rekap)
            BarisRekap(
              nama: r.nama,
              kategori: r.kategori,
              hariKerja: r.hariKerja,
              hadir: r.hadir,
              izin: r.izin,
              sakit: r.sakit,
              dinas: r.dinas,
              alpa: r.alpa,
            ),
        ],
      );
      await ekspor(data, jenis);
    } catch (e, st) {
      debugPrint('Ekspor rekap error: $e\n$st');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal ekspor: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _mengekspor = null);
    }
  }

  Widget _tombolEkspor(
      _HasilBulan h,
      JenisEkspor jenis,
      String label,
      IconData ikon,
      ) {
    final sibuk = _mengekspor == jenis;
    return Expanded(
      child: SizedBox(
        height: 52,
        child: FilledButton.icon(
          onPressed: _mengekspor == null ? () => _ekspor(h, jenis) : null,
          icon: sibuk
              ? const SizedBox(
            width: 18,
            height: 18,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: Colors.white,
            ),
          )
              : Icon(ikon, size: 20),
          label: Text(
            label,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: _W.teal,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _salin(_HasilBulan h) async {
    String bersih(String s) => s.replaceAll(RegExp(r'[\t\r\n]'), ' ');
    final b = StringBuffer()
      ..writeln([
        'Nama', 'Kategori', 'Hari Kerja', 'Hadir', 'Izin',
        'Sakit', 'Dinas', 'Alpa', 'Persentase',
      ].join('\t'));
    for (final r in h.rekap) {
      b.writeln([
        bersih(r.nama),
        bersih(r.kategori),
        r.hariKerja,
        r.hadir,
        r.izin,
        r.sakit,
        r.dinas,
        r.alpa,
        r.persen == null ? '-' : '${_f1(r.persen!)}%',
      ].join('\t'));
    }
    await Clipboard.setData(ClipboardData(text: b.toString()));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Rekap ${_namaBulan[_bulan.month - 1]} ${_bulan.year} disalin. '
              'Tempel di Excel atau Google Sheets.',
        ),
      ),
    );
  }

  // --------------------------------------------------------------------------
  // UI
  // --------------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _W.bg,
      body: SafeArea(
        child: RefreshIndicator(
          // Data sudah live; tarik-segarkan membuka ulang stream absensi.
          onRefresh: () async {
            setState(_bukaSemua);
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              _header(),
              const SizedBox(height: 14),
              _kartuBulan(),
              const SizedBox(height: 14),
              _dataLive(),
            ],
          ),
        ),
      ),
    );
  }

  // Tunggu semua stream siap, lalu hitung (pola sama dengan halaman Gaji).
  Widget _dataLive() {
    return StreamBuilder<List<Dokumen>>(
      stream: _kategori,
      builder: (context, sk) => StreamBuilder<List<Dokumen>>(
        stream: _pengguna,
        builder: (context, sp) => StreamBuilder<List<Dokumen>>(
          stream: _pengajuan,
          builder: (context, sj) =>
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _absensi,
                builder: (context, sa) =>
                    StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      stream: _absensiLalu,
                      builder: (context, sl) {
                        final err =
                            sa.error ?? sl.error ?? sp.error ?? sk.error ?? sj.error;
                        if (err != null) return _kartuError('$err');
                        if (!sa.hasData ||
                            !sl.hasData ||
                            !sp.hasData ||
                            !sk.hasData ||
                            !sj.hasData) {
                          return const Padding(
                            padding: EdgeInsets.only(top: 80),
                            child: Center(child: CircularProgressIndicator()),
                          );
                        }
                        final h = _hitungBulan(
                          bulan: _bulan,
                          pengguna: sp.data!,
                          kategori: sk.data!,
                          pengajuan: sj.data!,
                          absensi: sa.data!.docs,
                        );
                        // Bulan lalu dibandingkan pada rentang tanggal yang sama.
                        final prev = _hitungBulan(
                          bulan: DateTime(_bulan.year, _bulan.month - 1),
                          pengguna: sp.data!,
                          kategori: sk.data!,
                          pengajuan: sj.data!,
                          absensi: sl.data!.docs,
                          batasHari: _bulanBerjalan ? DateTime.now().day : null,
                        );
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: _isi(h, prev),
                        );
                      },
                    ),
              ),
        ),
      ),
    );
  }

  // Header sama dengan tab Gaji / Karyawan / Validasi.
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
                  color: _W.abu,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Rekap Kehadiran',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: _W.teks,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _isi(_HasilBulan h, _HasilBulan prev) {
    if (h.rekap.isEmpty) return [_kartuKosong()];

    final bisaBanding = h.adaData && prev.adaData;

    return [
      if (!h.adaData) ...[
        const _Banner(
          ikon: Icons.info_outline,
          warna: _W.biru,
          latar: _W.biruMuda,
          teks: 'Belum ada hari kerja yang terhitung pada bulan ini, '
              'jadi belum ada data kehadiran.',
        ),
        const SizedBox(height: 12),
      ],
      if (h.adaData && h.totalHadir == 0) ...[
        const _Banner(
          ikon: Icons.info_outline,
          warna: _W.biru,
          latar: _W.biruMuda,
          teks: 'Belum ada catatan absen masuk pada bulan ini, jadi semua '
              'hari kerja dihitung Alpa kecuali ada izin, sakit, atau dinas '
              'yang disetujui.',
        ),
        const SizedBox(height: 12),
      ],
      _gridStatistik(h, bisaBanding ? prev : null),
      const SizedBox(height: 14),
      _kartuTren(h),
      const SizedBox(height: 18),
      _headerDaftar(h),
      const SizedBox(height: 10),
      for (final r in h.rekap) ...[
        _kartuKaryawan(r),
        const SizedBox(height: 10),
      ],
      const SizedBox(height: 6),
      Row(
        children: [
          _tombolEkspor(
            h,
            JenisEkspor.xlsx,
            'Excel (XLSX)',
            Icons.table_chart_outlined,
          ),
          const SizedBox(width: 10),
          _tombolEkspor(
            h,
            JenisEkspor.pdf,
            'PDF Audit',
            Icons.picture_as_pdf_outlined,
          ),
        ],
      ),
      const SizedBox(height: 6),
      Center(
        child: TextButton.icon(
          onPressed: () => _salin(h),
          icon: const Icon(Icons.content_copy, size: 16),
          label: const Text('Salin tabel ke clipboard'),
          style: TextButton.styleFrom(foregroundColor: _W.abu),
        ),
      ),
    ];
  }

  // ---- Pemilih bulan (gaya halaman Gaji) -----------------------------------
  Widget _kartuBulan() {
    final akhir = DateTime(_bulan.year, _bulan.month + 1, 0);
    final nHari = _hariKerjaBulan(_bulan);
    final berjalan = _bulanBerjalan;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _Lencana(
              teks: berjalan ? '● Periode Berjalan' : '● Periode Selesai',
              warna: berjalan ? _W.teal : _W.abu,
              latar: berjalan ? _W.tealMuda : _W.kotak,
            ),
            const SizedBox(width: 8),
            Text(
              '${_singkatBulan[_bulan.month - 1]} ${_bulan.year}',
              style: const TextStyle(color: _W.abu, fontSize: 12),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _Kartu(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Row(
                children: [
                  _TombolBulat(
                    ikon: Icons.chevron_left,
                    onTap: () => _gantiBulan(-1),
                  ),
                  Expanded(
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: _pilihBulan,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Center(
                          child: Text(
                            '1 - ${akhir.day} ${_namaBulan[_bulan.month - 1]} '
                                '${_bulan.year}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: _W.teks,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  _TombolBulat(
                    ikon: Icons.chevron_right,
                    onTap: berjalan ? null : () => _gantiBulan(1),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: _W.biruMuda,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.info_outline, size: 14, color: _W.biru),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        '$nHari Hari Kerja Efektif  •  '
                            'Cut-off ${akhir.day} '
                            '${_singkatBulan[akhir.month - 1]}',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: _W.biru),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---- Kartu statistik -----------------------------------------------------
  Widget _gridStatistik(_HasilBulan h, _HasilBulan? p) {
    _Delta? dPersen;
    if (p != null && h.rata != null && p.rata != null) {
      final d = h.rata! - p.rata!;
      dPersen = d.abs() < 0.05
          ? const _Delta('Tetap', _W.abu, _W.kotak)
          : _Delta(
        '${d > 0 ? '+' : '-'}${_f1(d.abs())}%',
        d > 0 ? _W.teal : _W.merah,
        d > 0 ? _W.tealMuda : _W.merahMuda,
      );
    }

    _Delta? dHari(int now, int? prev, {required bool naikBaik}) {
      if (prev == null) return null;
      final d = now - prev;
      if (d == 0) return const _Delta('Tetap', _W.abu, _W.kotak);
      final baik = (d > 0) == naikBaik;
      return _Delta(
        '${d > 0 ? '+' : '-'}${d.abs()} hari',
        baik ? _W.teal : _W.merah,
        baik ? _W.tealMuda : _W.merahMuda,
      );
    }

    final izinP = p?.totalIzin;
    final sakitP = p?.rekap.fold<int>(0, (a, r) => a + r.sakit);
    final alpaP = p?.totalAlpa;
    final sakitNow = h.rekap.fold<int>(0, (a, r) => a + r.sakit);

    final kartu = [
      _StatCard(
        ikon: Icons.check_circle_outline,
        warna: _W.teal,
        latar: _W.tealMuda,
        label: 'Total Hadir',
        nilai: '${h.totalHadir}',
        delta: dPersen,
        keterangan: h.rata == null ? null : '${_f1(h.rata!)}% kehadiran',
      ),
      _StatCard(
        ikon: Icons.event_available_outlined,
        warna: _W.biru,
        latar: _W.biruMuda,
        label: 'Izin Disetujui',
        nilai: '${h.totalIzin}',
        delta: dHari(h.totalIzin, izinP, naikBaik: false),
      ),
      _StatCard(
        ikon: Icons.healing_outlined,
        warna: _W.kuning,
        latar: _W.kuningMuda,
        label: 'Sakit',
        nilai: '$sakitNow',
        delta: dHari(sakitNow, sakitP, naikBaik: false),
      ),
      _StatCard(
        ikon: Icons.cancel_outlined,
        warna: _W.merah,
        latar: _W.merahMuda,
        label: 'Alpa',
        nilai: '${h.totalAlpa}',
        delta: dHari(h.totalAlpa, alpaP, naikBaik: false),
      ),
    ];

    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: kartu[0]),
              const SizedBox(width: 12),
              Expanded(child: kartu[1]),
            ],
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: kartu[2]),
              const SizedBox(width: 12),
              Expanded(child: kartu[3]),
            ],
          ),
        ),
      ],
    );
  }

  // ---- Tren mingguan -------------------------------------------------------
  Widget _kartuTren(_HasilBulan h) {
    const areaH = 126.0;
    const barMaks = 100.0;
    final nilai = h.tren;

    int? idxMaks;
    for (var i = 0; i < nilai.length; i++) {
      final v = nilai[i];
      if (v != null && (idxMaks == null || v > nilai[idxMaks]!)) idxMaks = i;
    }

    Widget kolom(int i) {
      final v = nilai[i];
      final tertinggi = i == idxMaks;
      final tinggi = v == null ? 4.0 : barMaks * v.clamp(0, 100) / 100;
      return Expanded(
        child: Column(
          children: [
            SizedBox(
              height: areaH,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (tertinggi) ...[
                        const Icon(Icons.trending_up,
                            size: 15, color: _W.teal),
                        const SizedBox(width: 2),
                      ],
                      Text(
                        v == null ? '–' : '${_f1(v)}%',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                          tertinggi ? FontWeight.w800 : FontWeight.w600,
                          color: tertinggi ? _W.teal : _W.abu,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: 36,
                    height: tinggi,
                    decoration: BoxDecoration(
                      color: v == null
                          ? _W.garis
                          : (tertinggi ? _W.teal : _W.tealBar),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(
              height: 26,
              child: Center(
                child: Text(
                  'Mgg ${i + 1}',
                  style: const TextStyle(fontSize: 12, color: _W.abu),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return _Kartu(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.show_chart, size: 18, color: _W.teal),
              const SizedBox(width: 8),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tren Mingguan',
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: _W.teks,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Garis putus-putus = target 90%',
                      style: TextStyle(fontSize: 12, color: _W.abu),
                    ),
                  ],
                ),
              ),
              if (h.rata != null)
                _ChipKecil(
                  teks: 'Rata-rata ${_f1(h.rata!)}%',
                  warna: _W.teal,
                  latar: _W.tealMuda,
                ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: areaH + 26,
            child: Stack(
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (var i = 0; i < nilai.length; i++) kolom(i)],
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: areaH,
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _GarisPutusPainter(
                        areaH - barMaks * (_Cfg.targetPersen / 100),
                        _W.kuning,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---- Daftar karyawan -----------------------------------------------------
  Widget _headerDaftar(_HasilBulan h) {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Daftar Karyawan',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: _W.teks,
            ),
          ),
        ),
        _ChipKecil(
          teks: '${h.rekap.length} Karyawan',
          warna: _W.teal,
          latar: _W.tealMuda,
        ),
      ],
    );
  }

  Widget _kartuKaryawan(RekapKaryawan r) {
    final p = r.persen;
    final rendah = p != null && p < _Cfg.targetPersen;
    final nama = r.nama.trim();

    return _Kartu(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              // Avatar sama dengan halaman Kelola Karyawan / Gaji.
              CircleAvatar(
                radius: 22,
                backgroundColor: _W.tealMuda,
                child: Text(
                  nama.isEmpty ? '?' : nama[0].toUpperCase(),
                  style: const TextStyle(
                    color: _W.teal,
                    fontWeight: FontWeight.w800,
                    fontSize: 17,
                  ),
                ),
              ),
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
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: _W.teks,
                      ),
                    ),
                    if (r.kategori.isNotEmpty)
                      Text(
                        r.kategori,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                        const TextStyle(fontSize: 11.5, color: _W.abu),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _Lencana(
                teks: p == null ? '-' : '${_f1(p)}%',
                warna: p == null
                    ? _W.abu
                    : (rendah ? _W.merah : _W.teal),
                latar: p == null
                    ? _W.kotak
                    : (rendah ? _W.merahMuda : _W.tealMuda),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _MiniKotak(label: 'Hadir', nilai: r.hadir),
              _MiniKotak(label: 'Izin', nilai: r.izin),
              _MiniKotak(label: 'Sakit', nilai: r.sakit),
              _MiniKotak(label: 'Dinas', nilai: r.dinas),
              _MiniKotak(label: 'Alpa', nilai: r.alpa, merah: r.alpa > 0),
            ],
          ),
          const SizedBox(height: 10),
          // Penghubung ke halaman Gaji: angka yang sama dengan "Hari Dibayar".
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: _W.tealMuda,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                const Icon(Icons.payments_outlined,
                    size: 16, color: _W.teal),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Hari dibayar (sesuai Gaji)',
                    style: TextStyle(fontSize: 12, color: _W.teal),
                  ),
                ),
                Text(
                  '${r.dibayar} dari ${r.hariKerjaBulan} hari',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: _W.teal,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---- Status error / kosong ----------------------------------------------
  Widget _kartuError(String pesan) {
    return _Kartu(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.error_outline, color: _W.merah),
              SizedBox(width: 8),
              Text(
                'Data rekap gagal dimuat',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14.5,
                  color: _W.teks,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(pesan, style: const TextStyle(fontSize: 13, color: _W.abu)),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => setState(_bukaSemua),
            style: FilledButton.styleFrom(
              backgroundColor: _W.teal,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }

  Widget _kartuKosong() {
    return const _Kartu(
      child: Column(
        children: [
          Icon(Icons.groups_outlined, size: 40, color: _W.abu),
          SizedBox(height: 8),
          Text(
            'Belum ada karyawan aktif',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 14.5,
              color: _W.teks,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// KOMPONEN KECIL
// ============================================================================

// Kartu putih radius 18 tanpa bayangan, sama dengan halaman Karyawan/Validasi.
class _Kartu extends StatelessWidget {
  const _Kartu({
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
      ),
      child: child,
    );
  }
}

// Tombol ikon bulat hijau muda; pudar dan nonaktif kalau onTap null.
class _TombolBulat extends StatelessWidget {
  const _TombolBulat({required this.ikon, required this.onTap});

  final IconData ikon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Material(
        color: _W.tealMuda,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(ikon, size: 20, color: _W.teal),
          ),
        ),
      ),
    );
  }
}

// Lencana bentuk pil, sama dengan _lencana di halaman Gaji.
class _Lencana extends StatelessWidget {
  const _Lencana({
    required this.teks,
    required this.warna,
    required this.latar,
  });

  final String teks;
  final Color warna;
  final Color latar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        teks,
        style: TextStyle(
          fontSize: 10.5,
          color: warna,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _Delta {
  const _Delta(this.teks, this.warna, this.latar);
  final String teks;
  final Color warna;
  final Color latar;
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.ikon,
    required this.warna,
    required this.latar,
    required this.label,
    required this.nilai,
    this.delta,
    this.keterangan,
  });

  final IconData ikon;
  final Color warna;
  final Color latar;
  final String label;
  final String nilai;
  final _Delta? delta;
  final String? keterangan;

  @override
  Widget build(BuildContext context) {
    return _Kartu(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: latar,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(ikon, color: warna, size: 20),
              ),
              const Spacer(),
              if (delta != null)
                _ChipKecil(
                  teks: delta!.teks,
                  warna: delta!.warna,
                  latar: delta!.latar,
                ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            nilai,
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: _W.teks,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 12.5, color: _W.abu)),
          if (keterangan != null) ...[
            const SizedBox(height: 2),
            Text(
              keterangan!,
              style: TextStyle(
                fontSize: 11,
                color: warna,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ChipKecil extends StatelessWidget {
  const _ChipKecil({
    required this.teks,
    required this.warna,
    required this.latar,
  });

  final String teks;
  final Color warna;
  final Color latar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        teks,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
          color: warna,
        ),
      ),
    );
  }
}

// Kotak angka kecil; latar abu muda seperti ringkasan di kartu Gaji.
class _MiniKotak extends StatelessWidget {
  const _MiniKotak({
    required this.label,
    required this.nilai,
    this.merah = false,
  });

  final String label;
  final int nilai;
  final bool merah;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: merah ? _W.merahMuda : _W.bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              '$nilai',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: merah ? _W.merah : _W.teks,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                color: merah ? _W.merah : _W.abu,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({
    required this.ikon,
    required this.warna,
    required this.latar,
    required this.teks,
  });

  final IconData ikon;
  final Color warna;
  final Color latar;
  final String teks;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(ikon, color: warna, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              teks,
              style: TextStyle(fontSize: 12.5, color: warna, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

class _GarisPutusPainter extends CustomPainter {
  _GarisPutusPainter(this.y, this.warna);

  final double y;
  final Color warna;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = warna
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    var x = 0.0;
    while (x < size.width) {
      canvas.drawLine(
        Offset(x, y),
        Offset(math.min(x + 6, size.width), y),
        p,
      );
      x += 10;
    }
  }

  @override
  bool shouldRepaint(covariant _GarisPutusPainter old) =>
      old.y != y || old.warna != warna;
}