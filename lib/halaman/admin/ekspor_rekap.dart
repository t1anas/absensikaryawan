// lib/halaman/admin/ekspor_rekap.dart
//
// Ekspor Rekap Kehadiran ke XLSX dan PDF (format laporan audit).
//
// Package yang dibutuhkan (jalankan sekali di terminal proyek):
//   flutter pub add excel pdf
// (path_provider dan share_plus sudah ada di proyek; share_plus harus v11+)

import 'dart:io';
import 'dart:typed_data';

import 'package:excel/excel.dart' as xl;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

enum JenisEkspor { xlsx, pdf }

// ============================================================================
// MODEL DATA EKSPOR
// ============================================================================
class BarisRekap {
  const BarisRekap({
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

class DataEkspor {
  DataEkspor({
    required this.bulan,
    required this.hariKerjaBulan,
    required this.hariKerjaTerhitung,
    required this.sampaiTanggal,
    required this.baris,
    required this.target,
    required this.dicetakOleh,
  }) : dicetak = DateTime.now();

  final DateTime bulan;
  final int hariKerjaBulan; // total hari kerja dalam bulan (jadwal)
  final int hariKerjaTerhitung; // hari kerja yang sudah terlewat
  final DateTime? sampaiTanggal;
  final List<BarisRekap> baris;
  final double target;
  final String dicetakOleh;
  final DateTime dicetak;

  int get jumlahKaryawan => baris.length;
  int get totalHadir => baris.fold(0, (a, r) => a + r.hadir);
  int get totalIzin => baris.fold(0, (a, r) => a + r.izin);
  int get totalSakit => baris.fold(0, (a, r) => a + r.sakit);
  int get totalDinas => baris.fold(0, (a, r) => a + r.dinas);
  int get totalAlpa => baris.fold(0, (a, r) => a + r.alpa);
  int get totalHariOrang => jumlahKaryawan * hariKerjaTerhitung;

  double? get rata =>
      totalHariOrang == 0 ? null : totalHadir / totalHariOrang * 100;

  int get dibawahTarget =>
      baris.where((r) => r.persen != null && r.persen! < target).length;

  String get periode => '${_namaBulan[bulan.month - 1]} ${bulan.year}';

  String get nomorDokumen =>
      'REK-KHD/${bulan.year}/${_dua(bulan.month)}';

  String get namaFile =>
      'Rekap_Kehadiran_${bulan.year}-${_dua(bulan.month)}';

  /// Kode pendek yang dihitung dari seluruh isi tabel. Kalau isi tabel
  /// diubah setelah dicetak, kode ini tidak akan cocok lagi.
  String get kodeVerifikasi {
    final s = StringBuffer('$nomorDokumen|$hariKerjaTerhitung');
    for (final r in baris) {
      s.write('|${r.nama}:${r.hadir}:${r.izin}:${r.sakit}:${r.dinas}:'
          '${r.alpa}');
    }
    var h = 0x811C9DC5;
    for (final c in s.toString().codeUnits) {
      h ^= c;
      h = (h * 0x01000193) & 0xFFFFFFFF;
    }
    return h.toRadixString(16).toUpperCase().padLeft(8, '0');
  }

  List<String> get catatan => [
    '1. Hari kerja = Senin sampai Jumat dikurangi hari libur yang '
        'terdaftar di sistem. Dihitung sampai '
        '${sampaiTanggal == null ? '-' : _tglPanjang(sampaiTanggal!)} '
        '(hari ini tidak dihitung).',
    '2. Hadir = karyawan memiliki catatan absensi masuk pada hari kerja '
        'tersebut.',
    '3. Izin, Sakit, dan Dinas bersumber dari pengajuan berstatus '
        'disetujui. Hari yang sudah tercatat hadir tidak dihitung ganda.',
    '4. Alpa = Hari Kerja - (Hadir + Izin + Sakit + Dinas).',
    '5. % Kehadiran = Hadir / Hari Kerja x 100. Target kehadiran '
        '${target.toStringAsFixed(0)}%.',
    '6. Dokumen dibuat otomatis oleh sistem dari data absensi pada waktu '
        'cetak. Kode verifikasi dihitung dari isi tabel untuk mendeteksi '
        'perubahan setelah dicetak.',
  ];
}

const _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];

String _dua(int n) => n.toString().padLeft(2, '0');
String _tglPanjang(DateTime d) =>
    '${d.day} ${_namaBulan[d.month - 1]} ${d.year}';
String _waktuCetak(DateTime d) =>
    '${_tglPanjang(d)} ${_dua(d.hour)}:${_dua(d.minute)} WIB';
String _f1(double v) => v.toStringAsFixed(1);

String _ket(BarisRekap r, double target) {
  final p = r.persen;
  if (p == null) return '-';
  return p < target ? 'Di bawah target' : 'Sesuai target';
}

// ============================================================================
// ENTRI UTAMA: buat file, lalu buka lembar bagikan (simpan / kirim)
// ============================================================================
Future<void> ekspor(DataEkspor data, JenisEkspor jenis) async {
  final Uint8List bytes;
  final String ekstensi;
  final String mime;
  switch (jenis) {
    case JenisEkspor.xlsx:
      bytes = _buatXlsx(data);
      ekstensi = 'xlsx';
      mime = 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    case JenisEkspor.pdf:
      bytes = await _buatPdf(data);
      ekstensi = 'pdf';
      mime = 'application/pdf';
  }

  final dir = await getTemporaryDirectory();
  final path = '${dir.path}/${data.namaFile}.$ekstensi';
  await File(path).writeAsBytes(bytes, flush: true);

  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(path, mimeType: mime)],
      subject: 'Rekap Kehadiran ${data.periode}',
      text: 'Rekap Kehadiran ${data.periode} (${data.nomorDokumen})',
    ),
  );
}

