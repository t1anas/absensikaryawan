// lib/halaman/admin/rekap_kehadiran.dart
//
// Halaman Rekap Kehadiran (admin), terhubung langsung ke Firestore.
// Hanya butuh: cloud_firestore + flutter (tanpa package tambahan).
//
// Kalau nama koleksi / field di Firestore-mu berbeda, cukup ubah class _Cfg.

import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../layanan/layanan_absensi.dart';
import 'ekspor_rekap.dart';

// ============================================================================
// KONFIGURASI NAMA KOLEKSI & FIELD (ubah di sini kalau berbeda)
// ============================================================================
class _Cfg {
  // Koleksi
  static const kolPengguna = 'pengguna';
  static const kolKategori = 'kategori_pekerjaan';
  static const kolPengajuan = 'pengajuan'; // izin / sakit / dinas
  static const kolLibur = 'hari_libur'; // opsional, field: tanggal

  // Filter karyawan
  static const peranKaryawan = 'karyawan';

  // Target kehadiran (%)
  static const targetPersen = 90.0;
}

// ============================================================================
// WARNA
// ============================================================================
class _W {
  static const bg = Color(0xFFF8FAFF);
  static const teks = Color(0xFF0F172A);
  static const abu = Color(0xFF64748B);
  static const garis = Color(0xFFE2E8F0);
  static const teal = Color(0xFF0F766E);
  static const tealMuda = Color(0xFFE6F4F1);
  static const tealBar = Color(0xFF99D5CC);
  static const biru = Color(0xFF2563EB);
  static const biruMuda = Color(0xFFE0EAFF);
  static const kuning = Color(0xFFD97706);
  static const kuningMuda = Color(0xFFFEF3C7);
  static const merah = Color(0xFFDC2626);
  static const merahMuda = Color(0xFFFEE2E2);
  static const kotak = Color(0xFFF1F5F9);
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
class _Karyawan {
  _Karyawan({
    required this.uid,
    required this.kunci,
    required this.nama,
    required this.kategori,
  });
  final String uid; // id dokumen pengguna = uid login
  final Set<String> kunci; // semua id yang dipakai sebagai id_pengguna
  final String nama;
  final String kategori;
}

class _Pengajuan {
  _Pengajuan({
    required this.uid,
    required this.jenis,
    required this.mulai,
    required this.selesai,
  });
  final String uid;
  final String jenis; // huruf kecil
  final DateTime mulai;
  final DateTime selesai;
}

class _Dasar {
  _Dasar({
    required this.karyawan,
    required this.pengajuan,
    required this.libur,
    this.peringatan,
  });
  final List<_Karyawan> karyawan;
  final List<_Pengajuan> pengajuan;
  final Set<String> libur;
  final String? peringatan;
}

class RekapKaryawan {
  RekapKaryawan({
    required this.nama,
    required this.kategori,
    required this.hariKerja,
    required this.hadir,
    required this.izin,
    required this.sakit,
    required this.dinas,
    required this.alpa,
  });
  final String nama;
  final String kategori;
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
  final int hariKerjaTotal;
  final List<DateTime> terlewat; // hari kerja yang sudah lewat (s/d kemarin)
  final List<double?> tren; // 4 minggu, null = belum ada data

  int get jumlahTerlewat => terlewat.length;
  int get totalHadir => rekap.fold(0, (a, r) => a + r.hadir);
  int get totalIzin => rekap.fold(0, (a, r) => a + r.izin);
  int get totalSakit => rekap.fold(0, (a, r) => a + r.sakit);
  int get totalAlpa => rekap.fold(0, (a, r) => a + r.alpa);

  double? get rata {
    final n = rekap.length;
    if (n == 0 || jumlahTerlewat == 0) return null;
    return totalHadir / (n * jumlahTerlewat) * 100;
  }
}

// ============================================================================
// HELPER
// ============================================================================
String _dua(int n) => n.toString().padLeft(2, '0');
String _kunci(DateTime d) => '${d.year}-${_dua(d.month)}-${_dua(d.day)}';

DateTime? _tgl(dynamic v) {
  DateTime? d;
  if (v is Timestamp) {
    d = v.toDate();
  } else if (v is DateTime) {
    d = v;
  } else if (v is String) {
    d = DateTime.tryParse(v.trim());
  }
  if (d == null) return null;
  if (d.isUtc) d = d.toLocal();
  return DateTime(d.year, d.month, d.day);
}

bool _hariKerja(DateTime d, Set<String> libur) =>
    d.weekday <= 5 && !libur.contains(_kunci(d));

String _inisial(String nama) {
  final p = nama.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty);
  if (p.isEmpty) return '?';
  final l = p.toList();
  if (l.length == 1) return l.first[0].toUpperCase();
  return (l[0][0] + l[1][0]).toUpperCase();
}

