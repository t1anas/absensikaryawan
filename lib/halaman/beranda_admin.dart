import 'package:flutter/material.dart';

import '../layanan/layanan_pengajuan.dart';
import '../layanan/layanan_sesi.dart';
import 'admin/kelola_karyawan.dart';
import 'admin/kelola_kategori.dart';
import 'admin/pengaturan_lembur.dart';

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
              const _TabSegera(judul: 'Validasi Pengajuan'),
              const _TabSegera(judul: 'Rekap Kehadiran'),
              const _TabSegera(judul: 'Estimasi Gaji'),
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

class _TabBeranda extends StatelessWidget {
  const _TabBeranda({
    required this.profil,
    required this.jumlahMenunggu,
    required this.bukaValidasi,
  });

  final Map<String, dynamic> profil;
  final int jumlahMenunggu;
  final VoidCallback bukaValidasi;

  @override
  Widget build(BuildContext context) {
    final menu = <_MenuItem>[
      _MenuItem(Icons.work, 'Kategori Pekerjaan', const KelolaKategori()),
      _MenuItem(Icons.more_time, 'Pengali Lembur', const PengaturanLembur()),
      _MenuItem(Icons.event_available, 'Reservasi QR', null),
      _MenuItem(Icons.qr_code_2, 'Tampilkan QR', null),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Beranda Admin'),
        actions: [
          IconButton(
            tooltip: 'Keluar',
            icon: const Icon(Icons.logout),
            onPressed: () => LayananSesi.keluar(),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.admin_panel_settings),
              ),
              title: Text('Halo, ${profil['nama']}'),
              subtitle: const Text('Administrator'),
            ),
          ),
          if (jumlahMenunggu > 0) ...[
            const SizedBox(height: 8),
            Card(
              color: const Color(0xFFFEF3C7),
              child: ListTile(
                leading: const Icon(
                  Icons.notifications_active,
                  color: Color(0xFF92400E),
                ),
                title: Text('$jumlahMenunggu pengajuan menunggu validasi'),
                subtitle: const Text('Ketuk untuk memeriksa'),
                trailing: const Icon(Icons.chevron_right),
                onTap: bukaValidasi,
              ),
            ),
          ],
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.15,
            children: [for (final m in menu) _KartuMenu(item: m)],
          ),
        ],
      ),
    );
  }
}

class _MenuItem {
  _MenuItem(this.ikon, this.judul, this.halaman);

  final IconData ikon;
  final String judul;
  final Widget? halaman;
}

class _KartuMenu extends StatelessWidget {
  const _KartuMenu({required this.item});

  final _MenuItem item;

  @override
  Widget build(BuildContext context) {
    final tersedia = item.halaman != null;
    return Card(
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
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                item.ikon,
                size: 36,
                color: tersedia
                    ? Theme.of(context).colorScheme.primary
                    : Colors.grey,
              ),
              const SizedBox(height: 8),
              Text(item.judul, textAlign: TextAlign.center),
              if (!tersedia)
                const Text(
                  'Segera',
                  style: TextStyle(fontSize: 12, color: Colors.grey),
                ),
            ],
          ),
        ),
      ),
    );
  }
}