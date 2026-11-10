import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../util/format.dart';
import 'galat_layanan.dart';
import 'layanan_pengajuan.dart';

class StatusAbsensi {
  const StatusAbsensi({this.masuk, this.pulang, this.terlambat = false});

  final DateTime? masuk;
  final DateTime? pulang;
  final bool terlambat;
}

enum TahapAbsensi {
  bukanHariKerja,
  sedangCuti,
  belumMasuk,
  belumPulang,
  selesai,
}

class LayananAbsensi {
  static CollectionReference<Map<String, dynamic>> get _koleksi =>
      FirebaseFirestore.instance.collection('absensi');

  static StatusAbsensi _ubah(Map<String, dynamic>? data) {
    return StatusAbsensi(
      masuk: (data?['jam_masuk'] as Timestamp?)?.toDate(),
      pulang: (data?['jam_pulang'] as Timestamp?)?.toDate(),
      terlambat: data?['status_masuk'] == 'terlambat',
    );
  }

  /// Status absensi karyawan pada hari [sekarang].
  /// ID dokumen = `{uid}_{yyyy-MM-dd}`.
  static Stream<StatusAbsensi> hariIni(String uid, DateTime sekarang) {
    final idDokumen = '${uid}_${kunciTanggal(sekarang)}';
    return _koleksi.doc(idDokumen).snapshots().map((s) => _ubah(s.data()));
  }

  /// Menentukan tahap absensi hari ini (aturan: hanya Senin–Jumat).
  /// [cuti] true = ada pengajuan cuti/izin/sakit/dinas disetujui hari ini.
  /// Kalau sudah terlanjur absen masuk, alur normal tetap jalan supaya
  /// absen pulang tidak tersangkut.
  static TahapAbsensi tahap(
      DateTime sekarang,
      StatusAbsensi? status, {
        bool cuti = false,
      }) {
    if (sekarang.weekday > DateTime.friday) return TahapAbsensi.bukanHariKerja;
    if (status?.masuk == null) {
      return cuti ? TahapAbsensi.sedangCuti : TahapAbsensi.belumMasuk;
    }
    if (status?.pulang == null) return TahapAbsensi.belumPulang;
    return TahapAbsensi.selesai;
  }

  /// Absensi satu bulan (Senin-Jumat sampai hari ini), sekali ambil.
  static Future<Map<String, StatusAbsensi>> bulanSekali(
      String uid,
      DateTime bulan,
      ) {
    return rentang(
      uid,
      DateTime(bulan.year, bulan.month, 1),
      DateTime(bulan.year, bulan.month + 1, 0),
    );
  }

  /// Absensi dari tanggal [dari] sampai [sampai] (hanya Senin-Jumat dan
  /// tidak melewati hari ini), sekali ambil.
  ///
  /// Diambil per dokumen (`{uid}_{tanggal}`), sama seperti status hari ini di
  /// Beranda, sehingga tidak butuh izin "list" di Firestore Rules.
  /// Kunci peta = tanggal "yyyy-MM-dd".
  static Future<Map<String, StatusAbsensi>> rentang(
      String uid,
      DateTime dari,
      DateTime sampai,
      ) async {
    final n = DateTime.now();
    final hariIni = DateTime(n.year, n.month, n.day);
    final batas = hariIni.isBefore(sampai) ? hariIni : sampai;

    final kunci = <String>[];
    for (var d = DateTime(dari.year, dari.month, dari.day);
    !d.isAfter(batas);
    d = DateTime(d.year, d.month, d.day + 1)) {
      if (d.weekday <= DateTime.friday) kunci.add(kunciTanggal(d));
    }

    final hasil = await Future.wait([
      for (final k in kunci) _koleksi.doc('${uid}_$k').get(),
    ]);

    return {
      for (var i = 0; i < kunci.length; i++)
        if (hasil[i].exists) kunci[i]: _ubah(hasil[i].data()),
    };
  }

  /// Mencocokkan isi QR hasil scan dengan kode aktif buatan admin.
  ///
  /// Kode aktif disimpan admin di dokumen `pengaturan/qr_aktif`:
  ///   kode           (String)    isi QR yang sedang ditampilkan
  ///   tanggal        (String)    "yyyy-MM-dd", tanggal berlakunya
  ///   berlaku_sampai (Timestamp) batas waktu kode (opsional)
  /// Admin menimpa dokumen ini setiap kali QR diganti.
  ///
  /// Melempar [GalatLayanan] kalau QR salah, kedaluwarsa, atau belum dibuat.
  static Future<void> validasiQr(String? isi, DateTime sekarang) async {
    final hasilScan = isi?.trim() ?? '';
    if (hasilScan.isEmpty) {
      throw const GalatLayanan('QR Code tidak terbaca. Coba lagi.');
    }

    try {
      // Wajib ambil dari server (bukan cache) karena kode bisa berganti.
      final data = (await FirebaseFirestore.instance
          .collection('pengaturan')
          .doc('qr_aktif')
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 15)))
          .data();

