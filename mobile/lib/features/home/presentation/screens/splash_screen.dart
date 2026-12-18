import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../core/localization/translations.dart';

class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _rotationAnimation;
  late final Animation<double> _opacityAnimation;

  late final AnimationController _floatingController;
  late final Animation<double> _floatingAnimation;

  @override
  void initState() {
    super.initState();

    // 1. Entrance animation with playful elastic bounce
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );

    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.15)
            .chain(CurveTween(curve: Curves.easeOutBack)),
        weight: 65,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.15, end: 1.0)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 35,
      ),
    ]).animate(_entranceController);

    _rotationAnimation = Tween<double>(begin: -0.12, end: 0.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.7, curve: Curves.easeOutBack),
      ),
    );

    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.4, curve: Curves.easeIn),
      ),
    );

    // 2. Gentle hovering/floating animation (YouTube Kids style)
    _floatingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    );

    _floatingAnimation = Tween<double>(begin: -8.0, end: 8.0).animate(
      CurvedAnimation(parent: _floatingController, curve: Curves.easeInOutSine),
    );

    _entranceController.forward().then((_) {
      if (mounted) {
        _floatingController.repeat(reverse: true);
      }
    });

    // After brief splash branding (1.6s), transition to full-screen loader
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) {
        context.go('/loading');
      }
    });
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _floatingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          // 1. Playful warm pastel gradient background
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFE1F5FE), // Playful soft sky blue matching logo
                  Color(0xFFF3FAFF), // Soft clean air
                  Color(0xFFFFFFFF), // Crisp light bottom
                ],
              ),
            ),
          ),

          // 2. Playful floating background bubbles & stars
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _PlayfulBackgroundElementsPainter(),
              ),
            ),
          ),

          // 3. Central Mascot & Branding
          Center(
            child: AnimatedBuilder(
              animation: Listenable.merge([_entranceController, _floatingController]),
              builder: (context, child) {
                return FadeTransition(
                  opacity: _opacityAnimation,
                  child: Transform.translate(
                    offset: Offset(0, _floatingAnimation.value),
                    child: Transform.rotate(
                      angle: _rotationAnimation.value,
                      child: Transform.scale(
                        scale: _scaleAnimation.value,
                        child: child,
                      ),
                    ),
                  ),
                );
              },
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Mascot Container with soft 3D shadow and glow
                  Container(
                    width: 170,
                    height: 170,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFFFF5252).withValues(alpha: 0.25),
                          blurRadius: 36,
                          spreadRadius: 6,
                          offset: const Offset(0, 14),
                        ),
                        BoxShadow(
                          color: const Color(0xFFFFB300).withValues(alpha: 0.35),
                          blurRadius: 24,
                          spreadRadius: 2,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(40),
                      child: Image.asset(
                        'assets/logos/ethio_kids_mascot.png',
                        fit: BoxFit.cover,
                        errorBuilder: (context, error, stackTrace) {
                          // Fallback cute television emblem if asset is loading
                          return Container(
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF4D4D),
                              borderRadius: BorderRadius.circular(40),
                            ),
                            child: const Icon(
                              Icons.smart_display_rounded,
                              size: 90,
                              color: Colors.white,
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Bubbly YouTube Kids-style Title
                  RichText(
                    textAlign: TextAlign.center,
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: 'Ethio ',
                          style: GoogleFonts.sniglet(
                            fontSize: 40,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFFFF4757),
                            letterSpacing: -0.5,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                offset: const Offset(0, 3),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                        TextSpan(
                          text: 'Kids',
                          style: GoogleFonts.sniglet(
                            fontSize: 40,
                            fontWeight: FontWeight.w900,
                            color: const Color(0xFF1E90FF),
                            letterSpacing: -0.5,
                            shadows: [
                              Shadow(
                                color: Colors.black.withValues(alpha: 0.15),
                                offset: const Offset(0, 3),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Cheerful localized subtitle
                  Text(
                    ref.watch(appStringsProvider).get('splash_subtitle'),
                    style: GoogleFonts.notoSansEthiopic(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF4A5568),
                      letterSpacing: 0.5,
                    ),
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

/// Custom painter for soft, colorful background particles and playful stars
class _PlayfulBackgroundElementsPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;

    // Confetti / Bubble dots
    final elements = [
      (0.15, 0.18, 14.0, const Color(0xFFFFD166)), // Gold dot
      (0.85, 0.15, 18.0, const Color(0xFF06D6A0)), // Teal dot
      (0.12, 0.72, 16.0, const Color(0xFF118AB2)), // Sky dot
      (0.88, 0.68, 20.0, const Color(0xFFEF476F)), // Pink dot
      (0.25, 0.45, 8.0, const Color(0xFFFFB703)),  // Little yellow
      (0.78, 0.38, 10.0, const Color(0xFF8338EC)), // Little violet
      (0.50, 0.12, 12.0, const Color(0xFFFF006E)), // Top coral
    ];

    for (final (xRatio, yRatio, radius, color) in elements) {
      paint.color = color.withValues(alpha: 0.22);
      canvas.drawCircle(
        Offset(size.width * xRatio, size.height * yRatio),
        radius,
        paint,
      );
    }

    // Playful 4-point shining stars
    _drawStar(canvas, Offset(size.width * 0.82, size.height * 0.26), 16, const Color(0xFFFFB800));
    _drawStar(canvas, Offset(size.width * 0.20, size.height * 0.32), 12, const Color(0xFFFF4757));
    _drawStar(canvas, Offset(size.width * 0.76, size.height * 0.80), 14, const Color(0xFF00B074));
    _drawStar(canvas, Offset(size.width * 0.24, size.height * 0.82), 11, const Color(0xFF1E90FF));
  }

  void _drawStar(Canvas canvas, Offset center, double size, Color color) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..style = PaintingStyle.fill;

    final path = Path();
    path.moveTo(center.dx, center.dy - size);
    path.quadraticBezierTo(center.dx, center.dy, center.dx + size, center.dy);
    path.quadraticBezierTo(center.dx, center.dy, center.dx, center.dy + size);
    path.quadraticBezierTo(center.dx, center.dy, center.dx - size, center.dy);
    path.quadraticBezierTo(center.dx, center.dy, center.dx, center.dy - size);
    path.close();

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
