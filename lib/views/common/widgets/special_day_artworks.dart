import 'dart:math' as math;
import 'package:flutter/material.dart';

enum FestivalPresentationMode { splash, dashboard }

enum FestivalPrimitive {
  sun,
  moon,
  stars,
  clouds,
  hills,
  groundWithSoil,
  grass,
  water,
  plant,
  tree,
  flame,
  pot,
  lamp,
  kolamPattern,
  hearts,
  flag,
  gopuram,
  lotus,
  fireworks,
  bird,
  butterfly,
  farmer,
  cattle,
  sparkles,
  droplets,
}

class LayerSpec {
  final FestivalPrimitive primitive;
  final Map<String, dynamic> params;

  const LayerSpec(this.primitive, [this.params = const {}]);
}

class FestivalSceneSpec {
  final List<Color>? skyColors;
  final List<Color>? groundColors;
  final List<LayerSpec> layers;

  const FestivalSceneSpec({
    this.skyColors,
    this.groundColors,
    required this.layers,
  });
}

class SpecialDayArtworkWidget extends StatefulWidget {
  final String artworkType;
  final double width;
  final double height;
  final String? eventId;

  const SpecialDayArtworkWidget({
    super.key,
    required this.artworkType,
    this.width = 120,
    this.height = 120,
    this.eventId,
  });

  @override
  State<SpecialDayArtworkWidget> createState() => _SpecialDayArtworkWidgetState();
}

class _SpecialDayArtworkWidgetState extends State<SpecialDayArtworkWidget>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4000),
    )..repeat();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      if (_controller.isAnimating) _controller.stop();
    } else if (state == AppLifecycleState.resumed) {
      if (!_controller.isAnimating) _controller.repeat();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;

    return RepaintBoundary(
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: CustomPaint(
          size: Size(widget.width, widget.height),
          painter: FestivalBackgroundPainter(
            artworkType: widget.artworkType,
            eventId: widget.eventId,
            animation: disableAnimations ? const AlwaysStoppedAnimation(0.5) : _controller,
          ),
        ),
      ),
    );
  }
}

// Full-Banner Integrated Background Painter for Dashboard
class FestivalDashboardBannerPainter extends CustomPainter {
  final String artworkType;
  final String? eventId;
  final Animation<double> animation;
  final Color themeColor;
  final bool isDark;
  final double sceneWidth;

  FestivalDashboardBannerPainter({
    required this.artworkType,
    this.eventId,
    required this.animation,
    required this.themeColor,
    this.isDark = false,
    this.sceneWidth = 110.0,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    FestivalScenePainter.drawScene(
      canvas: canvas,
      size: size,
      p: animation.value,
      artworkType: artworkType,
      eventId: eventId,
      mode: FestivalPresentationMode.dashboard,
      sceneWidth: sceneWidth,
      themeColor: themeColor,
      isDark: isDark,
    );
  }

  @override
  bool shouldRepaint(covariant FestivalDashboardBannerPainter oldDelegate) {
    return oldDelegate.artworkType != artworkType ||
        oldDelegate.eventId != eventId ||
        oldDelegate.animation.value != animation.value ||
        oldDelegate.themeColor != themeColor ||
        oldDelegate.isDark != isDark ||
        oldDelegate.sceneWidth != sceneWidth;
  }
}

// Full-Screen Background Painter for Splash Screen
class FestivalBackgroundPainter extends CustomPainter {
  final String artworkType;
  final String? eventId;
  final Animation<double> animation;

  FestivalBackgroundPainter({
    required this.artworkType,
    this.eventId,
    required this.animation,
  }) : super(repaint: animation);

  @override
  void paint(Canvas canvas, Size size) {
    FestivalScenePainter.drawScene(
      canvas: canvas,
      size: size,
      p: animation.value,
      artworkType: artworkType,
      eventId: eventId,
      mode: FestivalPresentationMode.splash,
    );
  }

  @override
  bool shouldRepaint(covariant FestivalBackgroundPainter oldDelegate) {
    return oldDelegate.artworkType != artworkType ||
        oldDelegate.eventId != eventId ||
        oldDelegate.animation.value != animation.value;
  }
}

// Unified Shared Data-Driven Festival Animation Engine
class FestivalScenePainter {
  FestivalScenePainter._();

