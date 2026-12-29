import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config/api_config.dart';
import '../services/news_notification_service.dart';
import '../services/wp_api.dart';
import '../theme.dart';
import 'home_screen.dart';

/// Splash screen beranimasi: logo LDII, judul "LDII JAMBI", dan sapaan.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _introController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  late final AnimationController _loopController = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  );

  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _warmUp();
    unawaited(NewsNotificationService.instance.requestPermissionIfNeeded());
    _startSequence();
  }

  @override
  void dispose() {
    _introController.dispose();
    _loopController.dispose();
    super.dispose();
  }

  /// Panaskan cache agar Beranda langsung tampil; kegagalan diabaikan.
  void _warmUp() {
    WpApi.instance.fetchPages().ignore();
    WpApi.instance.fetchPosts(page: 1).ignore();
  }

  Future<void> _startSequence() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    if (!mounted) return;
    _loopController.repeat();
    await _introController.forward();
    if (!mounted) return;
    await Future<void>.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;
    _goHome();
  }

  void _goHome() {
    if (_navigated) return;
    _navigated = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 550),
        pageBuilder: (context, animation, secondaryAnimation) =>
            const HomeScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(opacity: curved, child: child);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF0A3B1D),
        body: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF0A3B1D),
                    AppColors.primary,
                    Color(0xFF0D5529),
                  ],
                  stops: [0.0, 0.55, 1.0],
                ),
              ),
            ),
            const CustomPaint(painter: _PatternPainter()),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: Alignment(0, -0.32),
                  radius: 0.9,
                  colors: [Color(0x664FBF74), Colors.transparent],
                ),
              ),
            ),
            AnimatedBuilder(
              animation: _loopController,
              builder: (context, _) => CustomPaint(
                painter: _ParticlesPainter(_loopController.value),
              ),
            ),
            SafeArea(
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  _buildLogo(),
                  const SizedBox(height: 6),
                  _StaggeredTitle(controller: _introController),
                  const SizedBox(height: 16),
                  _buildAccentLine(),
                  const SizedBox(height: 16),
                  _Reveal(
                    controller: _introController,
                    start: 0.62,
                    end: 0.92,
                    child: Text(
                      ApiConfig.siteTagline,
                      style: TextStyle(
                        fontFamily: 'Poppins',
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                        letterSpacing: 0.7,
                        color: Colors.white.withValues(alpha: 0.88),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  _Reveal(
                    controller: _introController,
                    start: 0.72,
                    end: 0.98,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.2),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.location_on_rounded,
                            size: 14,
                            color: Color(0xFFE8C76B),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            'DPW LDII Provinsi Jambi',
                            style: TextStyle(
                              fontFamily: 'Poppins',
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: Colors.white.withValues(alpha: 0.94),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(flex: 4),
                  _Reveal(
                    controller: _introController,
                    start: 0.78,
                    end: 1.0,
                    offsetY: 8,
                    child: Column(
                      children: [
                        _LoadingDots(animation: _loopController),
                        const SizedBox(height: 10),
                        Text(
                          'Menyiapkan informasi terbaru…',
                          style: TextStyle(
                            fontFamily: 'Poppins',
                            fontSize: 10.5,
                            color: Colors.white.withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogo() {
    return AnimatedBuilder(
      animation: Listenable.merge([_introController, _loopController]),
      builder: (context, child) {
        final raw = ((_introController.value - 0.04) / 0.42)
            .clamp(0.0, 1.0)
            .toDouble();
        final opacity = Curves.easeOut.transform(
          (raw / 0.6).clamp(0.0, 1.0).toDouble(),
        );
        final scale = 0.65 + 0.35 * Curves.easeOutBack.transform(raw);
        final angle = -0.08 * (1 - Curves.easeOutCubic.transform(raw));
        final floatOffset = 7 * math.sin(_loopController.value * 2 * math.pi);

        return Opacity(
          opacity: opacity,
          child: Transform.translate(
            offset: Offset(0, 16 * (1 - raw) + floatOffset),
            child: Transform.scale(
              scale: scale,
              child: Transform.rotate(
                angle: angle,
                child: SizedBox(
                  width: 268,
                  height: 268,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CustomPaint(
                        size: const Size(268, 268),
                        painter: _RipplePainter(_loopController.value),
                      ),
                      child!,
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
      child: const _LogoBadge(),
    );
  }

  Widget _buildAccentLine() {
    return AnimatedBuilder(
      animation: _introController,
      builder: (context, _) {
        final raw = ((_introController.value - 0.5) / 0.3)
            .clamp(0.0, 1.0)
            .toDouble();
        final t = Curves.easeOutCubic.transform(raw);
        return Container(
          width: 92 * t,
          height: 3,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            gradient: LinearGradient(
              colors: [
                const Color(0xFFE8C76B).withValues(alpha: 0),
                const Color(0xFFE8C76B),
                const Color(0xFFE8C76B).withValues(alpha: 0),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _LogoBadge extends StatelessWidget {
  const _LogoBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 112,
      height: 112,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.26),
            Colors.white.withValues(alpha: 0.08),
          ],
        ),
        borderRadius: BorderRadius.circular(34),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.35),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
          BoxShadow(
            color: const Color(0xFF6FD08F).withValues(alpha: 0.25),
            blurRadius: 40,
            spreadRadius: 4,
          ),
        ],
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          const Icon(Icons.mosque_rounded, color: Colors.white, size: 58),
          Positioned(
            right: 17,
            top: 17,
            child: Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: const Color(0xFFE8C76B),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFE8C76B).withValues(alpha: 0.8),
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Judul "LDII JAMBI" dengan animasi huruf muncul berurutan.
class _StaggeredTitle extends StatelessWidget {
  const _StaggeredTitle({required this.controller});

  final Animation<double> controller;

  static const String text = 'LDII JAMBI';

  @override
  Widget build(BuildContext context) {
    final letters = <Widget>[];
    var letterIndex = 0;
    for (var i = 0; i < text.length; i++) {
      final char = text[i];
      if (char == ' ') {
        letters.add(const SizedBox(width: 14));
        continue;
      }
      final start = 0.34 + letterIndex * 0.032;
      final end = (start + 0.26).clamp(0.0, 1.0).toDouble();
      letters.add(
        AnimatedBuilder(
          animation: controller,
          builder: (context, child) {
            final raw = ((controller.value - start) / (end - start))
                .clamp(0.0, 1.0)
                .toDouble();
            final t = Curves.easeOutCubic.transform(raw);
            return Opacity(
              opacity: t,
              child: Transform.translate(
                offset: Offset(0, 20 * (1 - t)),
                child: child,
              ),
            );
          },
          child: Text(
            char,
            style: const TextStyle(
              fontFamily: 'Poppins',
              fontSize: 34,
              fontWeight: FontWeight.w700,
              color: Colors.white,
              letterSpacing: 2.5,
              height: 1.1,
              shadows: [
                Shadow(
                  color: Color(0x33000000),
                  blurRadius: 14,
                  offset: Offset(0, 5),
                ),
              ],
            ),
          ),
        ),
      );
      letterIndex++;
    }

    return Semantics(
      label: text,
      child: ExcludeSemantics(
        child: Row(mainAxisSize: MainAxisSize.min, children: letters),
      ),
    );
  }
}

/// Helper fade + slide-up berdasarkan rentang progres controller.
class _Reveal extends StatelessWidget {
  const _Reveal({
    required this.controller,
    required this.start,
    required this.end,
    required this.child,
    this.offsetY = 12,
  });

  final Animation<double> controller;
  final double start;
  final double end;
  final Widget child;
  final double offsetY;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final raw = ((controller.value - start) / (end - start))
            .clamp(0.0, 1.0)
            .toDouble();
        final t = Curves.easeOutCubic.transform(raw);
        return Opacity(
          opacity: t,
          child: Transform.translate(
            offset: Offset(0, offsetY * (1 - t)),
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _LoadingDots extends StatelessWidget {
  const _LoadingDots({required this.animation});

  final Animation<double> animation;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < 3; i++)
              Builder(
                builder: (context) {
                  final wave = math.sin(
                    (animation.value * 2 - i * 0.18) * math.pi,
                  );
                  final lift = math.max(0.0, wave);
                  return Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Transform.translate(
                      offset: Offset(0, -4 * lift),
                      child: Opacity(
                        opacity: 0.4 + 0.6 * lift,
                        child: Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: i == 1
                                ? const Color(0xFFE8C76B)
                                : Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _RipplePainter extends CustomPainter {
  _RipplePainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final maxRadius = size.shortestSide / 2;

    for (var i = 0; i < 3; i++) {
      final phase = (progress + i / 3) % 1.0;
      final radius = maxRadius * (0.40 + phase * 0.60);
      final opacity = (1 - phase) * 0.32;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: opacity);
      canvas.drawCircle(center, radius, paint);
    }

    for (var i = 0; i < 8; i++) {
      final angle = progress * 2 * math.pi + i * math.pi / 4;
      final position =
          center +
          Offset(math.cos(angle), math.sin(angle)) * (maxRadius * 0.72);
      final pulse =
          0.5 + 0.5 * math.sin((progress + i / 8) * 2 * math.pi).abs();
      canvas.drawCircle(
        position,
        2.1,
        Paint()
          ..color = const Color(0xFFE8C76B)
              .withValues(alpha: 0.35 + 0.45 * pulse),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RipplePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// Pola bintang geometris samar sebagai latar.
class _PatternPainter extends CustomPainter {
  const _PatternPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.045);
    const step = 64.0;
    var row = 0;
    for (double y = 24; y < size.height; y += step, row++) {
      final offsetX = row.isEven ? 0.0 : step / 2;
      for (double x = 24 + offsetX; x < size.width + step; x += step) {
        _drawStar(canvas, Offset(x, y), 4.5, paint);
      }
    }
  }

  void _drawStar(Canvas canvas, Offset center, double radius, Paint paint) {
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4 - math.pi / 2;
      final r = i.isEven ? radius : radius * 0.35;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * r;
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Partikel cahaya yang melayang naik perlahan.
class _ParticlesPainter extends CustomPainter {
  _ParticlesPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < 16; i++) {
      final seed = (i * 0.61803398875) % 1.0;
      final speed = 0.35 + (i % 4) * 0.1;
      final phase = (progress * speed + seed) % 1.0;
      final x =
          seed * size.width + 16 * math.sin((progress + seed) * 2 * math.pi);
      final y = size.height * (1.06 - phase * 1.12);
      final alpha = 0.10 + 0.28 * math.sin(phase * math.pi);
      final radius = 1.3 + (i % 4) * 0.8;
      final color = i % 3 == 0 ? const Color(0xFFE8C76B) : Colors.white;
      canvas.drawCircle(
        Offset(x, y),
        radius,
        Paint()..color = color.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlesPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
