import 'package:flutter/material.dart';

const _namaHari = [
  'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
];
const _namaBulan = [
  'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
  'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
];
const _bulanSingkat = [
  'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
  'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
];

TimeOfDay jamDariString(String s) {
  final p = s.split(':');
  return TimeOfDay(hour: int.parse(p[0]), minute: int.parse(p[1]));
}

String jamKeString(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

int menitDari(TimeOfDay t) => t.hour * 60 + t.minute;

String rupiah(num n) {
  final s = n.round().toString();
  final dipisah = s.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
        (_) => '.',
  );
  return 'Rp $dipisah';
}

/// Contoh: "Selasa, 20 Oktober 2026"
String tanggalLengkap(DateTime d) =>
    '${_namaHari[d.weekday - 1]}, ${d.day} ${_namaBulan[d.month - 1]} ${d.year}';

/// Contoh: "14 Okt 2026"
String tanggalSingkat(DateTime d) =>
    '${d.day} ${_bulanSingkat[d.month - 1]} ${d.year}';

/// Contoh: "2026-10-20" (dipakai sebagai ID/field tanggal di Firestore)
String kunciTanggal(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
        '${d.month.toString().padLeft(2, '0')}-'
        '${d.day.toString().padLeft(2, '0')}';

/// Contoh: "07:58"
String jamDariWaktu(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

/// pagi / siang / sore / malam
String ucapanWaktu(DateTime d) {
  final j = d.hour;
  if (j < 11) return 'pagi';
  if (j < 15) return 'siang';
  if (j < 18) return 'sore';
  return 'malam';
}

/// Contoh: "14 – 15 Okt 2026" atau "14 Okt 2026" kalau satu hari.
String rentangTanggal(String mulai, String selesai) {
  final a = DateTime.parse(mulai);
  final b = DateTime.parse(selesai);
  if (mulai == selesai) return tanggalSingkat(a);
  if (a.year == b.year && a.month == b.month) {
    return '${a.day} – ${b.day} ${_bulanSingkat[a.month - 1]} ${a.year}';
  }
  return '${tanggalSingkat(a)} – ${tanggalSingkat(b)}';
}