import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Icon area: 70 x 44. The centre (y = 22) sits exactly on the main line.
const double kSensorIconH = 44;

class SensorIcon extends StatefulWidget {
  final String type;  // 'Pressure Sensor', 'Water Meter', 'Pressure Switch', ...
  final String value; // live value from MQTT
  final double maxPressure; // full scale of the pressure gauge (bar)

  const SensorIcon({
    super.key,
    required this.type,
    required this.value,
    this.maxPressure = 10,
  });

  @override
  State<SensorIcon> createState() => _SensorIconState();
}

class _SensorIconState extends State<SensorIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  double get _v => double.tryParse(widget.value) ?? 0;
  bool get _flowing => widget.type == 'Water Meter' && _v > 0;

  @override
  void initState() {
    super.initState();
    if (_flowing) _spin.repeat();
  }

  @override
  void didUpdateWidget(covariant SensorIcon old) {
    super.didUpdateWidget(old);
    if (_flowing && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!_flowing && _spin.isAnimating) {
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
    final t = widget.type;

    // ---- inline sensors (sit on the pipe) ----
    if (t == 'Pressure Sensor' || t == 'Water Meter' || t == 'Pressure Switch') {
      return SizedBox(
        width: 70,
        height: kSensorIconH,
        child: CustomPaint(
          painter: _InlineSensorPainter(
            type: t,
            value: _v,
            maxPressure: widget.maxPressure,
            spin: _flowing ? _spin : null,
          ),
        ),
      );
    }

    // ---- other sensors (not on the pipe): round icon ----
    final (IconData icon, Color color) = switch (t) {
      'CO2 Sensor' => (Icons.co2, const Color(0xFF0F766E)),
      'Humidity Sensor' => (Icons.water_drop_outlined, const Color(0xFF0284C7)),
      'Temperature Sensor' => (Icons.thermostat, const Color(0xFFEA580C)),
      'Soil Temperature Sensor' => (Icons.grass, const Color(0xFF92400E)),
      _ => (Icons.sensors, const Color(0xFF475569)),
    };

    return SizedBox(
      width: 70,
      height: kSensorIconH,
      child: Center(
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: 0.12),
            border: Border.all(color: color, width: 1.2),
          ),
          child: Icon(icon, size: 21, color: color),
        ),
      ),
    );
  }
}

class _InlineSensorPainter extends CustomPainter {
  final String type;
  final double value;
  final double maxPressure;
  final Animation<double>? spin;

  _InlineSensorPainter({
    required this.type,
    required this.value,
    required this.maxPressure,
    this.spin,
  }) : super(repaint: spin);

  static const _metal = Color(0xFF9CA3AF);
  static const _metalMid = Color(0xFF6B7280);
  static const _metalDark = Color(0xFF374151);
  static const Offset _c = Offset(35, 22);

  double _rad(double d) => d * math.pi / 180;