const _warnaAvatar = [
  [Color(0xFF0F766E), Color(0xFFD5EEEA)],
  [Color(0xFF2563EB), Color(0xFFDCE8FF)],
  [Color(0xFF7C3AED), Color(0xFFEBE2FF)],
  [Color(0xFFD97706), Color(0xFFFDEBC8)],
  [Color(0xFFDB2777), Color(0xFFFCE0EC)],
  [Color(0xFF0891B2), Color(0xFFD3F0F7)],
];

List<Color> _warnaUntuk(String nama) {
  final h = nama.codeUnits.fold<int>(0, (a, b) => a + b);
  return _warnaAvatar[h % _warnaAvatar.length];
}

String _f1(double v) => v.toStringAsFixed(1);

// ============================================================================
// HALAMAN
// ============================================================================
class HalamanRekapKehadiran extends StatefulWidget {
  const HalamanRekapKehadiran({super.key});

  @override
  State<HalamanRekapKehadiran> createState() => _HalamanRekapKehadiranState();
}

class _HalamanRekapKehadiranState extends State<HalamanRekapKehadiran> {
  late DateTime _bulan;
  _Dasar? _dasar;
  _HasilBulan? _hasil;
  _HasilBulan? _sebelumnya;
  bool _memuat = true;
  String? _error;
  int _versi = 0;
  JenisEkspor? _mengekspor;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _bulan = DateTime(now.year, now.month);
    _muat();
  }

  // --------------------------------------------------------------------------
  // PEMUATAN DATA
  // --------------------------------------------------------------------------
  Future<void> _muat({bool segarkan = false}) async {
    final v = ++_versi;
    setState(() {
      _memuat = true;
      _error = null;
    });
    try {
      if (_dasar == null || segarkan) {
        final d = await _muatDasar();
        if (!mounted || v != _versi) return;
        _dasar = d;
      }
      final dasar = _dasar!;
      final prev = DateTime(_bulan.year, _bulan.month - 1);
      // Absensi diambil per dokumen lewat LayananAbsensi (sama seperti fitur
      // lain), jadi tidak butuh izin "list" di Firestore Rules.
      if (segarkan) _cacheAbsen.clear();
      final hariIni = _hariTerlewat(_bulan, dasar.libur);
      // Bulan lalu dibandingkan pada jumlah hari kerja yang sama.
      final hariPrev = _hariTerlewat(prev, dasar.libur, maks: hariIni.length);
      // Kedua bulan dimuat bersamaan.
      final r = await Future.wait([
        _absensiCache(dasar.karyawan, hariIni),
        _absensiCache(dasar.karyawan, hariPrev),
      ]);
      if (!mounted || v != _versi) return;
      final hasil = _hitung(_bulan, dasar, r[0]);
      final sebelumnya =
      _hitung(prev, dasar, r[1], maksHari: hariIni.length);
      setState(() {
        _hasil = hasil;
        _sebelumnya = sebelumnya;
        _memuat = false;
      });
    } catch (e, st) {
      debugPrint('Rekap kehadiran error: $e\n$st');
      if (!mounted || v != _versi) return;
      setState(() {
        _error = e.toString();
        _memuat = false;
      });
    }
  }

  Future<_Dasar> _muatDasar() async {
    final db = FirebaseFirestore.instance;

    // Kategori (opsional)
    final kategori = <String, String>{};
    try {
      final s = await db.collection(_Cfg.kolKategori).get();
      for (final d in s.docs) {
        final m = d.data();
        kategori[d.id] =
            (m['nama'] ?? m['nama_kategori'] ?? '').toString();
      }
    } catch (_) {}

    // Karyawan
    final snap = await db.collection(_Cfg.kolPengguna).get();
    final karyawan = <_Karyawan>[];
    for (final d in snap.docs) {
      final m = d.data();
      if (m['aktif'] == false) continue;
      final peran = (m['peran'] ?? '').toString().toLowerCase();
      if (peran != _Cfg.peranKaryawan) continue;
      final nama = [m['nama'], m['nama_lengkap'], m['name']]
          .map((e) => (e ?? '').toString().trim())
          .firstWhere((e) => e.isNotEmpty, orElse: () => d.id);
      final idKat = m['id_kategori']?.toString();
      karyawan.add(_Karyawan(
        uid: d.id,
        kunci: {
          d.id,
          if (m['id_pengguna'] != null) m['id_pengguna'].toString(),
        },
        nama: nama,
        kategori: idKat == null ? '' : (kategori[idKat] ?? ''),
      ));
    }
    karyawan.sort(
            (a, b) => a.nama.toLowerCase().compareTo(b.nama.toLowerCase()));

    // Pengajuan izin / sakit / dinas yang disetujui
    final pengajuan = <_Pengajuan>[];
    String? peringatan;
    try {
      final s = await db
          .collection(_Cfg.kolPengajuan)
          .where('status', isEqualTo: 'disetujui')
          .get();
      for (final d in s.docs) {
        final m = d.data();
        // Lembur bukan ketidakhadiran (sama seperti LayananPengajuan).
        if (m['jenis'] == 'lembur') continue;
        final mulai = _tgl(m['tanggal_mulai']);
        if (mulai == null) continue;
        final selesai = _tgl(m['tanggal_selesai']) ?? mulai;
        pengajuan.add(_Pengajuan(
          uid: (m['id_pengguna'] ?? '').toString(),
          jenis: (m['jenis'] ?? m['tipe'] ?? m['kategori'] ?? '')
              .toString()
              .toLowerCase(),
          mulai: mulai,
          selesai: selesai,
        ));
      }
    } catch (e) {
      peringatan =
      'Data izin/sakit/dinas tidak bisa dibaca dari koleksi '
          '"${_Cfg.kolPengajuan}", jadi kolom itu tampil 0 dan Alpa bisa '
          'terlalu besar. ($e)';
    }

    // Hari libur nasional / cuti bersama (opsional)
    final libur = <String>{};
    try {
      final s = await db.collection(_Cfg.kolLibur).get();
      for (final d in s.docs) {
        final t = _tgl(d.data()['tanggal']);
        if (t != null) libur.add(_kunci(t));
      }
    } catch (_) {}

    return _Dasar(
      karyawan: karyawan,
      pengajuan: pengajuan,
      libur: libur,
      peringatan: peringatan,
    );
  }

  /// Hari kerja yang sudah lewat (sampai kemarin) pada [bulan].
  List<DateTime> _hariTerlewat(
      DateTime bulan,
      Set<String> libur, {
        int? maks,
      }) {
    final awal = DateTime(bulan.year, bulan.month, 1);
    final akhir = DateTime(bulan.year, bulan.month + 1, 0);
    final now = DateTime.now();
    final kemarin = DateTime(now.year, now.month, now.day - 1);
    final hasil = <DateTime>[];
    for (var d = awal;
    !d.isAfter(akhir) && !d.isAfter(kemarin);
    d = DateTime(d.year, d.month, d.day + 1)) {
      if (_hariKerja(d, libur)) hasil.add(d);
    }
    if (maks != null && hasil.length > maks) {
      hasil.removeRange(maks, hasil.length);
    }
    return hasil;
  }

  final Map<String, List<Set<int>>> _cacheAbsen = {};

  /// Absensi dengan cache per rentang tanggal (pindah bulan jadi instan).
  Future<List<Set<int>>> _absensiCache(
      List<_Karyawan> kar,
      List<DateTime> hari,
      ) async {
    if (hari.isEmpty || kar.isEmpty) {
      return List.generate(kar.length, (_) => <int>{});
    }
    final kunci = '${_kunci(hari.first)}..${_kunci(hari.last)}|${kar.length}';
    final ada = _cacheAbsen[kunci];
    if (ada != null) return ada;
    final hasil = await _ambilAbsensi(kar, hari);
    _cacheAbsen[kunci] = hasil;
    return hasil;
  }

  /// Jalur cepat: satu query atas field `tanggal` (string yyyy-MM-dd).
  /// Kalau Firestore Rules melarang query "list", pakai jalur per dokumen.
  Future<List<Set<int>>> _ambilAbsensi(
      List<_Karyawan> kar,
      List<DateTime> hari,
      ) async {
    try {
      return await _absensiQuery(kar, hari);
    } on FirebaseException catch (e) {
      if (e.code != 'permission-denied') rethrow;
    }
    return _absensiPerDokumen(kar, hari);
  }

  Future<List<Set<int>>> _absensiQuery(
      List<_Karyawan> kar,
      List<DateTime> hari,
      ) async {
    final hasil = List.generate(kar.length, (_) => <int>{});
    final idx = {
      for (var i = 0; i < kar.length; i++)
        for (final k in kar[i].kunci) k: i,
    };
    final boleh = hari.map(_kunci).toSet();
    final s = await FirebaseFirestore.instance
        .collection('absensi')
        .where('tanggal', isGreaterThanOrEqualTo: _kunci(hari.first))
        .where('tanggal', isLessThanOrEqualTo: _kunci(hari.last))
        .get()
        .timeout(const Duration(seconds: 20));
    for (final d in s.docs) {
      final m = d.data();
      final tgl = (m['tanggal'] ?? '').toString();
      if (!boleh.contains(tgl) || m['jam_masuk'] == null) continue;
      final i = idx[(m['id_pengguna'] ?? '').toString()];
      if (i == null) continue;
      hasil[i].add(int.parse(tgl.substring(8)));
    }
    return hasil;
  }

  /// Tanggal (hari dalam bulan) tempat tiap karyawan tercatat absen masuk.
  /// Memakai LayananAbsensi.rentang: dokumen `{uid}_{yyyy-MM-dd}`.
  Future<List<Set<int>>> _absensiPerDokumen(
      List<_Karyawan> kar,
      List<DateTime> hari,
      ) async {
    final hasil = List.generate(kar.length, (_) => <int>{});
    if (hari.isEmpty || kar.isEmpty) return hasil;
    final boleh = hari.map(_kunci).toSet();
    const paket = 20; // beberapa karyawan sekaligus, supaya tidak membanjiri
    for (var i = 0; i < kar.length; i += paket) {
      final akhir = math.min(i + paket, kar.length);
      final peta = await Future.wait([
        for (var j = i; j < akhir; j++)
          LayananAbsensi.rentang(kar[j].uid, hari.first, hari.last),
      ]);
      for (var j = i; j < akhir; j++) {
        peta[j - i].forEach((k, status) {
          if (status.masuk != null && boleh.contains(k)) {
            hasil[j].add(int.parse(k.substring(8)));
          }
        });
      }
    }
    return hasil;
  }

  // --------------------------------------------------------------------------
  // PERHITUNGAN
  // --------------------------------------------------------------------------
  _HasilBulan _hitung(
      DateTime bulan,
      _Dasar dasar,
      List<Set<int>> absen, {
        int? maksHari,
      }) {
    final awal = DateTime(bulan.year, bulan.month, 1);
    final akhir = DateTime(bulan.year, bulan.month + 1, 0);
    final now = DateTime.now();
    final kemarin = DateTime(now.year, now.month, now.day - 1);

    var hariKerjaTotal = 0;
    final terlewat = <DateTime>[];
    for (var d = awal;
    !d.isAfter(akhir);
    d = DateTime(d.year, d.month, d.day + 1)) {
      if (!_hariKerja(d, dasar.libur)) continue;
      hariKerjaTotal++;
      if (!d.isAfter(kemarin)) terlewat.add(d);
    }
    if (maksHari != null && terlewat.length > maksHari) {
      terlewat.removeRange(maksHari, terlewat.length);
    }
    final hariTerlewat = terlewat.map((d) => d.day).toSet();

    final kar = dasar.karyawan;
    final n = kar.length;
    final idx = <String, int>{};
    for (var i = 0; i < n; i++) {
      for (final k in kar[i].kunci) {
        idx[k] = i;
      }
    }

    // Hadir
    final hadirHari = [
      for (var i = 0; i < n; i++)
        (i < absen.length ? absen[i] : <int>{})
            .where(hariTerlewat.contains)
            .toSet(),
    ];

    // Izin / sakit / dinas
    final izin = List.filled(n, 0);
    final sakit = List.filled(n, 0);
    final dinas = List.filled(n, 0);
    final ket = List.generate(n, (_) => <int>{});
    for (final p in dasar.pengajuan) {
      final i = idx[p.uid];
      if (i == null) continue;
      for (final d in terlewat) {
        if (d.isBefore(p.mulai) || d.isAfter(p.selesai)) continue;
        if (hadirHari[i].contains(d.day) || ket[i].contains(d.day)) continue;
        ket[i].add(d.day);
        if (p.jenis.contains('sakit')) {
          sakit[i]++;
        } else if (p.jenis.contains('dinas')) {
          dinas[i]++;
        } else {
          izin[i]++;
        }
      }
    }

    // Rekap per karyawan
    final rekap = <RekapKaryawan>[];
    for (var i = 0; i < n; i++) {
      final hadir = hadirHari[i].length;
      final alpa =
      math.max(0, terlewat.length - hadir - izin[i] - sakit[i] - dinas[i]);
      rekap.add(RekapKaryawan(
        nama: kar[i].nama,
        kategori: kar[i].kategori,
        hariKerja: terlewat.length,
        hadir: hadir,
        izin: izin[i],
        sakit: sakit[i],
        dinas: dinas[i],
        alpa: alpa,
      ));
    }

    // Tren mingguan: 1-7, 8-14, 15-21, 22-akhir
    final minggu = [
      [1, 7],
      [8, 14],
      [15, 21],
      [22, akhir.day],
    ];
    final tren = <double?>[];
    for (final b in minggu) {
      final hariMinggu =
          terlewat.where((d) => d.day >= b[0] && d.day <= b[1]).length;
      if (hariMinggu == 0 || n == 0) {
        tren.add(null);
        continue;
      }
      var hadir = 0;
      for (final s in hadirHari) {
        hadir += s.where((x) => x >= b[0] && x <= b[1]).length;
      }
      tren.add(hadir / (n * hariMinggu) * 100);
    }

    return _HasilBulan(
      rekap: rekap,
      hariKerjaTotal: hariKerjaTotal,
      terlewat: terlewat,
      tren: tren,
    );
  }

  // --------------------------------------------------------------------------
  // AKSI
  // --------------------------------------------------------------------------
  void _gantiBulan(int delta) {
    setState(() => _bulan = DateTime(_bulan.year, _bulan.month + delta));
    _muat();
  }

  Future<void> _pilihBulan() async {
    final p = await showDatePicker(
      context: context,
      initialDate: _bulan,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Pilih bulan',
    );
    if (p == null) return;
    setState(() => _bulan = DateTime(p.year, p.month));
    _muat();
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
          SnackBar(
            content: Text('Ekspor gagal: $e'),
            behavior: SnackBarBehavior.floating,
          ),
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
        height: 50,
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
              : Icon(ikon),
          label: Text(label),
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
        behavior: SnackBarBehavior.floating,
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
      appBar: AppBar(
        backgroundColor: _W.bg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleSpacing: 20,
        title: const Text(
          'Rekap Kehadiran',
          style: TextStyle(
            fontSize: 26,
            fontWeight: FontWeight.w500,
            color: _W.teks,
          ),
        ),
      ),
      body: RefreshIndicator(
        onRefresh: () => _muat(segarkan: true),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _kartuBulan(),
            const SizedBox(height: 14),
            ..._isi(),
          ],
        ),
      ),
    );
  }

  List<Widget> _isi() {
    if (_memuat) {
      return const [
        Padding(
          padding: EdgeInsets.only(top: 80),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_error != null) return [_kartuError(_error!)];
    final h = _hasil;
    final dasar = _dasar;
    if (h == null || dasar == null) return const [];

    if (dasar.karyawan.isEmpty) return [_kartuKosong()];

    final prev = _sebelumnya;
    final bisaBanding = prev != null &&
        h.jumlahTerlewat > 0 &&
        prev.jumlahTerlewat > 0;

    return [
      if (dasar.peringatan != null) ...[
        _Banner(
          ikon: Icons.warning_amber_rounded,
          warna: _W.kuning,
          latar: _W.kuningMuda,
          teks: dasar.peringatan!,
        ),
        const SizedBox(height: 12),
      ],
      if (h.jumlahTerlewat == 0) ...[
        const _Banner(
          ikon: Icons.info_outline,
          warna: _W.biru,
          latar: _W.biruMuda,
          teks: 'Belum ada hari kerja yang terlewati pada bulan ini, '
              'jadi belum ada data kehadiran.',
        ),
        const SizedBox(height: 12),
      ],
      if (h.jumlahTerlewat > 0 && h.totalHadir == 0) ...[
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

  // ---- Pemilih bulan -------------------------------------------------------
  Widget _kartuBulan() {
    final akhir = DateTime(_bulan.year, _bulan.month + 1, 0);
    final nHari = _hasil?.hariKerjaTotal;
    final rentang =
        '1 ${_singkatBulan[_bulan.month - 1]} - ${akhir.day} '
        '${_singkatBulan[_bulan.month - 1]} ${_bulan.year}'
        '${nHari == null ? '' : ' • $nHari Hari Kerja'}';

    return _Kartu(
      radius: 22,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Column(
        children: [
          Row(
            children: [
              _TombolBulan(
                ikon: Icons.chevron_left,
                aktif: false,
                onTap: () => _gantiBulan(-1),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _pilihBulan,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.calendar_month,
                            color: _W.teal, size: 24),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '${_namaBulan[_bulan.month - 1]} ${_bulan.year}',
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: _W.teks,
                            ),
                          ),
                        ),
                        const Icon(Icons.arrow_drop_down, color: _W.abu),
                      ],
                    ),
                  ),
                ),
              ),
              _TombolBulan(
                ikon: Icons.chevron_right,
                aktif: true,
                onTap: () => _gantiBulan(1),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: const BoxDecoration(
                  color: _W.teal,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  rentang,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    color: _W.abu,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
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
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Tren Mingguan',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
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
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: _W.teks,
            ),
          ),
        ),
        _ChipKecil(
          teks: '${h.rekap.length} Karyawan',
          warna: _W.abu,
          latar: _W.kotak,
        ),
      ],
    );
  }

  Widget _kartuKaryawan(RekapKaryawan r) {
    final warna = _warnaUntuk(r.nama);
    final p = r.persen;
    final rendah = p != null && p < _Cfg.targetPersen;

    return _Kartu(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: warna[1],
                child: Text(
                  _inisial(r.nama),
                  style: TextStyle(
                    color: warna[0],
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.nama,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 15,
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
                        const TextStyle(fontSize: 12, color: _W.abu),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _ChipKecil(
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
        ],
      ),
    );
  }

  // ---- Status error / kosong ----------------------------------------------
  Widget _kartuError(String pesan) {
    final izin = pesan.contains('permission-denied');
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
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: _W.teks,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            izin
                ? 'Akses ditolak oleh Firestore Rules. Pastikan akun admin '
                'boleh membaca koleksi ${_Cfg.kolPengguna}, '
                'absensi, dan ${_Cfg.kolPengajuan}.'
                : pesan,
            style: const TextStyle(fontSize: 13, color: _W.abu),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => _muat(segarkan: true),
            style: FilledButton.styleFrom(backgroundColor: _W.teal),
            child: const Text('Coba lagi'),
          ),
        ],
      ),
    );
  }

  Widget _kartuKosong() {
    return _Kartu(
      child: Column(
        children: [
          const Icon(Icons.groups_outlined, size: 40, color: _W.abu),
          const SizedBox(height: 8),
          const Text(
            'Belum ada karyawan aktif',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: _W.teks,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Halaman ini membaca koleksi "${_Cfg.kolPengguna}" dengan '
                'peran == "${_Cfg.peranKaryawan}". Kalau nama koleksi atau '
                'field-mu berbeda, ubah di class _Cfg pada bagian atas file.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: _W.abu),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// KOMPONEN KECIL
// ============================================================================
class _Kartu extends StatelessWidget {
  const _Kartu({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 18,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _TombolBulan extends StatelessWidget {
  const _TombolBulan({
    required this.ikon,
    required this.aktif,
    required this.onTap,
  });

  final IconData ikon;
  final bool aktif;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: aktif ? _W.teal : const Color(0xFFEEF2F7),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(ikon, color: aktif ? Colors.white : _W.teks),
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
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: latar, shape: BoxShape.circle),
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
              fontSize: 28,
              fontWeight: FontWeight.w800,
              color: _W.teks,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(fontSize: 13, color: _W.abu)),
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
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        teks,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: warna,
        ),
      ),
    );
  }
}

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
          color: merah ? _W.merahMuda : _W.kotak,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              '$nilai',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: merah ? _W.merah : _W.teks,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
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