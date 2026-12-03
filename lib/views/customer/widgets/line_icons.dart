import 'dart:math' as math;

import 'package:flutter/material.dart';

// ============================================================
// shared metal helpers
// ============================================================
const Color _metal = Color(0xFF9CA3AF);
const Color _metalMid = Color(0xFF6B7280);
const Color _metalDark = Color(0xFF374151);

Paint _metalGrad(Rect r) => Paint()
  ..shader = const LinearGradient(
    colors: [Color(0xFFE5E7EB), _metal, _metalMid],
    stops: [0, .45, 1],
  ).createShader(r);

final Paint _edge = Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = 0.8
  ..color = _metalDark;

/// Top flange at the same height as the valve (pipe drop connects here).
void _topFlange(Canvas canvas) {
  final f = RRect.fromLTRBR(26, 28, 44, 32, const Radius.circular(1.2));
  canvas.drawRRect(f, _metalGrad(f.outerRect));
  canvas.drawRRect(f, _edge);
  canvas.drawCircle(const Offset(28.8, 30), 0.9, Paint()..color = _metalDark);
  canvas.drawCircle(const Offset(41.2, 30), 0.9, Paint()..color = _metalDark);
}

/// Scale the 70x70 design box into [size].
void _fit(Canvas canvas, Size size) {
  final s = math.min(size.width, size.height) / 70;
  canvas.translate((size.width - 70 * s) / 2, (size.height - 70 * s) / 2);
  canvas.scale(s);
}

// ============================================================
// PUMP
// ============================================================

/// TODO: check these codes against your controller.
Color pumpStatusColor(int status) {
  switch (status) {
    case 1:
      return const Color(0xFF22C55E); // On
    case 2:
      return const Color(0xFFDC2626); // Fault / trip
    case 3:
      return const Color(0xFFEAB308); // Standby / on delay
    default:
      return const Color(0xFF9CA3AF); // Off
  }
}

class PumpIcon extends StatefulWidget {
  final int status;
  final double size;
  const PumpIcon({super.key, required this.status, this.size = 70});

  @override
  State<PumpIcon> createState() => _PumpIconState();
}

class _PumpIconState extends State<PumpIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  bool get _running => widget.status == 1;

  @override
  void initState() {
    super.initState();
    if (_running) _spin.repeat();
  }

  @override
  void didUpdateWidget(covariant PumpIcon old) {
    super.didUpdateWidget(old);
    if (_running && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!_running && _spin.isAnimating) {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = pumpStatusColor(widget.status);
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: color),
        duration: const Duration(milliseconds: 400),
        builder: (_, c, __) => CustomPaint(
          painter: _PumpPainter(c ?? color, spin: _running ? _spin : null),
        ),
      ),
    );
  }
}

/// Self-priming pump with pressure gauge (style E):
/// horizontal motor (status colour) with cooling fins, fan cover and terminal
/// box; rounded pump head with priming plug and impeller window; outlet stub
/// up to the top flange (pipe drop joins it) with a pressure gauge; base
/// plate with feet.
/// While running: water fills the pump head and flows UP the outlet into the
/// line, the impeller spins and the gauge needle rises to pressure.
class _PumpPainter extends CustomPainter {
  final Color color;
  final Animation<double>? spin;
  _PumpPainter(this.color, {this.spin}) : super(repaint: spin);

  static const Color _head = Color(0xFFB4BAC2);
  static const Color _water = Color(0xFF3B82F6);
  static const Color _waterDark = Color(0xFF1D4ED8);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    _fit(canvas, size);

    final dark = Color.lerp(color, Colors.black, 0.4)!;
    final light = Color.lerp(color, Colors.white, 0.45)!;
    final running = spin != null;
    final t = spin?.value ?? 0;

    // ---- outlet stub + top flange ----
    const stub = Rect.fromLTRB(31, 31, 39, 39.5);
    if (running) {
      // water filling the outlet, dashes moving UP from the pump to the line
      canvas.drawRect(stub, Paint()..color = _water);
      canvas.save();
      canvas.clipRect(stub);
      final dash = Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      for (double d = 0; d < 15; d += 5) {
        final y = 41 - ((d + t * 5) % 15);
        canvas.drawLine(Offset(35, y), Offset(35, y - 2.2), dash);
      }
      canvas.restore();
      canvas.drawRect(
        stub,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = _waterDark,
      );
    } else {
      canvas.drawRect(stub, _metalGrad(stub));
      canvas.drawRect(stub, _edge);
    }
    _topFlange(canvas);

