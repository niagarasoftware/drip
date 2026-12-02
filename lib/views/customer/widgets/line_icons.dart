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

class _PumpPainter extends CustomPainter {
  final Color color;
  final Animation<double>? spin;
  _PumpPainter(this.color, {this.spin}) : super(repaint: spin);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    _fit(canvas, size);

    final dark = Color.lerp(color, Colors.black, 0.4)!;
    final light = Color.lerp(color, Colors.white, 0.45)!;

    // outlet stub + top flange
    const stub = Rect.fromLTRB(31, 32, 39, 37);
    canvas.drawRect(stub, _metalGrad(stub));
    canvas.drawRect(stub, _edge);
    _topFlange(canvas);

    // pump head (status colour)
    final head = RRect.fromLTRBR(22, 36, 48, 46, const Radius.circular(3));
    canvas.drawRRect(
      head,
      Paint()
        ..shader = LinearGradient(
          colors: [light, color, dark],
          stops: const [0, .5, 1],
        ).createShader(head.outerRect),
    );
    canvas.drawRRect(
      head,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = dark,
    );

    // motor with cooling fins
    final motor = RRect.fromLTRBR(24, 46, 46, 63, const Radius.circular(2));
    canvas.drawRRect(motor, _metalGrad(motor.outerRect));
    canvas.drawRRect(motor, _edge);
    final fin = Paint()
      ..color = _metalDark.withValues(alpha: 0.35)
      ..strokeWidth = 0.8;
    for (double x = 26.5; x <= 43.5; x += 2.8) {
      canvas.drawLine(Offset(x, 48), Offset(x, 61), fin);
    }

    // fan cover + blades (spin when running)
    const c = Offset(35, 54.5);
    canvas.drawCircle(c, 6.2, Paint()..color = Colors.white);
    canvas.drawCircle(
      c,
      6.2,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = dark,
    );
    final angle = (spin?.value ?? 0) * 2 * math.pi;
    final blade = Paint()
      ..color = dark
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 3; i++) {
      final a = angle + i * 2 * math.pi / 3;
      canvas.drawLine(c, c + Offset(math.cos(a), math.sin(a)) * 4.6, blade);
    }
    canvas.drawCircle(c, 1.4, Paint()..color = _metalDark);

    // base plate
    final base = RRect.fromLTRBR(18, 63, 52, 67, const Radius.circular(1.5));
    canvas.drawRRect(base, Paint()..color = _metalDark);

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