// ============================================================================
// XLSX
// ============================================================================
Uint8List _buatXlsx(DataEkspor d) {
  final excel = xl.Excel.createExcel();
  const namaSheet = 'Rekap Kehadiran';
  excel.rename(excel.getDefaultSheet() ?? 'Sheet1', namaSheet);
  final s = excel[namaSheet];

  const kolom = 11; // A..K
  const lebar = [5.0, 30.0, 22.0, 11.0, 9.0, 9.0, 9.0, 9.0, 9.0, 13.0, 18.0];
  for (var i = 0; i < kolom; i++) {
    s.setColumnWidth(i, lebar[i]);
  }

  xl.Border garis() => xl.Border(
    borderStyle: xl.BorderStyle.Thin,
    borderColorHex: xl.ExcelColor.black,
  );

  xl.CellStyle gaya({
    bool tebal = false,
    int ukuran = 10,
    xl.HorizontalAlign rata = xl.HorizontalAlign.Left,
    String? latar,
    bool putih = false,
    bool kotak = false,
    String? warnaTeks,
  }) {
    return xl.CellStyle(
      bold: tebal,
      fontSize: ukuran,
      horizontalAlign: rata,
      verticalAlign: xl.VerticalAlign.Center,
      backgroundColorHex:
      latar == null ? xl.ExcelColor.none : xl.ExcelColor.fromHexString(latar),
      fontColorHex: putih
          ? xl.ExcelColor.white
          : (warnaTeks == null
          ? xl.ExcelColor.black
          : xl.ExcelColor.fromHexString(warnaTeks)),
      leftBorder: kotak ? garis() : xl.Border(),
      rightBorder: kotak ? garis() : xl.Border(),
      topBorder: kotak ? garis() : xl.Border(),
      bottomBorder: kotak ? garis() : xl.Border(),
    );
  }

  void tulis(int kol, int baris, xl.CellValue nilai, [xl.CellStyle? st]) {
    final c = s.cell(
      xl.CellIndex.indexByColumnRow(columnIndex: kol, rowIndex: baris),
    );
    c.value = nilai;
    if (st != null) c.cellStyle = st;
  }

  void gabung(int dari, int sampai, int baris) {
    s.merge(
      xl.CellIndex.indexByColumnRow(columnIndex: dari, rowIndex: baris),
      xl.CellIndex.indexByColumnRow(columnIndex: sampai, rowIndex: baris),
    );
  }

  xl.TextCellValue t(String v) => xl.TextCellValue(v);
  xl.IntCellValue n(int v) => xl.IntCellValue(v);

  var r = 0;

  // Judul
  tulis(0, r, t('LAPORAN REKAPITULASI KEHADIRAN KARYAWAN'),
      gaya(tebal: true, ukuran: 14, rata: xl.HorizontalAlign.Center));
  gabung(0, kolom - 1, r);
  r++;
  tulis(0, r, t('Nomor Dokumen: ${d.nomorDokumen}'),
      gaya(rata: xl.HorizontalAlign.Center));
  gabung(0, kolom - 1, r);
  r += 2;

  // Informasi dokumen
  final info = <List<String>>[
    ['Periode', d.periode],
    ['Hari kerja dalam bulan (jadwal)', '${d.hariKerjaBulan} hari'],
    [
      'Hari kerja terhitung',
      '${d.hariKerjaTerhitung} hari'
          '${d.sampaiTanggal == null ? '' : ' (sampai ${_tglPanjang(d.sampaiTanggal!)})'}',
    ],
    ['Jumlah karyawan', '${d.jumlahKaryawan} orang'],
    [
      'Rata-rata kehadiran',
      d.rata == null
          ? '-'
          : '${_f1(d.rata!)}% (target ${d.target.toStringAsFixed(0)}%)',
    ],
    ['Karyawan di bawah target', '${d.dibawahTarget} orang'],
    ['Dicetak pada', _waktuCetak(d.dicetak)],
    ['Dicetak oleh', d.dicetakOleh],
    ['Kode verifikasi data', d.kodeVerifikasi],
  ];
  for (final b in info) {
    tulis(0, r, t(b[0]), gaya(tebal: true));
    gabung(0, 2, r);
    tulis(3, r, t(': ${b[1]}'), gaya());
    gabung(3, kolom - 1, r);
    r++;
  }
  r++;

  // Header tabel
  const judul = [
    'No', 'Nama Karyawan', 'Kategori', 'Hari Kerja', 'Hadir', 'Izin',
    'Sakit', 'Dinas', 'Alpa', '% Kehadiran', 'Keterangan',
  ];
  final gayaHeader = gaya(
    tebal: true,
    rata: xl.HorizontalAlign.Center,
    latar: '#0F766E',
    putih: true,
    kotak: true,
  );
  for (var i = 0; i < kolom; i++) {
    tulis(i, r, t(judul[i]), gayaHeader);
  }
  r++;

  // Isi tabel
  final tengah = gaya(rata: xl.HorizontalAlign.Center, kotak: true);
  final kiri = gaya(kotak: true);
  for (var i = 0; i < d.baris.length; i++) {
    final b = d.baris[i];
    final p = b.persen;
    final rendah = p != null && p < d.target;
    tulis(0, r, n(i + 1), tengah);
    tulis(1, r, t(b.nama), kiri);
    tulis(2, r, t(b.kategori), kiri);
    tulis(3, r, n(b.hariKerja), tengah);
    tulis(4, r, n(b.hadir), tengah);
    tulis(5, r, n(b.izin), tengah);
    tulis(6, r, n(b.sakit), tengah);
    tulis(7, r, n(b.dinas), tengah);
    tulis(
      8,
      r,
      n(b.alpa),
      b.alpa > 0
          ? gaya(
        rata: xl.HorizontalAlign.Center,
        kotak: true,
        tebal: true,
        warnaTeks: '#DC2626',
      )
          : tengah,
    );
    tulis(
      9,
      r,
      p == null
          ? t('-')
          : xl.DoubleCellValue(double.parse(p.toStringAsFixed(1))),
      rendah
          ? gaya(
        rata: xl.HorizontalAlign.Center,
        kotak: true,
        tebal: true,
        warnaTeks: '#DC2626',
      )
          : tengah,
    );
    tulis(10, r, t(_ket(b, d.target)), tengah);
    r++;
  }

  // Baris total
  final gayaTotal = gaya(
    tebal: true,
    rata: xl.HorizontalAlign.Center,
    latar: '#E6F4F1',
    kotak: true,
  );
  final gayaTotalKiri = gaya(tebal: true, latar: '#E6F4F1', kotak: true);
  tulis(0, r, t('TOTAL (hari-orang)'), gayaTotalKiri);
  gabung(0, 2, r);
  tulis(3, r, n(d.totalHariOrang), gayaTotal);
  tulis(4, r, n(d.totalHadir), gayaTotal);
  tulis(5, r, n(d.totalIzin), gayaTotal);
  tulis(6, r, n(d.totalSakit), gayaTotal);
  tulis(7, r, n(d.totalDinas), gayaTotal);
  tulis(8, r, n(d.totalAlpa), gayaTotal);
  tulis(
    9,
    r,
    d.rata == null
        ? t('-')
        : xl.DoubleCellValue(double.parse(d.rata!.toStringAsFixed(1))),
    gayaTotal,
  );
  tulis(10, r, t(''), gayaTotal);
  r += 2;

  // Catatan
  tulis(0, r, t('Catatan dan dasar perhitungan:'), gaya(tebal: true));
  gabung(0, kolom - 1, r);
  r++;
  for (final c in d.catatan) {
    tulis(0, r, t(c), gaya(ukuran: 9));
    gabung(0, kolom - 1, r);
    r++;
  }
  r += 2;

  // Tanda tangan
  const grup = [
    [0, 2, 'Dibuat oleh,'],
    [3, 6, 'Diperiksa oleh,'],
    [7, 10, 'Disetujui oleh,'],
  ];
  for (final g in grup) {
    final a = g[0] as int;
    final b = g[1] as int;
    tulis(a, r, t(g[2] as String), gaya(rata: xl.HorizontalAlign.Center));
    gabung(a, b, r);
    tulis(a, r + 4, t('(............................)'),
        gaya(rata: xl.HorizontalAlign.Center));
    gabung(a, b, r + 4);
    tulis(a, r + 5, t('Nama / Jabatan'),
        gaya(rata: xl.HorizontalAlign.Center, ukuran: 9));
    gabung(a, b, r + 5);
    tulis(a, r + 6, t('Tanggal: ....................'),
        gaya(rata: xl.HorizontalAlign.Center, ukuran: 9));
    gabung(a, b, r + 6);
  }

  final out = excel.encode();
  if (out == null) throw Exception('Gagal membuat file XLSX');
  return Uint8List.fromList(out);
}