    // ---- pressure gauge on the outlet ----
    canvas.drawLine(
      const Offset(39, 34.5),
      const Offset(42, 34.5),
      Paint()
        ..color = _metalDark
        ..strokeWidth = 1.2,
    );
    const g = Offset(45.5, 34.5);
    canvas.drawCircle(g, 3.6, Paint()..color = Colors.white);
    canvas.drawCircle(
      g,
      3.6,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = _metalDark,
    );
    // scale ticks
    final tick = Paint()
      ..color = _metalMid
      ..strokeWidth = 0.35;
    for (int i = 0; i <= 4; i++) {
      final a = math.pi * (0.75 + i * 0.375); // 135° .. 405°
      canvas.drawLine(
        g + Offset(math.cos(a), math.sin(a)) * 2.5,
        g + Offset(math.cos(a), math.sin(a)) * 3.1,
        tick,
      );
    }
    // needle: rests low when off, rises (with a small flutter) when running
    final needleA = running
        ? math.pi * 1.75 + math.sin(t * 2 * math.pi) * 0.06
        : math.pi * 0.75;
    canvas.drawLine(
      g,
      g + Offset(math.cos(needleA), math.sin(needleA)) * 2.7,
      Paint()
        ..color = const Color(0xFFDC2626)
        ..strokeWidth = 0.7
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(g, 0.6, Paint()..color = _metalDark);

    // ---- base plate + feet ----
    final base = RRect.fromLTRBR(6, 58, 50, 61.5, const Radius.circular(1));
    canvas.drawRRect(base, Paint()..color = _metalDark);
    final foot = Paint()..color = const Color(0xFF4B5563);
    canvas.drawRect(const Rect.fromLTRB(9, 55, 14, 58), foot);
    canvas.drawRect(const Rect.fromLTRB(19, 55, 24, 58), foot);
    canvas.drawRect(const Rect.fromLTRB(32, 56, 44, 58), foot);

    // ---- adaptor between motor and pump ----
    const adaptor = Rect.fromLTRB(26, 42, 30, 53);
    canvas.drawRect(adaptor, _metalGrad(adaptor));
    canvas.drawRect(adaptor, _edge);

    // ---- motor (status colour) ----
    final tbox = RRect.fromLTRBR(13, 36, 21, 40.5, const Radius.circular(1));
    canvas.drawRRect(tbox, Paint()..color = dark);
    final motor = RRect.fromLTRBR(6, 40, 27, 55, const Radius.circular(2));
    canvas.drawRRect(
      motor,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [light, color, dark],
          stops: const [0, .45, 1],
        ).createShader(motor.outerRect),
    );
    final fin = Paint()
      ..color = dark.withValues(alpha: 0.45)
      ..strokeWidth = 0.6;
    for (double x = 9; x <= 24.5; x += 2.2) {
      canvas.drawLine(Offset(x, 40.5), Offset(x, 54.5), fin);
    }
    canvas.drawRRect(
      motor,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = dark,
    );
    // fan cover (end of the motor) with grille
    final fan = Rect.fromCenter(center: const Offset(6, 47.5), width: 4.4, height: 15);
    canvas.drawOval(fan, _metalGrad(fan));
    canvas.drawOval(fan, _edge);
    final grille = Paint()
      ..color = _metalDark
      ..strokeWidth = 0.5;
    for (final y in const [43.0, 46.0, 49.0, 52.0]) {
      final w = (y == 43.0 || y == 52.0) ? 1.0 : 1.6;
      canvas.drawLine(Offset(6 - w, y), Offset(6 + w, y), grille);
    }