      if (data == null) {
        throw const GalatLayanan('Admin belum menampilkan QR Code absensi.');
      }
      if (data['tanggal'] != kunciTanggal(sekarang)) {
        throw const GalatLayanan(
          'QR Code bukan untuk hari ini. Minta admin menampilkan QR terbaru.',
        );
      }
      final sampai = (data['berlaku_sampai'] as Timestamp?)?.toDate();
      if (sampai != null && sekarang.isAfter(sampai)) {
        throw const GalatLayanan(
          'QR Code sudah kedaluwarsa. Scan QR terbaru di layar admin.',
        );
      }
      if ('${data['kode']}'.trim() != hasilScan) {
        throw const GalatLayanan('QR Code tidak valid.');
      }
    } on TimeoutException {
      throw const GalatLayanan('Koneksi lambat. Periksa internet Anda.');
    } on FirebaseException {
      throw const GalatLayanan(
        'Tidak bisa memeriksa QR Code. Pastikan internet aktif.',
      );
    }
  }

  /// Mencatat absen masuk / pulang. Mengembalikan pesan sukses.
  /// Melempar [GalatLayanan] kalau gagal.
  static Future<String> catat({
    required String uid,
    required String idKategori,
    required TahapAbsensi tahap,
    required DateTime sekarang,
  }) async {
    if (uid.isEmpty) {
      throw const GalatLayanan('Sesi tidak ditemukan. Silakan masuk ulang.');
    }
    if (sekarang.weekday > DateTime.friday) {
      throw const GalatLayanan('Hari ini bukan hari kerja.');
    }

    try {
      final ref = _koleksi.doc('${uid}_${kunciTanggal(sekarang)}');
      final data = (await ref.get()).data();
      final jam = jamDariWaktu(sekarang);

      if (tahap == TahapAbsensi.sedangCuti) {
        throw const GalatLayanan(
          'Anda sedang cuti/izin yang disetujui. Absen tidak diperlukan.',
        );
      }

      if (tahap == TahapAbsensi.belumMasuk) {
        if (data?['jam_masuk'] != null) {
          throw const GalatLayanan('Anda sudah absen masuk hari ini.');
        }
        if (await LayananPengajuan.sedangCuti(uid, kunciTanggal(sekarang))) {
          throw const GalatLayanan(
            'Anda sedang cuti/izin yang disetujui. Absen tidak diperlukan.',
          );
        }

        final kategori = await FirebaseFirestore.instance
            .collection('kategori_pekerjaan')
            .doc(idKategori)
            .get();
        final batas = kategori.data()?['batas_terlambat'] as String?;
        var terlambat = false;
        if (batas != null) {
          final p = batas.split(':');
          final menitBatas = int.parse(p[0]) * 60 + int.parse(p[1]);
          terlambat = sekarang.hour * 60 + sekarang.minute > menitBatas;
        }

        await ref.set({
          'id_pengguna': uid,
          'tanggal': kunciTanggal(sekarang),
          'jam_masuk': Timestamp.fromDate(sekarang),
          'status_masuk': terlambat ? 'terlambat' : 'tepat_waktu',
        }, SetOptions(merge: true)).timeout(const Duration(seconds: 15));

        return terlambat
            ? 'Absen masuk tercatat pukul $jam (terlambat).'
            : 'Absen masuk tercatat pukul $jam.';
      }

      if (tahap == TahapAbsensi.belumPulang) {
        if (data?['jam_masuk'] == null) {
          throw const GalatLayanan('Anda belum absen masuk hari ini.');
        }
        if (data?['jam_pulang'] != null) {
          throw const GalatLayanan('Anda sudah absen pulang hari ini.');
        }

        await ref.update({
          'jam_pulang': Timestamp.fromDate(sekarang),
        }).timeout(const Duration(seconds: 15));

        return 'Absen pulang tercatat pukul $jam.';
      }

      throw const GalatLayanan('Absensi hari ini sudah lengkap.');
    } on TimeoutException {
      throw const GalatLayanan(
        'Koneksi lambat. Periksa internet Anda lalu cek status absensi.',
      );
    } on FirebaseException catch (e) {
      throw GalatLayanan('Gagal menyimpan absensi: ${e.message}');
    } on FormatException {
      throw const GalatLayanan('Format jam pada kategori pekerjaan tidak valid.');
    }
  }
}