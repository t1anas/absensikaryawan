import 'package:cloud_firestore/cloud_firestore.dart';

import '../util/format.dart';
import 'galat_layanan.dart';
import 'layanan_absensi.dart';
import 'layanan_pengaturan.dart';
import 'layanan_pengajuan.dart';

class RingkasanGaji {
  const RingkasanGaji({
    required this.gajiPerJam,
    required this.jamStandarHarian,
    required this.pengaliLembur,
    required this.jamHadir,
    required this.jamPengajuan,
    required this.jamLembur,
    required this.hariHadir,
    required this.hariPengajuan,
    required this.hariAlpa,
    required this.hariDitolak,
    required this.hariMenunggu,
    required this.hariTanpaPulang,
  });

  final int gajiPerJam;
  final double jamStandarHarian;
  final num pengaliLembur;

  final double jamHadir; // jam kerja dari scan QR
  final double jamPengajuan; // jam dari pengajuan yang disetujui
  final double jamLembur; // jam lembur disetujui (sebelum dikali pengali)

  final int hariHadir;
  final int hariPengajuan;
  final int hariAlpa;
  final int hariDitolak;
  final int hariMenunggu;
  final int hariTanpaPulang;

  double get jamDibayar => jamHadir + jamPengajuan;
  num get upahReguler => jamDibayar * gajiPerJam;
  num get upahLembur => jamLembur * pengaliLembur * gajiPerJam;
  num get potongan => hariAlpa * jamStandarHarian * gajiPerJam;
  num get total => upahReguler + upahLembur;
}

class LayananGaji {
  static int? _menit(Object? nilai) {
    final p = '$nilai'.split(':');
    if (p.length != 2) return null;
    final j = int.tryParse(p[0]);
    final m = int.tryParse(p[1]);
    if (j == null || m == null) return null;
    return j * 60 + m;
  }

  /// Menghitung estimasi gaji satu bulan (per jam).
  ///
  /// Aturan:
  /// - Jam hadir  = selisih jam masuk–pulang, dibatasi jadwal kategori
  ///   (datang lebih awal / pulang lebih lambat tidak dibayar kecuali lembur).
  /// - Pengajuan disetujui (sakit/izin/cuti/dinas) = dibayar sebesar jam standar
  ///   per hari kerja.
  /// - Lembur disetujui = jam lembur x pengali x tarif per jam.
  /// - Hari kerja lampau tanpa absensi dan tanpa pengajuan disetujui = alpa
  ///   (tidak dibayar).
  static Future<RingkasanGaji> hitung({
    required String uid,
    required String idKategori,
    required DateTime bulan,
  }) async {
    try {
      final kategori = (await FirebaseFirestore.instance
          .collection('kategori_pekerjaan')
          .doc(idKategori)
          .get())
          .data();
      if (kategori == null) {
        throw const GalatLayanan(
          'Kategori pekerjaan Anda tidak ditemukan. Hubungi admin.',
        );
      }

      final jadwalMasuk = _menit(kategori['jam_masuk']);
      final jadwalPulang = _menit(kategori['jam_pulang']);
      if (jadwalMasuk == null ||
          jadwalPulang == null ||
          jadwalPulang <= jadwalMasuk) {
        throw const GalatLayanan('Jadwal kategori pekerjaan tidak valid.');
      }
      final tarif = (kategori['gaji_per_jam'] as num?)?.toInt() ?? 0;
      final jamStandar = (jadwalPulang - jadwalMasuk) / 60.0;

      final pengali = await LayananPengaturan.ambilPengaliLembur();
      final absensi = await LayananAbsensi.bulanSekali(uid, bulan);
      final pengajuan = await LayananPengajuan.semuaSekali(uid);

      final sekarang = DateTime.now();
      final hariIni = DateTime(sekarang.year, sekarang.month, sekarang.day);
      final akhirBulan = DateTime(bulan.year, bulan.month + 1, 0);
      final batas = hariIni.isBefore(akhirBulan) ? hariIni : akhirBulan;

      var jamHadir = 0.0;
      var jamPengajuan = 0.0;
      var jamLembur = 0.0;
      var hariHadir = 0;
      var hariPengajuan = 0;
      var hariAlpa = 0;
      var hariDitolak = 0;
      var hariMenunggu = 0;
      var hariTanpaPulang = 0;

      for (var hari = DateTime(bulan.year, bulan.month, 1);
      !hari.isAfter(batas);
      hari = DateTime(hari.year, hari.month, hari.day + 1)) {
        if (hari.weekday > DateTime.friday) continue;

        final a = absensi[kunciTanggal(hari)];
        final masuk = a?.masuk;
        final pulang = a?.pulang;

        if (masuk != null && pulang != null) {
          final mMasuk = masuk.hour * 60 + masuk.minute;
          final mPulang = pulang.hour * 60 + pulang.minute;
          final awal = mMasuk > jadwalMasuk ? mMasuk : jadwalMasuk;
          final akhir = mPulang < jadwalPulang ? mPulang : jadwalPulang;
          final menit = akhir - awal;
          if (menit > 0) jamHadir += menit / 60;
          hariHadir++;
          continue;
        }

        if (masuk != null) {
          // Sudah masuk tetapi belum pulang.
          if (hari != hariIni) hariTanpaPulang++;
          continue;
        }

        if (LayananPengajuan.menutupi(pengajuan, hari, 'disetujui') != null) {
          jamPengajuan += jamStandar;
          hariPengajuan++;
        } else if (hari == hariIni) {
          // Hari ini belum berakhir: belum dihitung alpa.
        } else if (LayananPengajuan.menutupi(pengajuan, hari, 'menunggu') !=
            null) {
          hariMenunggu++;
        } else {
          hariAlpa++;
          if (LayananPengajuan.menutupi(pengajuan, hari, 'ditolak') != null) {
            hariDitolak++;
          }
        }
      }

      for (final p in pengajuan) {
        if (p.data['jenis'] != 'lembur' || p.data['status'] != 'disetujui') {
          continue;
        }
        final tanggal = DateTime.tryParse('${p.data['tanggal_mulai']}');
        if (tanggal == null ||
            tanggal.year != bulan.year ||
            tanggal.month != bulan.month) {
          continue;
        }
        final mulai = _menit(p.data['jam_mulai']);
        final selesai = _menit(p.data['jam_selesai']);
        if (mulai == null || selesai == null || selesai <= mulai) continue;
        jamLembur += (selesai - mulai) / 60;
      }

      return RingkasanGaji(
        gajiPerJam: tarif,
        jamStandarHarian: jamStandar,
        pengaliLembur: pengali,
        jamHadir: jamHadir,
        jamPengajuan: jamPengajuan,
        jamLembur: jamLembur,
        hariHadir: hariHadir,
        hariPengajuan: hariPengajuan,
        hariAlpa: hariAlpa,
        hariDitolak: hariDitolak,
        hariMenunggu: hariMenunggu,
        hariTanpaPulang: hariTanpaPulang,
      );
    } on FirebaseException {
      throw const GalatLayanan(
        'Gagal memuat data gaji. Periksa koneksi internet Anda.',
      );
    }
  }
}