    // ---- pump head ----
    final head = RRect.fromLTRBR(28.5, 38, 46.5, 57, const Radius.circular(7));
    canvas.drawRRect(
      head,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFE5E7EB), _head, _metalMid],
          stops: [0, .45, 1],
        ).createShader(head.outerRect),
    );
    canvas.drawRRect(
      head,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _metalDark,
    );
    // priming plug
    canvas.drawRRect(
      RRect.fromLTRBR(42, 36.5, 45.5, 39, const Radius.circular(0.6)),
      Paint()..color = _metalDark,
    );

    // impeller window + impeller (spins when running)
    const c = Offset(37.5, 48);
    if (running) {
      // water swirling inside the pump head, feeding the outlet above
      canvas.drawCircle(c, 5, Paint()..color = _water.withValues(alpha: 0.85));
      canvas.drawLine(
        const Offset(35, 43),
        const Offset(35, 39.5),
        Paint()
          ..color = _water
          ..strokeWidth = 5,
      );
    }
    canvas.drawCircle(
      c,
      5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.7
        ..color = _metalMid,
    );
    canvas.drawCircle(c, 3, Paint()..color = _metalDark);
    final angle = t * 2 * math.pi;
    final blade = Paint()
      ..color = Colors.white
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 3; i++) {
      final a = angle + i * 2 * math.pi / 3;
      canvas.drawLine(c, c + Offset(math.cos(a), math.sin(a)) * 4.6, blade);
    }
    canvas.drawCircle(c, 1, Paint()..color = _metal);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PumpPainter old) =>
      old.color != color || old.spin != spin;
}

// ============================================================
// SOURCE (tank / sump / well)
// ============================================================

class SourceIcon extends StatelessWidget {
  /// 0-100, null = unknown (shows 65%)
  final double? levelPercent;
  final double size;

  /// true  = suction pipe + top flange (source feeding a pump)
  /// false = plain tank (sump fed by a valve from the side)
  final bool showInlet;

  const SourceIcon({
    super.key,
    this.levelPercent,
    this.size = 70,
    this.showInlet = true,
  });

  @override
  Widget build(BuildContext context) {
    final pct = ((levelPercent ?? 65) / 100).clamp(0.0, 1.0);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: pct),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) =>
            CustomPaint(painter: _SourcePainter(v, showInlet: showInlet)),
      ),
    );
  }
}

class _SourcePainter extends CustomPainter {
  final double level; // 0..1
  final bool showInlet;
  _SourcePainter(this.level, {this.showInlet = true});

  static const Color _wall = Color(0xFFD1D5DB);
  static const Color _waterTop = Color(0xFF93C5FD);
  static const Color _water = Color(0xFF3B82F6);
  static const Color _waterDeep = Color(0xFF1D4ED8);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    _fit(canvas, size);

    const l = 17.0, r = 53.0, top = 40.0, bottom = 64.0, ry = 4.0;
    final body = Path()
      ..moveTo(l, top)
      ..lineTo(l, bottom)
      ..arcToPoint(const Offset(r, bottom),
          radius: const Radius.elliptical((r - l) / 2, ry), clockwise: false)
      ..lineTo(r, top)
      ..close();

    // ---- tank wall ----
    canvas.drawPath(
      body,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF3F4F6), _wall, Color(0xFF9CA3AF)],
          stops: [0, .5, 1],
        ).createShader(const Rect.fromLTRB(l, top, r, bottom + ry)),
    );

    // ---- water ----
    final wy = bottom - (bottom - top) * level;
    canvas.save();
    canvas.clipPath(body);
    canvas.drawRect(
      Rect.fromLTRB(l, wy, r, bottom + ry),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_water, _waterDeep],
        ).createShader(Rect.fromLTRB(l, wy, r, bottom + ry)),
    );
    canvas.restore();
    if (level > 0.02) {
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset((l + r) / 2, wy), width: r - l, height: ry * 2),
        Paint()..color = _waterTop,
      );
    }

    // ---- suction pipe inside the tank (only for pump sources) ----
    if (showInlet) {
      final pipe = Rect.fromLTRB(32, 32, 38, bottom - 4);
      canvas.drawRect(pipe, _metalGrad(pipe));
      canvas.drawRect(pipe, _edge);
    }

    // ---- top rim (opening) ----
    final rim = Rect.fromCenter(
        center: Offset((l + r) / 2, top), width: r - l, height: ry * 2);
    canvas.drawOval(rim, Paint()..color = const Color(0xFF6B7280));
    canvas.drawOval(rim.deflate(1.6), Paint()..color = const Color(0xFF374151));
    canvas.drawOval(
      rim,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _metalDark,
    );

    // ---- pipe over the rim so it goes "into" the opening ----
    if (showInlet) {
      const pipeTop = Rect.fromLTRB(32, 32, 38, top + 1);
      canvas.drawRect(pipeTop, _metalGrad(pipeTop));
      canvas.drawRect(pipeTop, _edge);
    }

    // ---- outline ----
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _metalDark,
    );

    // ---- top flange (pipe drop from the main line connects here) ----
    if (showInlet) _topFlange(canvas);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SourcePainter old) =>
      old.level != level || old.showInlet != showInlet;
}