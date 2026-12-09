
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class HalamanSplash extends StatefulWidget {
  const HalamanSplash({
    super.key,
    required this.tujuan,
    this.durasi = const Duration(seconds: 5),
  });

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

  // WARNA TEMA FOREST GREEN
  static const Color _hijauGelap = Color(0xFF09271E);
  static const Color _hijauTengah = Color(0xFF0D382A);
  static const Color _hijauTerang = Color(0xFF1B6248);
  static const Color _emas = Color(0xFFD8B56D);
  static const Color _putih = Color(0xFFF7F6F0);
  static const Color _teksRedup = Color(0xFFC2D2C9);

  @override
  void initState() {
    super.initState();

    _c = AnimationController(
      vsync: this,
      duration: widget.durasi,
    );

    _muncul = CurvedAnimation(
      parent: _c,
      curve: const Interval(
        0.0,
        0.18,
        curve: Curves.easeOut,
      ),
    );

    _progres = CurvedAnimation(
      parent: _c,
      curve: Curves.easeInOut,
    );

    _c.addStatusListener((s) {
      if (s == AnimationStatus.completed) {
        _lanjut();
      }
    });

    _c.forward();
  }

  // PINDAH KE HALAMAN TUJUAN
  void _lanjut() {
    if (!mounted) return;

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration:
        const Duration(milliseconds: 650),
        pageBuilder: (
            context,
            animation,
            secondaryAnimation,
            ) =>
        widget.tujuan,
        transitionsBuilder: (
            context,
            animation,
            secondaryAnimation,
            child,
            ) {
          return FadeTransition(
            opacity: animation,
            child: child,
          );
        },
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
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: _hijauGelap,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: _hijauGelap,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final w = constraints.maxWidth;

            final double logoSize =
            (w * 0.58).clamp(170.0, 270.0).toDouble();

            final double titleSize =
            (w * 0.075).clamp(25.0, 34.0).toDouble();

            return Stack(
              children: [
                // BACKGROUND GRADASI HIJAU
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Color(0xFF09271E),
                          Color(0xFF0D382A),
                          Color(0xFF071E17),
                        ],
                        stops: [0.0, 0.55, 1.0],
                      ),
                    ),
                  ),
                ),

                // ORNAMEN BACKGROUND
                const Positioned.fill(
                  child: IgnorePointer(
                    child: CustomPaint(
                      painter: _LatarPremiumPainter(),
                    ),
                  ),
                ),

                // KONTEN SPLASH SCREEN
                Positioned.fill(
                  child: SafeArea(
                    child: FadeTransition(
                      opacity: _muncul,
                      child: Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 28,
                            vertical: 24,
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(
                              maxWidth: 440,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // LOGO ABSENSI
                                Container(
                                  width: logoSize,
                                  height: logoSize,
                                  decoration: BoxDecoration(
                                    borderRadius:
                                    BorderRadius.circular(28),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black
                                            .withOpacity(0.22),
                                        blurRadius: 34,
                                        offset: const Offset(0, 16),
                                      ),
                                    ],
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Image.asset(
                                    'assets/images/logo_absensi.jpeg',
                                    fit: BoxFit.contain,
                                    errorBuilder: (
                                        context,
                                        error,
                                        stackTrace,
                                        ) {
                                      return const Icon(
                                        Icons.image_not_supported,
                                        color: _teksRedup,
                                        size: 42,
                                      );
                                    },
                                  ),
                                ),

                                const SizedBox(height: 30),

                                // JUDUL APLIKASI
                                Text(
                                  'Absensi Karyawan',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: titleSize,
                                    height: 1.12,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.3,
                                    color: _putih,
                                  ),
                                ),

                                const SizedBox(height: 12),

                                // SUBJUDUL
                                const Text(
                                  'Sistem Informasi Presensi Karyawan',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    height: 1.5,
                                    fontWeight: FontWeight.w400,
                                    letterSpacing: 0.35,
                                    color: _teksRedup,
                                  ),
                                ),

                                const SizedBox(height: 38),

                                // LOADING BAR ANIMASI
                                AnimatedBuilder(
                                  animation: _progres,
                                  builder: (context, child) {
                                    return Container(
                                      width: 210,
                                      height: 5,
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withOpacity(0.16),
                                        borderRadius:
                                        BorderRadius.circular(10),
                                      ),
                                      alignment:
                                      Alignment.centerLeft,
                                      child: FractionallySizedBox(
                                        widthFactor: _progres.value,
                                        child: DecoratedBox(
                                          decoration: BoxDecoration(
                                            gradient:
                                            const LinearGradient(
                                              colors: [
                                                _hijauTerang,
                                                _emas,
                                              ],
                                            ),
                                            borderRadius:
                                            BorderRadius.circular(10),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),

                                const SizedBox(height: 34),

                                // SELAMAT DATANG
                                const Text(
                                  'Selamat Datang!',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: _emas,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.5,
                                  ),
                                ),

                                const SizedBox(height: 12),

                                // DESKRIPSI
                                const Text(
                                  'Kelola kehadiran dengan\n'
                                      'mudah, cepat, dan praktis.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: _teksRedup,
                                    fontSize: 14,
                                    height: 1.6,
                                    letterSpacing: 0.15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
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

// ==========================================
// BACKGROUND ORNAMEN PREMIUM
// ==========================================

class _LatarPremiumPainter extends CustomPainter {
  const _LatarPremiumPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 400;

    canvas.save();
    canvas.scale(scale, scale);

    final h = size.height / scale;

    // LINGKARAN AKSEN GOLD
    final ringGold = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = const Color(0x33D8B56D);

    // LINGKARAN AKSEN EMERALD
    final ringGreen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = const Color(0x332B8B65);

    canvas.drawCircle(
      Offset(400, h * 0.12),
      118,
      ringGold,
    );

    canvas.drawCircle(
      Offset(400, h * 0.12),
      145,
      ringGreen,
    );

    canvas.drawCircle(
      Offset(0, h * 0.88),
      150,
      ringGreen,
    );

    canvas.drawCircle(
      Offset(0, h * 0.88),
      178,
      ringGold,
    );

    // EFEK CAHAYA LEMBUT
    final glow = Paint()
      ..shader = const RadialGradient(
        colors: [
          Color(0x241B6248),
          Color(0x000D382A),
        ],
      ).createShader(
        Rect.fromCircle(
          center: Offset(200, h * 0.48),
          radius: 230,
        ),
      );

    canvas.drawRect(
      Rect.fromLTWH(0, 0, 400, h),
      glow,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(
      covariant CustomPainter oldDelegate,
      ) => false;
}