  Paint _metalGrad(Rect r) => Paint()
    ..shader = const LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [Color(0xFFE5E7EB), _metal, _metalMid],
      stops: [0, .45, 1],
    ).createShader(r);

  Paint get _edge => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8
    ..color = _metalDark;

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width / 70, size.height / kSensorIconH);
    canvas.save();
    canvas.translate(
        (size.width - 70 * s) / 2, (size.height - kSensorIconH * s) / 2);
    canvas.scale(s);

    // fittings where the pipe enters on both sides
    for (final r in [
      const Rect.fromLTRB(12, 16.5, 19, 27.5),
      const Rect.fromLTRB(51, 16.5, 58, 27.5),
    ]) {
      final rr = RRect.fromRectAndRadius(r, const Radius.circular(1.5));
      canvas.drawRRect(rr, _metalGrad(r));
      canvas.drawRRect(rr, _edge);
    }
    // body pipe between the fittings
    const conn = Rect.fromLTRB(19, 19, 51, 25);
    canvas.drawRect(conn, _metalGrad(conn));

    switch (type) {
      case 'Pressure Sensor':
        _pressureGauge(canvas);
        break;
      case 'Water Meter':
        _waterMeter(canvas);
        break;
      case 'Pressure Switch':
        _pressureSwitch(canvas);
        break;
    }

    canvas.restore();
  }

  // ---------- pressure gauge ----------
  void _pressureGauge(Canvas canvas) {
    final ring = Rect.fromCircle(center: _c, radius: 16);
    canvas.drawCircle(
      _c,
      16,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xFFD1D5DB), _metalMid, _metalDark],
          stops: [0.6, 0.85, 1],
        ).createShader(ring),
    );
    canvas.drawCircle(_c, 13, Paint()..color = Colors.white);

    // coloured scale: green / amber / red
    const segs = [
      [0.0, 0.6, Color(0xFF22C55E)],
      [0.6, 0.85, Color(0xFFF59E0B)],
      [0.85, 1.0, Color(0xFFDC2626)],
    ];
    final arcRect = Rect.fromCircle(center: _c, radius: 10.5);
    for (final sg in segs) {
      final a0 = sg[0] as double, a1 = sg[1] as double;
      canvas.drawArc(
        arcRect,
        _rad(150 + 240 * a0),
        _rad(240 * (a1 - a0)),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = sg[2] as Color,
      );
    }

    // ticks
    final tick = Paint()
      ..color = _metalMid
      ..strokeWidth = 0.8;
    for (int i = 0; i <= 8; i++) {
      final a = _rad(150 + 30.0 * i);
      final d = Offset(math.cos(a), math.sin(a));
      canvas.drawLine(_c + d * 7.6, _c + d * 9.2, tick);
    }

    // needle
    final frac =
    maxPressure <= 0 ? 0.0 : (value / maxPressure).clamp(0.0, 1.0);
    final a = _rad(150 + 240 * frac);
    canvas.drawLine(
      _c,
      _c + Offset(math.cos(a), math.sin(a)) * 9.5,
      Paint()
        ..color = const Color(0xFFDC2626)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(_c, 2, Paint()..color = _metalDark);
  }

  // ---------- water meter ----------
  void _waterMeter(Canvas canvas) {
    final flowing = spin != null;
    final body = RRect.fromLTRBR(17, 8, 53, 36, const Radius.circular(7));
    final base = flowing ? const Color(0xFF2563EB) : const Color(0xFF64748B);
    canvas.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(base, Colors.white, 0.4)!,
            base,
            Color.lerp(base, Colors.black, 0.35)!,
          ],
        ).createShader(body.outerRect),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = Color.lerp(base, Colors.black, 0.45)!,
    );

    // window + impeller
    canvas.drawCircle(_c, 9.5, Paint()..color = Colors.white);
    canvas.drawCircle(
      _c,
      9.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _metalDark,
    );
    final angle = (spin?.value ?? 0) * 2 * math.pi;
    final blade = Paint()
      ..color = flowing ? const Color(0xFF2563EB) : _metalMid
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 4; i++) {
      final a = angle + i * math.pi / 2;
      canvas.drawLine(_c, _c + Offset(math.cos(a), math.sin(a)) * 7, blade);
    }
    canvas.drawCircle(_c, 1.8, Paint()..color = _metalDark);
  }

  // ---------- pressure switch ----------
  void _pressureSwitch(Canvas canvas) {
    final low = value == 1; // "1" = Low (same as your old widget)
    final color = low ? const Color(0xFF22C55E) : const Color(0xFFDC2626);

    final body = RRect.fromLTRBR(24, 14, 46, 30, const Radius.circular(3));
    canvas.drawRRect(body, _metalGrad(body.outerRect));
    canvas.drawRRect(body, _edge);

    final cap = RRect.fromLTRBR(27, 2, 43, 14, const Radius.circular(2.5));
    canvas.drawRRect(
      cap,
      Paint()
        ..shader = LinearGradient(colors: [
          Color.lerp(color, Colors.white, 0.35)!,
          color,
          Color.lerp(color, Colors.black, 0.3)!,
        ]).createShader(cap.outerRect),
    );
    canvas.drawRRect(
      cap,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = Color.lerp(color, Colors.black, 0.45)!,
    );
    canvas.drawCircle(const Offset(35, 8), 2,
        Paint()..color = Colors.white.withValues(alpha: 0.85));
  }

  @override
  bool shouldRepaint(covariant _InlineSensorPainter old) =>
      old.type != type ||
          old.value != value ||
          old.maxPressure != maxPressure ||
          old.spin != spin;
}