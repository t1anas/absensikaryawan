import 'package:flutter/material.dart';

const latarHalaman = Color(0xFFF1F5F9);
const warnaRedup = Color(0xFF64748B);

const namaJenisPengajuan = <String, String>{
  'sakit': 'Sakit',
  'izin': 'Izin',
  'cuti': 'Cuti',
  'dinas_luar': 'Dinas Luar Kota',
  'lembur': 'Lembur',
};

const _hariSingkat = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];
const _bulanPenuh = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];
const _bulanPendek = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

/// Contoh: "Oktober 2026"
String bulanTahun(DateTime d) => '${_bulanPenuh[d.month - 1]} ${d.year}';

/// Contoh: "Sel, 20 Okt"
String tanggalRingkas(DateTime d) =>
    '${_hariSingkat[d.weekday - 1]}, ${d.day} ${_bulanPendek[d.month - 1]}';

/// Contoh: "Budi Santoso" -> "BS"
String inisialNama(String nama) {
  final kata =
  nama.trim().split(RegExp(r'\s+')).where((k) => k.isNotEmpty).toList();
  if (kata.isEmpty) return '?';
  if (kata.length == 1) return kata.first[0].toUpperCase();
  return (kata.first[0] + kata[1][0]).toUpperCase();
}

class KartuPutih extends StatelessWidget {
  const KartuPutih({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      surfaceTintColor: Colors.transparent,
      elevation: 1,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}

class ChipStatus extends StatelessWidget {
  const ChipStatus({super.key, required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    String label = 'Menunggu';
    Color latar = const Color(0xFFFEF3C7);
    Color teks = const Color(0xFF92400E);
    if (status == 'disetujui') {
      label = 'Disetujui';
      latar = const Color(0xFFDCFCE7);
      teks = const Color(0xFF166534);
    } else if (status == 'ditolak') {
      label = 'Ditolak';
      latar = const Color(0xFFFEE2E2);
      teks = const Color(0xFF991B1B);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: latar,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: teks,
        ),
      ),
    );
  }
}

/// Kepala hijau di bagian atas halaman tab.
class HeaderHalaman extends StatelessWidget {
  const HeaderHalaman({super.key, required this.judul, this.subjudul});

  final String judul;
  final String? subjudul;

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.primary;
    return Container(
      width: double.infinity,
      color: warna,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: SafeArea(
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 12),
            Text(
              judul,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (subjudul != null) ...[
              const SizedBox(height: 4),
              Text(
                subjudul!,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Pemilih bulan (mundur / maju), tidak bisa maju melewati bulan ini.
class PilihBulan extends StatelessWidget {
  const PilihBulan({super.key, required this.bulan, required this.berubah});

  final DateTime bulan;
  final ValueChanged<DateTime> berubah;

  @override
  Widget build(BuildContext context) {
    final sekarang = DateTime.now();
    final berikut = DateTime(bulan.year, bulan.month + 1);
    final bulanIni = DateTime(sekarang.year, sekarang.month);
    final bisaMaju = !berikut.isAfter(bulanIni);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        IconButton(
          tooltip: 'Bulan sebelumnya',
          icon: const Icon(Icons.chevron_left),
          onPressed: () => berubah(DateTime(bulan.year, bulan.month - 1)),
        ),
        Text(
          bulanTahun(bulan),
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
        ),
        IconButton(
          tooltip: 'Bulan berikutnya',
          icon: const Icon(Icons.chevron_right),
          onPressed: bisaMaju ? () => berubah(berikut) : null,
        ),
      ],
    );
  }
}