  static const Map<String, FestivalSceneSpec> _scenes = {
    'farmer_sunrise': FestivalSceneSpec(
      skyColors: [Color(0xFF0284C7), Color(0xFFF97316), Color(0xFFFEF08A)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.38, 'radius': 28.0}),
        LayerSpec(FestivalPrimitive.clouds, {'fy': 0.15}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.52}),
        LayerSpec(FestivalPrimitive.grass, {'fy': 0.55}),
        LayerSpec(FestivalPrimitive.farmer, {'fy': 0.62, 'watering': true}),
        LayerSpec(FestivalPrimitive.droplets, {'fy': 0.40}),
      ],
    ),
    'farmersday': FestivalSceneSpec(
      skyColors: [Color(0xFF0284C7), Color(0xFFF97316), Color(0xFFFEF08A)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.38, 'radius': 28.0}),
        LayerSpec(FestivalPrimitive.clouds, {'fy': 0.15}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.52}),
        LayerSpec(FestivalPrimitive.grass, {'fy': 0.55}),
        LayerSpec(FestivalPrimitive.farmer, {'fy': 0.62, 'watering': true}),
        LayerSpec(FestivalPrimitive.droplets, {'fy': 0.40}),
      ],
    ),
    'kisan_diwas': FestivalSceneSpec(
      skyColors: [Color(0xFF0284C7), Color(0xFFD97706), Color(0xFFFEF08A)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.35, 'radius': 28.0}),
        LayerSpec(FestivalPrimitive.groundWithSoil, {'fy': 0.50}),
        LayerSpec(FestivalPrimitive.farmer, {'fy': 0.58, 'ploughing': true}),
      ],
    ),
    'soil': FestivalSceneSpec(
      skyColors: [Color(0xFF0284C7), Color(0xFF78350F), Color(0xFFA16207)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.32, 'radius': 24.0}),
        LayerSpec(FestivalPrimitive.clouds, {'fy': 0.12}),
        LayerSpec(FestivalPrimitive.groundWithSoil, {'fy': 0.45}),
        LayerSpec(FestivalPrimitive.grass, {'fy': 0.45}),
        LayerSpec(FestivalPrimitive.plant, {'fy': 0.45, 'roots': true}),
        LayerSpec(FestivalPrimitive.droplets, {'fy': 0.30}),
      ],
    ),
    'kolam': FestivalSceneSpec(
      skyColors: [Color(0xFF14532D), Color(0xFF064E3B)],
      layers: [
        LayerSpec(FestivalPrimitive.kolamPattern, {'fy': 0.45}),
        LayerSpec(FestivalPrimitive.sparkles, {'fy': 0.45}),
      ],
    ),
    'vaikunta': FestivalSceneSpec(
      skyColors: [Color(0xFFF0FDF4), Color(0xFFBBF7D0)],
      layers: [
        LayerSpec(FestivalPrimitive.gopuram, {'fy': 0.15}),
        LayerSpec(FestivalPrimitive.lamp, {'fy': 0.12}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.70}),
        LayerSpec(FestivalPrimitive.grass, {'fy': 0.72}),
      ],
    ),
    'arudra': FestivalSceneSpec(
      skyColors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.35, 'radius': 32.0}),
        LayerSpec(FestivalPrimitive.lamp, {'fy': 0.35}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.65}),
      ],
    ),
    'christmas': FestivalSceneSpec(
      skyColors: [Color(0xFF064E3B), Color(0xFF022C22)],
      layers: [
        LayerSpec(FestivalPrimitive.stars, {'fy': 0.2}),
        LayerSpec(FestivalPrimitive.tree, {'fy': 0.18}),
        LayerSpec(FestivalPrimitive.sparkles, {'fy': 0.30}),
      ],
    ),
    'fireworks': FestivalSceneSpec(
      skyColors: [Color(0xFF0F172A), Color(0xFF020617)],
      layers: [
        LayerSpec(FestivalPrimitive.stars, {'fy': 0.15}),
        LayerSpec(FestivalPrimitive.fireworks, {'fy': 0.35}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.70}),
      ],
    ),
    'seedling_sun': FestivalSceneSpec(
      skyColors: [Color(0xFF0284C7), Color(0xFFBAE6FD)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.30, 'radius': 26.0}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.50}),
        LayerSpec(FestivalPrimitive.plant, {'fy': 0.50, 'roots': false}),
      ],
    ),
    'hanuman': FestivalSceneSpec(
      skyColors: [Color(0xFFFFF7ED), Color(0xFFFFEDD5)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.32, 'radius': 26.0}),
        LayerSpec(FestivalPrimitive.flag, {'fy': 0.30}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.68}),
      ],
    ),
    'youth_tech': FestivalSceneSpec(
      skyColors: [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
      layers: [
        LayerSpec(FestivalPrimitive.sparkles, {'fy': 0.40}),
        LayerSpec(FestivalPrimitive.plant, {'fy': 0.45, 'roots': false}),
        LayerSpec(FestivalPrimitive.droplets, {'fy': 0.35}),
      ],
    ),
    'bonfire': FestivalSceneSpec(
      skyColors: [Color(0xFF1E1B4B), Color(0xFF0F172A)],
      layers: [
        LayerSpec(FestivalPrimitive.stars, {'fy': 0.20}),
        LayerSpec(FestivalPrimitive.flame, {'fy': 0.35}),
        LayerSpec(FestivalPrimitive.sparkles, {'fy': 0.35}),
      ],
    ),
    'pongal_pot': FestivalSceneSpec(
      skyColors: [Color(0xFFFEF08A), Color(0xFFF97316)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.25, 'radius': 24.0}),
        LayerSpec(FestivalPrimitive.pot, {'fy': 0.55}),
        LayerSpec(FestivalPrimitive.flame, {'fy': 0.72}),
        LayerSpec(FestivalPrimitive.grass, {'fy': 0.75}),
      ],
    ),
    'mattu_pongal': FestivalSceneSpec(
      skyColors: [Color(0xFFFEF3C7), Color(0xFFFDE68A)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.30, 'radius': 24.0}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.55}),
        LayerSpec(FestivalPrimitive.cattle, {'fy': 0.58}),
      ],
    ),
    'thiruvalluvar': FestivalSceneSpec(
      skyColors: [Color(0xFFFAF5FF), Color(0xFFF3E8FF)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.28, 'radius': 24.0}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.60}),
      ],
    ),
    'kaanum_pongal': FestivalSceneSpec(
      skyColors: [Color(0xFFF0FDF4), Color(0xFFBBF7D0)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.30, 'radius': 24.0}),
        LayerSpec(FestivalPrimitive.water, {'fy': 0.65}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.50}),
      ],
    ),
    'uzhavar': FestivalSceneSpec(
      skyColors: [Color(0xFFFEF3C7), Color(0xFFF97316)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.32, 'radius': 26.0}),
        LayerSpec(FestivalPrimitive.groundWithSoil, {'fy': 0.58}),
        LayerSpec(FestivalPrimitive.farmer, {'fy': 0.58, 'ploughing': true}),
      ],
    ),
    'thaipusam': FestivalSceneSpec(
      skyColors: [Color(0xFFFEF9C3), Color(0xFFFDE047)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.25, 'radius': 28.0}),
        LayerSpec(FestivalPrimitive.sparkles, {'fy': 0.30}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.68}),
      ],
    ),
    'republic_flag': FestivalSceneSpec(
      skyColors: [Color(0xFFF0F9FF), Color(0xFFE0F2FE)],
      layers: [
        LayerSpec(FestivalPrimitive.flag, {'fy': 0.18}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.68}),
      ],
    ),
    'wetlands': FestivalSceneSpec(
      skyColors: [Color(0xFFE0F2FE), Color(0xFFBAE6FD)],
      layers: [
        LayerSpec(FestivalPrimitive.water, {'fy': 0.40}),
        LayerSpec(FestivalPrimitive.bird, {'fy': 0.25}),
      ],
    ),
    'thai_amavasai': FestivalSceneSpec(
      skyColors: [Color(0xFF0F172A), Color(0xFF020617)],
      layers: [
        LayerSpec(FestivalPrimitive.stars, {'fy': 0.20}),
        LayerSpec(FestivalPrimitive.water, {'fy': 0.60}),
        LayerSpec(FestivalPrimitive.lamp, {'fy': 0.62}),
      ],
    ),
    'ratha_saptami': FestivalSceneSpec(
      skyColors: [Color(0xFFFEF9C3), Color(0xFFFACC15)],
      layers: [
        LayerSpec(FestivalPrimitive.sun, {'fy': 0.32, 'radius': 30.0}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.65}),
      ],
    ),
    'hearts': FestivalSceneSpec(
      skyColors: [Color(0xFFFFF1F2), Color(0xFFFFE4E6)],
      layers: [
        LayerSpec(FestivalPrimitive.hearts, {'fy': 0.30}),
        LayerSpec(FestivalPrimitive.plant, {'fy': 0.50, 'roots': false}),
        LayerSpec(FestivalPrimitive.hills, {'fy': 0.65}),
      ],
    ),
    'masi_magam': FestivalSceneSpec(
      skyColors: [Color(0xFFE0F2FE), Color(0xFFBAE6FD)],
      layers: [
        LayerSpec(FestivalPrimitive.water, {'fy': 0.45}),
        LayerSpec(FestivalPrimitive.lotus, {'fy': 0.60}),
      ],
    ),
    'science_farming': FestivalSceneSpec(
      skyColors: [Color(0xFFEEF2FF), Color(0xFFE0E7FF)],
      layers: [
        LayerSpec(FestivalPrimitive.plant, {'fy': 0.35, 'roots': false}),
        LayerSpec(FestivalPrimitive.droplets, {'fy': 0.30}),
      ],
    ),
    'wildlife_ecosystem': FestivalSceneSpec(
      skyColors: [Color(0xFFF0FDF4), Color(0xFFDCFCE7)],
      layers: [
        LayerSpec(FestivalPrimitive.tree, {'fy': 0.35}),
        LayerSpec(FestivalPrimitive.butterfly, {'fy': 0.30}),
        LayerSpec(FestivalPrimitive.bird, {'fy': 0.20}),
      ],
    ),
  };

  static void drawScene({
    required Canvas canvas,
    required Size size,
    required double p,
    required String artworkType,
    String? eventId,
    required FestivalPresentationMode mode,
    double sceneWidth = 110.0,
    Color themeColor = const Color(0xFF16A34A),
    bool isDark = false,
  }) {
    final key = (eventId == 'kisan_diwas' || artworkType.toLowerCase() == 'kisan_diwas')
        ? 'kisan_diwas'
        : artworkType.toLowerCase();

    final spec = _scenes[key] ?? _scenes['farmer_sunrise']!;
    final w = size.width;
    final h = size.height;
    final splash = (mode == FestivalPresentationMode.splash);
    final u = splash
        ? (math.min(w, h) / 420.0).clamp(0.8, 2.2)
        : (h / 100.0).clamp(0.6, 1.4);
    final activeW = splash ? w : sceneWidth.clamp(60.0, w * 0.45);

    if (!splash) {
      final artworkMaskWidth = (activeW * 1.25).clamp(70.0, w);
      final artworkBounds = Rect.fromLTWH(0, 0, artworkMaskWidth, h);
      canvas.saveLayer(artworkBounds, Paint());

      _renderLayers(canvas, size, activeW, u, p, spec, splash, themeColor, isDark);

      final maskShader = const LinearGradient(
        colors: [
          Colors.black,
          Colors.black,
          Colors.transparent,
        ],
        stops: [0.0, 0.55, 1.0],
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
      ).createShader(artworkBounds);

      final maskPaint = Paint()
        ..shader = maskShader
        ..blendMode = BlendMode.dstIn;
      canvas.drawRect(artworkBounds, maskPaint);
      canvas.restore();
    } else {
      if (spec.skyColors != null && spec.skyColors!.isNotEmpty) {
        final skyRect = Rect.fromLTWH(0, 0, w, h);
        final skyGrad = LinearGradient(
          colors: spec.skyColors!,
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ).createShader(skyRect);
        canvas.drawRect(skyRect, Paint()..shader = skyGrad);
      }
      _renderLayers(canvas, size, activeW, u, p, spec, splash, themeColor, isDark);
    }
  }

  static void _renderLayers(
    Canvas canvas,
    Size size,
    double activeW,
    double u,
    double p,
    FestivalSceneSpec spec,
    bool splash,
    Color themeColor,
    bool isDark,
  ) {
    final w = size.width;
    final h = size.height;

    for (final layer in spec.layers) {
      final fy = (layer.params['fy'] as double?) ?? 0.5;
      final pos = Offset(splash ? w * 0.5 : activeW * 0.4, h * fy);

      switch (layer.primitive) {
        case FestivalPrimitive.sun:
          final r = (layer.params['radius'] as double?) ?? 26.0;
          _drawSun(canvas, pos, r * u, p);
          break;
        case FestivalPrimitive.moon:
          _drawMoon(canvas, pos, 20.0 * u);
          break;
        case FestivalPrimitive.stars:
          _drawStars(canvas, size, p, u);
          break;
        case FestivalPrimitive.clouds:
          final cx = ((p * activeW * 1.2) % (activeW * 1.5)) - (activeW * 0.2);
          _drawCloud(canvas, Offset(cx, pos.dy), 75 * u, 24 * u);
          break;
        case FestivalPrimitive.hills:
          _drawHills(canvas, activeW, h, pos.dy, u, splash);
          break;
        case FestivalPrimitive.groundWithSoil:
          _drawGroundSoil(canvas, activeW, h, pos.dy, p, u, splash);
          break;
        case FestivalPrimitive.grass:
          _drawGrass(canvas, pos.dy, activeW, p, u);
          break;
        case FestivalPrimitive.water:
          _drawWater(canvas, activeW, h, pos.dy, p, u, splash);
          break;
        case FestivalPrimitive.plant:
          final roots = (layer.params['roots'] as bool?) ?? false;
          _drawPlant(canvas, pos, p, u, roots);
          break;
        case FestivalPrimitive.tree:
          _drawTree(canvas, pos, u);
          break;
        case FestivalPrimitive.flame:
          _drawFlame(canvas, pos, p, u);
          break;
        case FestivalPrimitive.pot:
          _drawPot(canvas, pos, p, u);
          break;
        case FestivalPrimitive.lamp:
          _drawLamp(canvas, pos, p, u);
          break;
        case FestivalPrimitive.kolamPattern:
          _drawKolamPattern(canvas, pos, p, u);
          break;
        case FestivalPrimitive.hearts:
          _drawHearts(canvas, pos, p, u);
          break;
        case FestivalPrimitive.flag:
          _drawFlag(canvas, pos, p, u);
          break;
        case FestivalPrimitive.gopuram:
          _drawGopuram(canvas, pos, u);
          break;
        case FestivalPrimitive.lotus:
          _drawLotus(canvas, pos, p, u);
          break;
        case FestivalPrimitive.fireworks:
          _drawFireworks(canvas, pos, p, u);
          break;
        case FestivalPrimitive.bird:
          final bx = (p * activeW * 1.2) % (activeW * 1.2) - (10 * u);
          _drawBird(canvas, Offset(bx, pos.dy), p, u);
          break;
        case FestivalPrimitive.butterfly:
          final bx = (p * activeW * 1.2) % (activeW * 1.2);
          _drawButterfly(canvas, Offset(bx, pos.dy), p, u);
          break;
        case FestivalPrimitive.farmer:
          final watering = (layer.params['watering'] as bool?) ?? false;
          final ploughing = (layer.params['ploughing'] as bool?) ?? false;
          final fx = splash
              ? ((p * w * 0.6) % (w * 0.7) + w * 0.15)
              : ((math.sin(p * 2 * math.pi) * 0.22 + 0.35) * activeW);
          final scale = splash ? 1.8 * u : 1.1 * u;
          _drawFarmer(canvas, Offset(fx, pos.dy), p, watering: watering, ploughing: ploughing, scale: scale);
          break;
        case FestivalPrimitive.cattle:
          final cx = splash
              ? ((p * w * 0.6) % (w * 0.7) + w * 0.15)
              : ((math.sin(p * 2 * math.pi) * 0.2 + 0.35) * activeW);
          final scale = splash ? 1.8 * u : 1.0 * u;
          _drawCattle(canvas, Offset(cx, pos.dy), p, scale: scale);
          break;
        case FestivalPrimitive.sparkles:
          _drawSparkles(canvas, pos, p, u);
          break;
        case FestivalPrimitive.droplets:
          _drawDroplets(canvas, pos, p, u);
          break;
      }
    }
  }

  // Primitive Painting Functions
  static void _drawSun(Canvas canvas, Offset center, double radius, double p) {
    final glowR = radius * (1.35 + 0.08 * math.sin(p * 2 * math.pi));
    final glow = Paint()..color = const Color(0xFFF97316).withValues(alpha: 0.25);
    canvas.drawCircle(center, glowR, glow);

    final ray = Paint()..color = const Color(0xFFFDE047).withValues(alpha: 0.3)..strokeWidth = 1.8;
    for (int i = 0; i < 10; i++) {
      final angle = (i * math.pi / 5) + (p * 2 * math.pi);
      canvas.drawLine(center, Offset(center.dx + (glowR * 1.2) * math.cos(angle), center.dy + (glowR * 1.2) * math.sin(angle)), ray);
    }

    final sun = Paint()..color = const Color(0xFFF59E0B);
    canvas.drawCircle(center, radius, sun);
  }

  static void _drawMoon(Canvas canvas, Offset center, double radius) {
    final moon = Paint()..color = const Color(0xFFFEF08A);
    canvas.drawCircle(center, radius, moon);
  }

  static void _drawStars(Canvas canvas, Size size, double p, double u) {
    final starOffsets = [
      Offset(size.width * 0.15, size.height * 0.1),
      Offset(size.width * 0.35, size.height * 0.18),
      Offset(size.width * 0.65, size.height * 0.12),
      Offset(size.width * 0.85, size.height * 0.22),
    ];
    for (int i = 0; i < starOffsets.length; i++) {
      final alpha = 0.3 + 0.7 * math.sin((p * 2 * math.pi) + (i * 1.5)).abs();
      final star = Paint()..color = Colors.white.withValues(alpha: alpha);
      canvas.drawCircle(starOffsets[i], 2.0 * u, star);
    }
  }

  static void _drawCloud(Canvas canvas, Offset center, double width, double height) {
    final cloud = Paint()..color = Colors.white.withValues(alpha: 0.65);
    canvas.drawOval(Rect.fromLTWH(center.dx - width * 0.5, center.dy - height * 0.4, width, height * 0.8), cloud);
    canvas.drawCircle(Offset(center.dx - width * 0.2, center.dy - height * 0.1), height * 0.55, cloud);
  }

  static void _drawHills(Canvas canvas, double activeW, double h, double horizonY, double u, bool splash) {
    final drawW = splash ? activeW : activeW * 1.6;
    final hill1 = Paint()..color = const Color(0xFF15803D).withValues(alpha: 0.85);
    final path1 = Path()
      ..moveTo(0, horizonY)
      ..quadraticBezierTo(drawW * 0.4, horizonY - (18 * u), drawW, horizonY + (18 * u))
      ..lineTo(drawW, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(path1, hill1);
  }

  static void _drawGroundSoil(Canvas canvas, double activeW, double h, double horizonY, double p, double u, bool splash) {
    final drawW = splash ? activeW : activeW * 1.6;
    final soilRect = Rect.fromLTWH(0, horizonY - (5 * u), drawW, h - horizonY + (5 * u));
    final soilGrad = const LinearGradient(
      colors: [Color(0xFF2E1C14), Color(0xFF3E2723), Color(0xFF5D4037), Color(0xFF78350F)],
      stops: [0.0, 0.25, 0.65, 1.0],
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
    ).createShader(soilRect);

    final horizonPath = Path()..moveTo(0, horizonY);
    for (double x = 0; x <= drawW; x += 10 * u) {
      final y = horizonY + (2.5 * u) * math.sin((x / 25.0) + (p * 2 * math.pi));
      horizonPath.lineTo(x, y);
    }
    horizonPath.lineTo(drawW, h);
    horizonPath.lineTo(0, h);
    horizonPath.close();

    canvas.drawPath(horizonPath, Paint()..shader = soilGrad);

    // Dark Humus Band under surface
    final humusPaint = Paint()..color = const Color(0xFF1B0000).withValues(alpha: 0.35);
    final humusPath = Path()..moveTo(0, horizonY);
    for (double x = 0; x <= drawW; x += 10 * u) {
      final y = horizonY + (2.5 * u) * math.sin((x / 25.0) + (p * 2 * math.pi));
      humusPath.lineTo(x, y);
    }
    humusPath.lineTo(drawW, horizonY + (14 * u));
    humusPath.lineTo(0, horizonY + (14 * u));
    humusPath.close();
    canvas.drawPath(humusPath, humusPaint);

    // Soil Pebbles
    final pebblePaint = Paint()..color = const Color(0xFFA1887F).withValues(alpha: 0.65);
    final pebbles = [
      Offset(activeW * 0.15, horizonY + (22 * u)),
      Offset(activeW * 0.35, horizonY + (38 * u)),
      Offset(activeW * 0.65, horizonY + (28 * u)),
    ];
    for (final pos in pebbles) {
      canvas.drawOval(Rect.fromCenter(center: pos, width: 5 * u, height: 3.5 * u), pebblePaint);
    }
  }

  static void _drawGrass(Canvas canvas, double horizonY, double activeW, double p, double u) {
    final grassSway = (3 * u) * math.sin(p * 2 * math.pi);
    final grass = Paint()..color = const Color(0xFF86EFAC)..strokeWidth = 2.0 * u..style = PaintingStyle.stroke;
    for (double x = 10 * u; x < activeW * 0.95; x += 16 * u) {
      canvas.drawLine(Offset(x, horizonY), Offset(x + grassSway, horizonY - (12 * u)), grass);
    }
  }

  static void _drawWater(Canvas canvas, double activeW, double h, double horizonY, double p, double u, bool splash) {
    final drawW = splash ? activeW : activeW * 1.6;
    final water = Paint()..color = const Color(0xFF0284C7).withValues(alpha: 0.8);
    canvas.drawRect(Rect.fromLTWH(0, horizonY, drawW, h - horizonY), water);
  }

  static void _drawPlant(Canvas canvas, Offset pos, double p, double u, bool roots) {
    double g = 0.0;
    if (p < 0.55) {
      g = math.sin((p / 0.55) * (math.pi / 2));
    } else if (p < 0.78) {
      g = 1.0;
    } else {
      g = math.cos(((p - 0.78) / 0.22) * (math.pi / 2));
    }
    g = g.clamp(0.0, 1.0);

    final seedY = pos.dy;
    final plantCenterX = pos.dx;

    // Seed Coat
    final seedPaint = Paint()..color = const Color(0xFFD97706);
    canvas.drawOval(Rect.fromCenter(center: Offset(plantCenterX, seedY), width: 8 * u, height: 6 * u), seedPaint);

    // Roots
    if (roots && g > 0.05) {
      final rootLen = (32 * u) * g;
      final rootPaint = Paint()..color = const Color(0xFFFEF08A)..strokeWidth = 2.2 * u..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
      final mainRoot = Path()
        ..moveTo(plantCenterX, seedY)
        ..quadraticBezierTo(plantCenterX + (3 * u * math.sin(p * 2 * math.pi)), seedY + (rootLen * 0.5), plantCenterX, seedY + rootLen);
      canvas.drawPath(mainRoot, rootPaint);

      if (g > 0.3) {
        final sideLen = (14 * u) * ((g - 0.3) / 0.7);
        final sidePaint = Paint()..color = const Color(0xFFFEF08A).withValues(alpha: 0.85)..strokeWidth = 1.6 * u..style = PaintingStyle.stroke;
        canvas.drawLine(Offset(plantCenterX, seedY + (8 * u)), Offset(plantCenterX - sideLen, seedY + (16 * u)), sidePaint);
        canvas.drawLine(Offset(plantCenterX, seedY + (14 * u)), Offset(plantCenterX + sideLen, seedY + (22 * u)), sidePaint);
      }
    }

    // Stem Growing & Swaying
    if (g > 0.1) {
      final stemH = (48 * u) * g;
      final windSway = (5 * u * g) * math.sin(p * 2 * math.pi);
      final stemTop = Offset(plantCenterX + windSway, seedY - stemH);

      final stemPaint = Paint()..color = const Color(0xFF4ADE80)..strokeWidth = 3.2 * u..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
      final stemPath = Path()..moveTo(plantCenterX, seedY)..quadraticBezierTo(plantCenterX + (windSway * 0.5), seedY - (stemH * 0.5), stemTop.dx, stemTop.dy);
      canvas.drawPath(stemPath, stemPaint);

      final leafPaint = Paint()..color = const Color(0xFF22C55E);

      // Unfolding Leaves
      if (g > 0.35) {
        final leafSize = (12 * u) * ((g - 0.35) / 0.65);
        final p1 = Offset(plantCenterX + (windSway * 0.4), seedY - (stemH * 0.4));
        canvas.save();
        canvas.translate(p1.dx, p1.dy);
        canvas.drawOval(Rect.fromLTWH(-leafSize, -leafSize * 0.4, leafSize, leafSize * 0.6), leafPaint);
        canvas.drawOval(Rect.fromLTWH(0, -leafSize * 0.4, leafSize, leafSize * 0.6), leafPaint);
        canvas.restore();
      }

      if (g > 0.25) {
        final topLeafSize = (10 * u) * g;
        canvas.save();
        canvas.translate(stemTop.dx, stemTop.dy);
        canvas.drawOval(Rect.fromLTWH(-topLeafSize * 0.9, -topLeafSize * 0.8, topLeafSize, topLeafSize * 0.7), leafPaint);
        canvas.drawOval(Rect.fromLTWH(-topLeafSize * 0.1, -topLeafSize * 0.8, topLeafSize, topLeafSize * 0.7), leafPaint);
        canvas.restore();
      }
    }
  }

  static void _drawTree(Canvas canvas, Offset pos, double u) {
    final tree = Paint()..color = const Color(0xFF15803D);
    canvas.drawCircle(Offset(pos.dx, pos.dy - (20 * u)), 24 * u, tree);
    final trunk = Paint()..color = const Color(0xFF78350F);
    canvas.drawRect(Rect.fromLTWH(pos.dx - (3 * u), pos.dy - (4 * u), 6 * u, 20 * u), trunk);
  }

  static void _drawFlame(Canvas canvas, Offset pos, double p, double u) {
    final flick = (4 * u) * math.sin(p * 4 * math.pi);
    final flame = Paint()..color = const Color(0xFFEF4444);
    final path = Path()
      ..moveTo(pos.dx + flick, pos.dy - (20 * u))
      ..quadraticBezierTo(pos.dx + (15 * u), pos.dy, pos.dx, pos.dy + (10 * u))
      ..quadraticBezierTo(pos.dx - (15 * u), pos.dy, pos.dx + flick, pos.dy - (20 * u));
    canvas.drawPath(path, flame);
  }

  static void _drawPot(Canvas canvas, Offset pos, double p, double u) {
    final pot = Paint()..color = const Color(0xFFC2410C);
    canvas.drawCircle(pos, 18 * u, pot);
    final steamY = pos.dy - (15 * u) - (p * 12 * u);
    final steam = Paint()..color = Colors.white.withValues(alpha: (1.0 - p).clamp(0.0, 1.0));
    canvas.drawCircle(Offset(pos.dx, steamY), 6 * u, steam);
  }

  static void _drawLamp(Canvas canvas, Offset pos, double p, double u) {
    final flick = (2 * u) * math.sin(p * 4 * math.pi);
    final lamp = Paint()..color = const Color(0xFFF59E0B);
    canvas.drawCircle(Offset(pos.dx + flick, pos.dy), 10 * u, lamp);
  }

  static void _drawKolamPattern(Canvas canvas, Offset pos, double p, double u) {
    final kolam = Paint()..color = Colors.white.withValues(alpha: 0.85)..strokeWidth = 2.0 * u..style = PaintingStyle.stroke;
    for (int i = 0; i < 6; i++) {
      final angle = i * math.pi / 3;
      final r = (16.0 * u) + (4 * u) * math.sin(p * 2 * math.pi + i);
      canvas.drawCircle(Offset(pos.dx + r * math.cos(angle), pos.dy + r * math.sin(angle)), 8 * u, kolam);
    }
  }

  static void _drawHearts(Canvas canvas, Offset pos, double p, double u) {
    final pulse = (3 * u) * math.sin(p * 2 * math.pi);
    final heart = Paint()..color = const Color(0xFFE11D48).withValues(alpha: 0.85);
    final path = Path()
      ..moveTo(pos.dx, pos.dy + (10 * u))
      ..cubicTo(pos.dx - (20 * u) - pulse, pos.dy - (10 * u), pos.dx - (10 * u), pos.dy - (25 * u), pos.dx, pos.dy - (10 * u))
      ..cubicTo(pos.dx + (10 * u), pos.dy - (25 * u), pos.dx + (20 * u) + pulse, pos.dy - (10 * u), pos.dx, pos.dy + (10 * u));
    canvas.drawPath(path, heart);
  }

  static void _drawFlag(Canvas canvas, Offset pos, double p, double u) {
    final wave = (3 * u) * math.sin(p * 2 * math.pi);
    final pSaffron = Paint()..color = const Color(0xFFFF9933).withValues(alpha: 0.85);
    final pWhite = Paint()..color = Colors.white.withValues(alpha: 0.9);
    final pGreen = Paint()..color = const Color(0xFF138808).withValues(alpha: 0.85);

    canvas.drawRect(Rect.fromLTWH(pos.dx - (30 * u), pos.dy - (20 * u) + wave, 60 * u, 8 * u), pSaffron);
    canvas.drawRect(Rect.fromLTWH(pos.dx - (30 * u), pos.dy - (12 * u) + wave, 60 * u, 8 * u), pWhite);
    canvas.drawRect(Rect.fromLTWH(pos.dx - (30 * u), pos.dy - (4 * u) + wave, 60 * u, 8 * u), pGreen);

    final chakra = Paint()..color = const Color(0xFF000080)..style = PaintingStyle.stroke..strokeWidth = 1.2 * u;
    canvas.drawCircle(Offset(pos.dx, pos.dy - (8 * u) + wave), 4 * u, chakra);
  }

  static void _drawGopuram(Canvas canvas, Offset pos, double u) {
    final gopuram = Paint()..color = const Color(0xFF166534).withValues(alpha: 0.85);
    final path = Path()
      ..moveTo(pos.dx - (20 * u), pos.dy + (20 * u))
      ..lineTo(pos.dx - (10 * u), pos.dy - (15 * u))
      ..lineTo(pos.dx, pos.dy - (25 * u))
      ..lineTo(pos.dx + (10 * u), pos.dy - (15 * u))
      ..lineTo(pos.dx + (20 * u), pos.dy + (20 * u))
      ..close();
    canvas.drawPath(path, gopuram);
  }

  static void _drawLotus(Canvas canvas, Offset pos, double p, double u) {
    final bob = (3 * u) * math.sin(p * 2 * math.pi);
    final lotus = Paint()..color = const Color(0xFFF43F5E);
    canvas.drawCircle(Offset(pos.dx, pos.dy + bob), 14 * u, lotus);
  }

  static void _drawFireworks(Canvas canvas, Offset pos, double p, double u) {
    final radius = ((p * 30) % 30) * u;
    final colors = [const Color(0xFF38BDF8), const Color(0xFFF43F5E), const Color(0xFFFACC15)];

    for (int i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final fw = Paint()..color = colors[i % 3].withValues(alpha: (1.0 - (radius / (30 * u))).clamp(0.0, 1.0))..strokeWidth = 2 * u;
      canvas.drawLine(pos, Offset(pos.dx + radius * math.cos(angle), pos.dy + radius * math.sin(angle)), fw);
    }
  }

  static void _drawBird(Canvas canvas, Offset pos, double p, double u) {
    final wingY = (6 * u) * math.sin(p * 2 * math.pi);
    final bird = Paint()..color = const Color(0xFF38BDF8)..strokeWidth = 2 * u..style = PaintingStyle.stroke;
    final path = Path()
      ..moveTo(pos.dx - (10 * u), pos.dy - wingY)
      ..quadraticBezierTo(pos.dx - (4 * u), pos.dy, pos.dx, pos.dy + (2 * u))
      ..quadraticBezierTo(pos.dx + (4 * u), pos.dy, pos.dx + (10 * u), pos.dy - wingY);
    canvas.drawPath(path, bird);
  }

  static void _drawButterfly(Canvas canvas, Offset pos, double p, double u) {
    final wingScale = 0.5 + 0.5 * math.cos(p * 4 * math.pi).abs();
    final wing = Paint()..color = const Color(0xFFFACC15);

    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(wingScale, 1.0);
    canvas.drawOval(Rect.fromLTWH(-10 * u, -6 * u, 8 * u, 12 * u), wing);
    canvas.drawOval(Rect.fromLTWH(2 * u, -6 * u, 8 * u, 12 * u), wing);
    canvas.restore();
  }

  static void _drawFarmer(Canvas canvas, Offset pos, double walkPhase, {bool watering = false, bool ploughing = false, double scale = 1.2}) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(scale);

    final legAngle = 0.45 * math.sin(walkPhase * 2 * math.pi);
    final armAngle = -0.45 * math.sin(walkPhase * 2 * math.pi);

    final pSkin = Paint()..color = const Color(0xFF8D6E63);
    final pShirt = Paint()..color = const Color(0xFFFEF08A);
    final pDhoti = Paint()..color = const Color(0xFFFFFBEB);
    final pTurban = Paint()..color = const Color(0xFFDC2626);
    final pLimb = Paint()..color = const Color(0xFF8D6E63)..strokeWidth = 4.0..strokeCap = StrokeCap.round;

    canvas.save();
    canvas.rotate(legAngle);
    canvas.drawLine(Offset.zero, const Offset(-4, 22), pLimb);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-6, 0, 8, 15), const Radius.circular(3)), pDhoti);
    canvas.restore();

    canvas.save();
    canvas.rotate(-legAngle);
    canvas.drawLine(Offset.zero, const Offset(4, 22), pLimb);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-2, 0, 8, 15), const Radius.circular(3)), pDhoti);
    canvas.restore();

    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-8, -10, 16, 12), const Radius.circular(4)), pDhoti);
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-8, -26, 16, 18), const Radius.circular(4)), pShirt);
    canvas.drawOval(const Rect.fromLTWH(-6, -38, 12, 13), pSkin);
    canvas.drawOval(const Rect.fromLTWH(-9, -44, 18, 10), pTurban);
    canvas.drawCircle(const Offset(5, -42), 4, pTurban);

    final pMoustache = Paint()..color = const Color(0xFF1E293B)..strokeWidth = 2.0..style = PaintingStyle.stroke;
    final pathM = Path()..moveTo(-4, -29)..quadraticBezierTo(0, -27, 4, -29);
    canvas.drawPath(pathM, pMoustache);

    canvas.save();
    canvas.translate(0, -20);
    canvas.rotate(armAngle);
    canvas.drawLine(Offset.zero, const Offset(10, 12), pLimb);

    if (watering) {
      final pCan = Paint()..color = const Color(0xFF0284C7);
      canvas.drawCircle(const Offset(12, 12), 7, pCan);
      canvas.drawRect(const Rect.fromLTWH(12, 8, 8, 4), pCan);

      final sprayPhase = (walkPhase * 4) % 1.0;
      final pSpray = Paint()..color = const Color(0xFF38BDF8)..strokeWidth = 2.0;
      for (int i = 0; i < 4; i++) {
        final dropX = 16.0 + (i * 4) + (sprayPhase * 4);
        final dropY = 16.0 + (i * 3) + (sprayPhase * 5);
        canvas.drawLine(const Offset(14, 12), Offset(dropX, dropY), pSpray);
      }
    } else if (ploughing) {
      final pPlough = Paint()..color = const Color(0xFF78350F)..strokeWidth = 4.0;
      canvas.drawLine(const Offset(5, 5), const Offset(22, 28), pPlough);
      canvas.drawLine(const Offset(22, 28), const Offset(32, 28), pPlough);
    }

    canvas.restore();
    canvas.restore();
  }

  static void _drawCattle(Canvas canvas, Offset pos, double walkPhase, {double scale = 1.0}) {
    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    canvas.scale(scale);

    final legAngle = 0.25 * math.sin(walkPhase * 2 * math.pi);
    final tailAngle = 0.2 * math.sin(walkPhase * 4 * math.pi);

    final pBody = Paint()..color = const Color(0xFF78350F);
    final pLimb = Paint()..color = const Color(0xFF5D4037)..strokeWidth = 4..strokeCap = StrokeCap.round;
    final pHorn = Paint()..color = const Color(0xFFDC2626)..strokeWidth = 3..style = PaintingStyle.stroke;

    canvas.drawLine(const Offset(-12, 5), Offset(-12 + (8 * math.sin(legAngle)), 22), pLimb);
    canvas.drawLine(const Offset(12, 5), Offset(12 - (8 * math.sin(legAngle)), 22), pLimb);

    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(-20, -12, 36, 18), const Radius.circular(8)), pBody);
    canvas.drawCircle(const Offset(18, -10), 10, pBody);

    canvas.drawLine(const Offset(20, -16), const Offset(26, -24), pHorn);
    canvas.drawLine(const Offset(16, -16), const Offset(18, -25), pHorn);

    canvas.save();
    canvas.translate(-20, -6);
    canvas.rotate(tailAngle);
    canvas.drawLine(Offset.zero, const Offset(-10, 12), pLimb);
    canvas.restore();

    canvas.restore();
  }

  static void _drawSparkles(Canvas canvas, Offset pos, double p, double u) {
    final sparkles = [
      Offset(pos.dx - (15 * u), pos.dy - (10 * u)),
      Offset(pos.dx + (18 * u), pos.dy - (15 * u)),
      Offset(pos.dx + (5 * u), pos.dy + (12 * u)),
    ];
    for (int i = 0; i < sparkles.length; i++) {
      final alpha = 0.3 + 0.7 * math.sin((p * 2 * math.pi) + (i * 1.5)).abs();
      final pSparkle = Paint()..color = const Color(0xFFFDE047).withValues(alpha: alpha);
      canvas.drawCircle(sparkles[i], 2.5 * u, pSparkle);
    }
  }

  static void _drawDroplets(Canvas canvas, Offset pos, double p, double u) {
    final dropY = pos.dy + ((p * 25 * u) % (25 * u));
    final pDrop = Paint()..color = const Color(0xFF38BDF8).withValues(alpha: 0.8);
    canvas.drawCircle(Offset(pos.dx, dropY), 3.0 * u, pDrop);
  }
}
