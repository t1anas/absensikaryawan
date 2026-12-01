// lib/halaman/beranda_admin.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../layanan/dokumen.dart';
import '../layanan/layanan_kategori.dart';
import '../layanan/layanan_pengajuan.dart';
import '../layanan/layanan_pengguna.dart';
import '../util/format.dart';
import 'admin/halaman_gaji.dart'; // <-- BARU: tab Gaji
import 'admin/kelola_karyawan.dart';
import 'admin/kelola_kategori.dart';
import 'admin/pengaturan_lembur.dart';
import 'admin/profil_admin.dart';
import 'admin/reservasi_qr.dart';
import 'admin/tampilkan_qr.dart';
import 'admin/tab_validasi.dart';

class BerandaAdmin extends StatefulWidget {
  const BerandaAdmin({super.key, required this.profil});

  final Map<String, dynamic> profil;

  @override
  State<BerandaAdmin> createState() => _BerandaAdminState();
}

class _BerandaAdminState extends State<BerandaAdmin> {
  int _tab = 0;
  late final Stream<int> _menunggu;

  @override
  void initState() {
    super.initState();
    _menunggu = LayananPengajuan.jumlahMenunggu();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: _menunggu,
      builder: (context, snap) {
        final jumlah = snap.data ?? 0;

        return Scaffold(
          body: IndexedStack(
            index: _tab,
            children: [
              _TabBeranda(
                profil: widget.profil,
                jumlahMenunggu: jumlah,
                bukaValidasi: () => setState(() => _tab = 2),
              ),
              const KelolaKaryawan(),
              const TabValidasi(),
              const _TabSegera(judul: 'Rekap Kehadiran'),
              const KalkulasiGajiPage(), // <-- GANTI dari _TabSegera('Estimasi Gaji')
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (i) => setState(() => _tab = i),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Beranda',
              ),
              const NavigationDestination(
                icon: Icon(Icons.people_outline),
                selectedIcon: Icon(Icons.people),
                label: 'Karyawan',
              ),
              NavigationDestination(
                icon: Badge(
                  smallSize: 9,
                  isLabelVisible: jumlah > 0,
                  child: const Icon(Icons.verified_user_outlined),
                ),
                selectedIcon: Badge(
                  smallSize: 9,
                  isLabelVisible: jumlah > 0,
                  child: const Icon(Icons.verified_user),
                ),
                label: 'Validasi',
              ),
              const NavigationDestination(
                icon: Icon(Icons.bar_chart_outlined),
                selectedIcon: Icon(Icons.bar_chart),
                label: 'Rekap',
              ),
              const NavigationDestination(
                icon: Icon(Icons.account_balance_wallet_outlined),
                selectedIcon: Icon(Icons.account_balance_wallet),
                label: 'Gaji',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _TabSegera extends StatelessWidget {
  const _TabSegera({required this.judul});

  final String judul;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(judul)),
      body: const Center(
        child: Text(
          'Fitur ini menyusul.',
          style: TextStyle(color: Color(0xFF64748B)),
        ),
      ),
    );
  }
}

class _TabBeranda extends StatefulWidget {
  const _TabBeranda({
    required this.profil,
    required this.jumlahMenunggu,
    required this.bukaValidasi,
  });

  final Map<String, dynamic> profil;
  final int jumlahMenunggu;
  final VoidCallback bukaValidasi;

  @override
  State<_TabBeranda> createState() => _TabBerandaState();
}

class _TabBerandaState extends State<_TabBeranda> {
  static const _hijau = Color(0xFF0B5D52);
  static const _hijauMuda = Color(0xFFE3F4EE);
  static const _biru = Color(0xFF3B6FD4);
  static const _biruMuda = Color(0xFFE4ECFB);
  static const _latar = Color(0xFFF4F6FB);
  static const _teks = Color(0xFF1B1F2A);
  static const _teksPudar = Color(0xFF6B7280);

  late final Stream<List<Dokumen>> _pengguna =
  LayananPengguna.semuaUrutNama();
  late final Stream<List<Dokumen>> _kategori = LayananKategori.semua();
  // Catatan absensi hari ini (ID dokumen = {uid}_{yyyy-MM-dd}).
  late final Stream<QuerySnapshot<Map<String, dynamic>>> _absensi =
  FirebaseFirestore.instance
      .collection('absensi')
      .where('tanggal', isEqualTo: kunciTanggal(DateTime.now()))
      .snapshots();

  String _salam() {
    final jam = DateTime.now().hour;
    if (jam < 11) return 'Selamat pagi,';
    if (jam < 15) return 'Selamat siang,';
    if (jam < 18) return 'Selamat sore,';
    return 'Selamat malam,';
  }

  String _tanggal() {
    const hari = [
      'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu',
    ];
    const bulan = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final n = DateTime.now();
    return '${hari[n.weekday - 1]}, ${n.day} ${bulan[n.month - 1]} ${n.year}';
  }

  @override
  Widget build(BuildContext context) {
    final menu = <_MenuItem>[
      _MenuItem(
        Icons.work_outline,
        'Kategori Pekerjaan',
        'Jam kerja & gaji',
        _hijau,
        _hijauMuda,
        const KelolaKategori(),
      ),
      _MenuItem(
        Icons.more_time,
        'Pengali Lembur',
        'Tarif lembur',
        _biru,
        _biruMuda,
        const PengaturanLembur(),
      ),
      _MenuItem(
        Icons.event_available_outlined,
        'Reservasi QR',
        'Jadwalkan H-1',
        _hijau,
        _hijauMuda,
        const ReservasiQr(),
      ),
      _MenuItem(
        Icons.qr_code_2,
        'Tampilkan QR',
        'QR hari ini',
        _biru,
        _biruMuda,
        const TampilkanQr(),
      ),
    ];

    return Scaffold(
      backgroundColor: _latar,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            _header(),
            const SizedBox(height: 14),
            _banner(),
            const SizedBox(height: 12),
            _absensiHariIni(),
            if (widget.jumlahMenunggu > 0) ...[
              const SizedBox(height: 10),
              _tilePengajuan(),
            ],
            const SizedBox(height: 18),
            const Text(
              'Menu cepat',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: _teks,
              ),
            ),
            const SizedBox(height: 10),
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 132,
              ),
              children: [for (final m in menu) _KartuMenu(item: m)],
            ),
          ],
        ),
      ),
    );
  }

  // ======================= Komponen =======================

  Widget _header() {
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'PORTAL ADMIN',
                style: TextStyle(
                  fontSize: 11,
                  letterSpacing: 1,
                  color: _teksPudar,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 2),
              Text(
                'Beranda',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: _teks,
                ),
              ),
            ],
          ),
        ),
        Tooltip(
          message: 'Profil',
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ProfilAdmin(profil: widget.profil),
              ),
            ),
            child: Container(
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: _hijau, width: 2),
              ),
              child: CircleAvatar(
                radius: 18,
                backgroundColor: _hijauMuda,
                child: Text(
                  '${widget.profil['nama'] ?? ''}'.trim().isEmpty
                      ? '?'
                      : '${widget.profil['nama']}'.trim()[0].toUpperCase(),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    color: _hijau,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _banner() {
    final nama = '${widget.profil['nama'] ?? ''}'.trim();
    final inisial = nama.isEmpty ? '?' : nama[0].toUpperCase();

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF0B5D52), Color(0xFF13806F)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              right: -26,
              top: -26,
              child: Container(
                width: 120,
                height: 120,
                decoration: const BoxDecoration(
                  color: Color(0x14FFFFFF),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              right: 36,
              bottom: -40,
              child: Container(
                width: 90,
                height: 90,
                decoration: const BoxDecoration(
                  color: Color(0x0FFFFFFF),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: _hijauMuda,
                    child: Text(
                      inisial,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: _hijau,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _salam(),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFBFE3DA),
                          ),
                        ),
                        Text(
                          nama.isEmpty ? 'Admin' : nama,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0x2EFFFFFF),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Text(
                                'Administrator',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            Text(
                              _tanggal(),
                              style: const TextStyle(
                                fontSize: 11,
                                color: Color(0xFFBFE3DA),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tilePengajuan() {
    return Material(
      color: const Color(0xFFFFF4E5),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: widget.bukaValidasi,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              const Icon(
                Icons.notifications_active_outlined,
                color: Color(0xFFB45309),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${widget.jumlahMenunggu} pengajuan menunggu validasi',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF92400E),
                      ),
                    ),
                    const Text(
                      'Ketuk untuk memeriksa',
                      style: TextStyle(fontSize: 11.5, color: Color(0xFFB45309)),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right, color: Color(0xFFB45309)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _absensiHariIni() {
    final hariKerja = DateTime.now().weekday <= DateTime.friday;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
      ),
      child: StreamBuilder<List<Dokumen>>(
        stream: _kategori,
        builder: (context, snapKategori) {
          final namaKategori = <String, String>{
            for (final d in snapKategori.data ?? const <Dokumen>[])
              d.id: '${d.data['nama'] ?? d.id}',
          };

          return StreamBuilder<List<Dokumen>>(
            stream: _pengguna,
            builder: (context, snapPengguna) {
              // Hanya karyawan aktif yang diwajibkan absen.
              final karyawan = <String, Map<String, dynamic>>{
                for (final d in snapPengguna.data ?? const <Dokumen>[])
                  if (d.data['aktif'] == true &&
                      '${d.data['peran']}' == 'karyawan')
                    d.id: d.data,
              };

              return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _absensi,
                builder: (context, snapAbsensi) {
                  final docs = snapAbsensi.data?.docs ??
                      <QueryDocumentSnapshot<Map<String, dynamic>>>[];
                  final catatan = <Map<String, dynamic>>[
                    for (final d in docs)
                      if (karyawan.containsKey(d.data()['id_pengguna']) &&
                          d.data()['jam_masuk'] is Timestamp)
                        d.data(),
                  ]..sort(
                        (a, b) => (b['jam_masuk'] as Timestamp)
                        .compareTo(a['jam_masuk'] as Timestamp),
                  );

                  final sudah = {for (final c in catatan) c['id_pengguna']};
                  final belum = <Map<String, dynamic>>[
                    for (final e in karyawan.entries)
                      if (!sudah.contains(e.key)) e.value,
                  ]..sort(
                        (a, b) => '${a['nama']}'.compareTo('${b['nama']}'),
                  );

                  final hadir = catatan.length;
                  final total = karyawan.length;
                  final persen =
                  total == 0 ? 0 : (hadir * 100 / total).round();

                  final teksBawah = !hariKerja
                      ? 'Hari ini bukan hari kerja'
                      : total == 0
                      ? 'Belum ada karyawan aktif'
                      : belum.isEmpty
                      ? 'Semua karyawan sudah presensi'
                      : '${belum.length} karyawan belum presensi';
                  final titik = (hariKerja && total > 0)
                      ? (belum.isEmpty
                      ? const Color(0xFF22C55E)
                      : const Color(0xFFDC2626))
                      : const Color(0xFF9CA3AF);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 46,
                            height: 46,
                            decoration: BoxDecoration(
                              color: _hijauMuda,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(
                              Icons.how_to_reg_outlined,
                              color: _hijau,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'KEHADIRAN MASUK',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    letterSpacing: 0.8,
                                    fontWeight: FontWeight.w600,
                                    color: _teksPudar,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '$hadir',
                                        style: const TextStyle(
                                          fontSize: 20,
                                          fontWeight: FontWeight.w800,
                                          color: _teks,
                                        ),
                                      ),
                                      TextSpan(
                                        text: ' / $total karyawan',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: _teksPudar,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '$persen%',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: _hijau,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: LinearProgressIndicator(
                          value: total == 0 ? 0 : (hadir / total).clamp(0, 1),
                          minHeight: 9,
                          backgroundColor: const Color(0xFFE3E9F7),
                          valueColor: const AlwaysStoppedAnimation(_hijau),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: titik,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              teksBawah,
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: _teks,
                              ),
                            ),
                          ),
                          if (hariKerja && total > 0)
                            InkWell(
                              borderRadius: BorderRadius.circular(8),
                              onTap: () => _detail(
                                catatan,
                                karyawan,
                                belum,
                                namaKategori,
                              ),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 4,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'Detail',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w700,
                                        color: _hijau,
                                      ),
                                    ),
                                    Icon(
                                      Icons.chevron_right,
                                      size: 16,
                                      color: _hijau,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      ),
    );
  }

  Widget _kosong(String teks) {
    return Center(
      child: Text(
        teks,
        style: const TextStyle(fontSize: 13, color: _teksPudar),
      ),
    );
  }

  void _detail(
      List<Map<String, dynamic>> catatan,
      Map<String, Map<String, dynamic>> karyawan,
      List<Map<String, dynamic>> belum,
      Map<String, String> namaKategori,
      ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.75,
        child: DefaultTabController(
          length: 2,
          child: Column(
            children: [
              TabBar(
                labelColor: _hijau,
                unselectedLabelColor: _teksPudar,
                indicatorColor: _hijau,
                tabs: [
                  Tab(text: 'Sudah absen (${catatan.length})'),
                  Tab(text: 'Belum presensi (${belum.length})'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    catatan.isEmpty
                        ? _kosong('Belum ada yang absen.')
                        : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: catatan.length,
                      separatorBuilder: (_, __) => const Divider(
                        height: 1,
                        color: Color(0xFFEDEFF5),
                      ),
                      itemBuilder: (_, i) => _barisAbsen(
                        catatan[i],
                        karyawan['${catatan[i]['id_pengguna']}'] ??
                            const <String, dynamic>{},
                        namaKategori,
                      ),
                    ),
                    belum.isEmpty
                        ? _kosong('Semua karyawan sudah presensi.')
                        : ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: belum.length,
                      separatorBuilder: (_, __) => const Divider(
                        height: 1,
                        color: Color(0xFFEDEFF5),
                      ),
                      itemBuilder: (_, i) =>
                          _barisBelum(belum[i], namaKategori),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _barisBelum(
      Map<String, dynamic> pengguna,
      Map<String, String> namaKategori,
      ) {
    final nama = '${pengguna['nama'] ?? '-'}';
    final kategori = namaKategori['${pengguna['id_kategori']}'] ??
        '${pengguna['id_kategori'] ?? ''}';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: const Color(0xFFEEF0F4),
            child: Text(
              nama.isEmpty ? '?' : nama[0].toUpperCase(),
              style: const TextStyle(
                color: _teksPudar,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _teks,
                  ),
                ),
                if (kategori.isNotEmpty)
                  Text(
                    kategori,
                    style: const TextStyle(fontSize: 11.5, color: _teksPudar),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFFDECEC),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'Belum absen',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: Color(0xFFB91C1C),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _barisAbsen(
      Map<String, dynamic> catatan,
      Map<String, dynamic> pengguna,
      Map<String, String> namaKategori,
      ) {
    final nama = '${pengguna['nama'] ?? '-'}';
    final kategori = namaKategori['${pengguna['id_kategori']}'] ??
        '${pengguna['id_kategori'] ?? ''}';
    final masuk = (catatan['jam_masuk'] as Timestamp).toDate();
    final pulang = (catatan['jam_pulang'] as Timestamp?)?.toDate();
    final terlambat = catatan['status_masuk'] == 'terlambat';

    final keterangan = [
      if (kategori.isNotEmpty) kategori,
      if (pulang != null) 'pulang ${jamDariWaktu(pulang)}',
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: _hijauMuda,
            child: Text(
              nama.isEmpty ? '?' : nama[0].toUpperCase(),
              style: const TextStyle(
                color: _hijau,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  nama,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _teks,
                  ),
                ),
                if (keterangan.isNotEmpty)
                  Text(
                    keterangan,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, color: _teksPudar),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                jamDariWaktu(masuk),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: _teks,
                ),
              ),
              const SizedBox(height: 2),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: terlambat ? const Color(0xFFFFF4E5) : _hijauMuda,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  terlambat ? 'Terlambat' : 'Tepat waktu',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: terlambat ? const Color(0xFFB45309) : _hijau,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MenuItem {
  _MenuItem(
      this.ikon,
      this.judul,
      this.keterangan,
      this.warna,
      this.latar,
      this.halaman,
      );

  final IconData ikon;
  final String judul;
  final String keterangan;
  final Color warna;
  final Color latar;
  final Widget? halaman;
}

class _KartuMenu extends StatelessWidget {
  const _KartuMenu({required this.item});

  final _MenuItem item;

  @override
  Widget build(BuildContext context) {
    final tersedia = item.halaman != null;

    return Opacity(
      opacity: tersedia ? 1 : 0.6,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            if (tersedia) {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => item.halaman!),
              );
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Fitur ini menyusul.')),
              );
            }
          },
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: item.latar,
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(item.ikon, size: 20, color: item.warna),
                    ),
                    if (!tersedia)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFEEF0F4),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text(
                          'Segera',
                          style: TextStyle(
                            fontSize: 10,
                            color: Color(0xFF6B7280),
                          ),
                        ),
                      ),
                  ],
                ),
                const Spacer(),
                Text(
                  item.judul,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1B1F2A),
                  ),
                ),
                if (item.keterangan.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.keterangan,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}