import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Splash screen: tampil [durasi] (default 5 detik) lalu pindah ke [tujuan]
/// dengan efek fade. Bar loading bergerak dari kosong sampai penuh.
class HalamanSplash extends StatefulWidget {
  const HalamanSplash({
    super.key,
    required this.tujuan,
    this.durasi = const Duration(seconds: 5),
  });

  /// Halaman yang ditampilkan setelah splash (misalnya halaman login / gerbang).
  final Widget tujuan;
  final Duration durasi;

  @override
  State<HalamanSplash> createState() => _HalamanSplashState();
}

class _HalamanSplashState extends State<HalamanSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c;
  late final Animation<double> _muncul;
  late final Animation<double> _progres;

  static const Color _teksGelap = Color(0xFF0B4556);
  static const Color _teksRedup = Color(0xFF64748B);
  static const Color _teal = Color(0xFF1E8A87);
  static const Color _trek = Color(0xFFC9E8E6);

  @override
  void initState() {
    super.initState();
    _c = AnimationController(vsync: this, duration: widget.durasi);
    _muncul = CurvedAnimation(
      parent: _c,
      curve: const Interval(0.0, 0.12, curve: Curves.easeOut),
    );
    _progres = CurvedAnimation(parent: _c, curve: Curves.easeInOut);
    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) _lanjut();
    });
    _c.forward();
  }

  void _lanjut() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (context, animation, secondaryAnimation) => widget.tujuan,
        transitionsBuilder: (context, anim, secondaryAnimation, child) =>
            FadeTransition(opacity: anim, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth;
            final h = box.maxHeight;

            return Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _LatarPainter()),
                ),
                Positioned.fill(
                  child: FadeTransition(
                    opacity: _muncul,
                    child: Padding(
                      padding: EdgeInsets.only(top: h * 542 / 1870),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Logo
                          SizedBox(
                            width: w * 238 / 841,
                            height: w * 300 / 841,
                            child: CustomPaint(painter: _LogoPainter()),
                          ),
                          SizedBox(height: h * 66 / 1870),
                          Text(
                            'Absensi Karyawan',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: w * 0.078,
                              height: 1.1,
                              fontWeight: FontWeight.w800,
                              color: _teksGelap,
                            ),
                          ),
                          SizedBox(height: h * 20 / 1870),
                          Text(
                            'Sistem Informasi Presensi Karyawan',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: w * 0.041,
                              height: 1.2,
                              fontWeight: FontWeight.w400,
                              color: _teksRedup,
                            ),
                          ),
                          SizedBox(height: h * 60 / 1870),
                          // Bar loading bergerak
                          AnimatedBuilder(
                            animation: _progres,
                            builder: (context, _) {
                              final lebar = w * 225 / 841;
                              final tinggi = w * 14 / 841;
                              return Container(
                                width: lebar,
                                height: tinggi,
                                decoration: BoxDecoration(
                                  color: _trek,
                                  borderRadius: BorderRadius.circular(tinggi),
                                ),
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  width: lebar * _progres.value,
                                  height: tinggi,
                                  decoration: BoxDecoration(
                                    color: _teal,
                                    borderRadius:
                                    BorderRadius.circular(tinggi),
                                  ),
                                ),
                              );
                            },
                          ),
                          SizedBox(height: h * 84 / 1870),
                          Text(
                            'Selamat Datang!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: w * 0.052,
                              height: 1.1,
                              fontWeight: FontWeight.w800,
                              color: _teksGelap,
                            ),
                          ),
                          SizedBox(height: h * 24 / 1870),
                          Text(
                            'Kelola kehadiran dengan\nmudah, cepat, dan praktis.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: w * 0.038,
                              height: 1.35,
                              fontWeight: FontWeight.w400,
                              color: _teksRedup,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// Latar belakang: blob, ring, garis lengkung, dan titik-titik.
/// Digambar pada kanvas acuan 841 x 1870 lalu diskalakan ke ukuran layar.
class _LatarPainter extends CustomPainter {
  static const Color _teal = Color(0xFF1E8A87);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 841, size.height / 1870);

    final isi = Paint()..style = PaintingStyle.fill;

    // ---- Kiri atas: blob + garis ----
    isi.color = const Color(0xFFD4EDED);
    final blobKiriAtas = Path()
      ..moveTo(0, 0)
      ..lineTo(275, 0)
      ..cubicTo(282, 70, 250, 110, 220, 160)
      ..cubicTo(190, 215, 170, 270, 140, 330)
      ..cubicTo(110, 385, 55, 415, 0, 412)
      ..close();
    canvas.drawPath(blobKiriAtas, isi);

    final garis = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..color = _teal;
    final garisKiriAtas = Path()
      ..moveTo(348, 0)
      ..cubicTo(345, 90, 250, 170, 150, 210)
      ..cubicTo(70, 240, 15, 285, 0, 318);
    canvas.drawPath(garisKiriAtas, garis);

    // ---- Kanan atas: ring ----
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 60
      ..color = const Color(0xFFEFF7F8);
    canvas.drawCircle(const Offset(843, 62), 148, ring);

    // ---- Titik-titik ----
    _titik(canvas, 688, 253, 3, 3, 39, 37);
    _titik(canvas, 38, 1613, 4, 3, 37, 36);

    // ---- Kiri bawah: lingkaran sangat tipis ----
    isi.color = const Color(0xFFF1F7F8);
    canvas.drawCircle(const Offset(150, 1905), 165, isi);

    // ---- Kanan bawah: blob muda + blob tua + garis ----
    isi.color = const Color(0xFFDCEEEE);
    final blobMuda = Path()
      ..moveTo(310, 1870)
      ..cubicTo(420, 1790, 560, 1770, 640, 1720)
      ..cubicTo(710, 1675, 770, 1590, 841, 1548)
      ..lineTo(841, 1870)
      ..close();
    canvas.drawPath(blobMuda, isi);

    isi.color = _teal;
    final blobTua = Path()
      ..moveTo(400, 1870)
      ..cubicTo(500, 1862, 640, 1812, 702, 1730)
      ..cubicTo(742, 1672, 790, 1562, 841, 1545)
      ..lineTo(841, 1870)
      ..close();
    canvas.drawPath(blobTua, isi);

    final garisKananBawah = Path()
      ..moveTo(841, 1455)
      ..cubicTo(720, 1480, 650, 1560, 625, 1650)
      ..cubicTo(610, 1700, 600, 1740, 585, 1775);
    canvas.drawPath(garisKananBawah, garis);

    canvas.restore();
  }

  void _titik(Canvas canvas, double x0, double y0, int kolom, int baris,
      double jarakX, double jarakY) {
    final p = Paint()..color = const Color(0xFFBFE5E2);
    for (var r = 0; r < baris; r++) {
      for (var c = 0; c < kolom; c++) {
        canvas.drawCircle(Offset(x0 + c * jarakX, y0 + r * jarakY), 6, p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Logo (bentuk panah biru) digambar manual supaya tidak perlu file gambar.
/// Koordinat acuan 238 x 300.
class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 238, size.height / 300);
    // Geser agar titik (295, 542) pada acuan menjadi (0, 0).
    canvas.translate(-295, -542);

    Path poli(List<Offset> t) {
      final p = Path()..moveTo(t.first.dx, t.first.dy);
      for (final o in t.skip(1)) {
        p.lineTo(o.dx, o.dy);
      }
      return p..close();
    }

    final cat = Paint()..style = PaintingStyle.fill;

    // Lengan atas (biru muda)
    cat.color = const Color(0xFF54C5F8);
    canvas.drawPath(
      poli(const [
        Offset(443, 542),
        Offset(533, 542),
        Offset(342, 737),
        Offset(295, 690),
      ]),
      cat,
    );

    // Lengan bawah bagian muda
    canvas.drawPath(
      poli(const [
        Offset(443, 676),
        Offset(533, 676),
        Offset(455, 755),
        Offset(413, 706),
      ]),
      cat,
    );

    // Bagian tengah (biru sedang)
    cat.color = const Color(0xFF29B6F6);
    canvas.drawPath(
      poli(const [
        Offset(361, 757),
        Offset(413, 706),
        Offset(455, 755),
        Offset(408, 805),
      ]),
      cat,
    );

    // Bagian bawah (biru tua)
    cat.color = const Color(0xFF0D51A4);
    canvas.drawPath(
      poli(const [
        Offset(455, 757),
        Offset(533, 842),
        Offset(443, 842),
        Offset(408, 805),
      ]),
      cat,
    );

    // Lipatan gelap kecil
    cat.color = const Color(0xFF0A3D8F);
    canvas.drawPath(
      poli(const [
        Offset(408, 805),
        Offset(455, 757),
        Offset(455, 805),
      ]),
      cat,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}