// ============================================================================
// PDF
// ============================================================================
Future<Uint8List> _buatPdf(DataEkspor d) async {
  final teal = PdfColor.fromHex('#0F766E');
  final tealMuda = PdfColor.fromHex('#E6F4F1');
  final merah = PdfColor.fromHex('#DC2626');
  final abu = PdfColor.fromHex('#64748B');
  final garis = PdfColor.fromHex('#94A3B8');

  final doc = pw.Document(
    title: 'Laporan Rekapitulasi Kehadiran ${d.periode}',
    author: d.dicetakOleh,
    subject: d.nomorDokumen,
    creator: 'Aplikasi Absensi',
  );

  pw.Widget sel(
      String teks, {
        bool tebal = false,
        pw.Alignment rata = pw.Alignment.center,
        PdfColor? warna,
        double ukuran = 9,
      }) {
    return pw.Container(
      alignment: rata,
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: pw.Text(
        teks,
        style: pw.TextStyle(
          fontSize: ukuran,
          fontWeight: tebal ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: warna,
        ),
      ),
    );
  }

  // ---- tabel data ----------------------------------------------------------
  const judul = [
    'No', 'Nama Karyawan', 'Kategori', 'Hari Kerja', 'Hadir', 'Izin',
    'Sakit', 'Dinas', 'Alpa', '% Kehadiran', 'Keterangan',
  ];

  final baris = <pw.TableRow>[
    pw.TableRow(
      repeat: true,
      decoration: pw.BoxDecoration(color: teal),
      children: [
        for (final j in judul)
          sel(j, tebal: true, warna: PdfColors.white),
      ],
    ),
  ];

  for (var i = 0; i < d.baris.length; i++) {
    final b = d.baris[i];
    final p = b.persen;
    final rendah = p != null && p < d.target;
    baris.add(
      pw.TableRow(
        children: [
          sel('${i + 1}'),
          sel(b.nama, rata: pw.Alignment.centerLeft),
          sel(b.kategori.isEmpty ? '-' : b.kategori,
              rata: pw.Alignment.centerLeft),
          sel('${b.hariKerja}'),
          sel('${b.hadir}'),
          sel('${b.izin}'),
          sel('${b.sakit}'),
          sel('${b.dinas}'),
          sel('${b.alpa}',
              tebal: b.alpa > 0, warna: b.alpa > 0 ? merah : null),
          sel(p == null ? '-' : '${_f1(p)}%',
              tebal: rendah, warna: rendah ? merah : null),
          sel(_ket(b, d.target), warna: rendah ? merah : null),
        ],
      ),
    );
  }

  baris.add(
    pw.TableRow(
      decoration: pw.BoxDecoration(color: tealMuda),
      children: [
        sel(''),
        sel('TOTAL (hari-orang)',
            tebal: true, rata: pw.Alignment.centerLeft),
        sel(''),
        sel('${d.totalHariOrang}', tebal: true),
        sel('${d.totalHadir}', tebal: true),
        sel('${d.totalIzin}', tebal: true),
        sel('${d.totalSakit}', tebal: true),
        sel('${d.totalDinas}', tebal: true),
        sel('${d.totalAlpa}', tebal: true),
        sel(d.rata == null ? '-' : '${_f1(d.rata!)}%', tebal: true),
        sel(''),
      ],
    ),
  );

  final tabel = pw.Table(
    border: pw.TableBorder.all(color: garis, width: 0.5),
    columnWidths: {
      0: const pw.FixedColumnWidth(26),
      1: const pw.FlexColumnWidth(3),
      2: const pw.FlexColumnWidth(2),
      3: const pw.FixedColumnWidth(48),
      4: const pw.FixedColumnWidth(40),
      5: const pw.FixedColumnWidth(36),
      6: const pw.FixedColumnWidth(38),
      7: const pw.FixedColumnWidth(38),
      8: const pw.FixedColumnWidth(36),
      9: const pw.FixedColumnWidth(60),
      10: const pw.FlexColumnWidth(1.7),
    },
    children: baris,
  );

  // ---- blok informasi ------------------------------------------------------
  final info = <List<String>>[
    ['Periode', d.periode],
    ['Hari kerja dalam bulan (jadwal)', '${d.hariKerjaBulan} hari'],
    [
      'Hari kerja terhitung',
      '${d.hariKerjaTerhitung} hari'
          '${d.sampaiTanggal == null ? '' : ' (sampai ${_tglPanjang(d.sampaiTanggal!)})'}',
    ],
    ['Jumlah karyawan', '${d.jumlahKaryawan} orang'],
    [
      'Rata-rata kehadiran',
      d.rata == null
          ? '-'
          : '${_f1(d.rata!)}% (target ${d.target.toStringAsFixed(0)}%)',
    ],
    ['Karyawan di bawah target', '${d.dibawahTarget} orang'],
    ['Dicetak pada', _waktuCetak(d.dicetak)],
    ['Dicetak oleh', d.dicetakOleh],
  ];

  final blokInfo = pw.Table(
    columnWidths: {
      0: const pw.FixedColumnWidth(170),
      1: const pw.FlexColumnWidth(),
    },
    children: [
      for (final b in info)
        pw.TableRow(
          children: [
            sel(b[0], rata: pw.Alignment.centerLeft, tebal: true),
            sel(': ${b[1]}', rata: pw.Alignment.centerLeft),
          ],
        ),
    ],
  );

  // ---- tanda tangan --------------------------------------------------------
  pw.Widget ttd(String label) {
    return pw.Expanded(
      child: pw.Column(
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 10)),
          pw.SizedBox(height: 52),
          pw.Container(
            width: 150,
            decoration: pw.BoxDecoration(
              border: pw.Border(bottom: pw.BorderSide(width: 0.7)),
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text('Nama / Jabatan',
              style: pw.TextStyle(fontSize: 8, color: abu)),
          pw.SizedBox(height: 2),
          pw.Text('Tanggal: ....................',
              style: pw.TextStyle(fontSize: 8, color: abu)),
        ],
      ),
    );
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.fromLTRB(32, 28, 32, 30),
      footer: (ctx) => pw.Container(
        padding: const pw.EdgeInsets.only(top: 6),
        decoration: pw.BoxDecoration(
          border: pw.Border(top: pw.BorderSide(color: garis, width: 0.5)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              '${d.nomorDokumen}  |  Kode verifikasi: ${d.kodeVerifikasi}'
                  '  |  Dicetak ${_waktuCetak(d.dicetak)}',
              style: pw.TextStyle(fontSize: 8, color: abu),
            ),
            pw.Text(
              'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
              style: pw.TextStyle(fontSize: 8, color: abu),
            ),
          ],
        ),
      ),
      build: (ctx) => [
        pw.Center(
          child: pw.Text(
            'LAPORAN REKAPITULASI KEHADIRAN KARYAWAN',
            style: pw.TextStyle(
              fontSize: 15,
              fontWeight: pw.FontWeight.bold,
              color: teal,
            ),
          ),
        ),
        pw.SizedBox(height: 3),
        pw.Center(
          child: pw.Text(
            'Nomor Dokumen: ${d.nomorDokumen}',
            style: const pw.TextStyle(fontSize: 10),
          ),
        ),
        pw.SizedBox(height: 8),
        pw.Divider(color: teal, thickness: 1.2),
        pw.SizedBox(height: 4),
        blokInfo,
        pw.SizedBox(height: 10),
        tabel,
        pw.SizedBox(height: 12),
        pw.Container(
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'Catatan dan dasar perhitungan:',
                style: pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(height: 3),
              for (final c in d.catatan)
                pw.Padding(
                  padding: const pw.EdgeInsets.only(bottom: 2),
                  child: pw.Text(c, style: const pw.TextStyle(fontSize: 8.5)),
                ),
            ],
          ),
        ),
        pw.SizedBox(height: 16),
        pw.Container(
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              ttd('Dibuat oleh,'),
              ttd('Diperiksa oleh,'),
              ttd('Disetujui oleh,'),
            ],
          ),
        ),
      ],
    ),
  );

  return doc.save();
}