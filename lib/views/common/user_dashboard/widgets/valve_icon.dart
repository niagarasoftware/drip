import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Colour for each valve status – matches the "Valve Status" legend.
/// TODO: check codes 6-9 against your controller.
Color valveStatusColor(int status) {
  switch (status) {
    case 1:
      return const Color(0xFF22C55E); // Running
    case 2:
      return const Color(0xFF3B82F6); // Completed
    case 3:
      return const Color(0xFFEAB308); // Pending
    case 4:
      return const Color(0xFFF97316); // Not open
    case 5:
      return const Color(0xFFDC2626); // Not closed
    case 6:
      return const Color(0xFF6D28D9); // On · Low pressure
    case 7:
      return const Color(0xFFEC4899); // Off · High pressure
    case 8:
      return const Color(0xFF9333EA); // On · Low lateral pressure
    case 9:
      return const Color(0xFF78350F); // Off · High lateral pressure
    default:
      return const Color(0xFF6B7280); // Default
  }
}

/// Statuses that show water flowing out of the valve.
const Set<int> kFlowingValveStatuses = {1};

class ValveIcon extends StatefulWidget {
  final int status;
  final int percent;
  final double size;

  const ValveIcon({
    super.key,
    required this.status,
    this.percent = 0,
    this.size = 70,
  });

  @override
  State<ValveIcon> createState() => _ValveIconState();
}

class _ValveIconState extends State<ValveIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  bool get _running => kFlowingValveStatuses.contains(widget.status);

  @override
  void initState() {
    super.initState();
    if (_running) _flow.repeat();
  }

  @override
  void didUpdateWidget(covariant ValveIcon old) {
    super.didUpdateWidget(old);
    if (_running && !_flow.isAnimating) {
      _flow.repeat();
    } else if (!_running && _flow.isAnimating) {
      _flow
        ..stop()
        ..reset();
    }
  }

  @override
  void dispose() {
    _flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = valveStatusColor(widget.status);

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: TweenAnimationBuilder<Color?>(
              tween: ColorTween(end: color),
              duration: const Duration(milliseconds: 400),
              builder: (_, c, __) => CustomPaint(
                painter: _ValvePainter(
                  c ?? color,
                  flow: _running ? _flow : null,
                ),
              ),
            ),
          ),
          // progress badge – beside the body, below the main line
          if (widget.percent > 0 && widget.percent < 100)
            Positioned(
              right: -2,
              top: 27,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.black87,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${widget.percent}%',
                  style: const TextStyle(
                    fontSize: 8,
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Upright valve (rotated 90°): inlet flange on top (pipe drop connects here),
/// outlet flange at the bottom, angled bonnet to the upper-left.
class _ValvePainter extends CustomPainter {
  final Color color;
  final Animation<double>? flow;

  _ValvePainter(this.color, {this.flow}) : super(repaint: flow);

  static const Color _water = Color(0xFF3B82F6);
  static const Color _waterDark = Color(0xFF1D4ED8);
  static const Color _metal = Color(0xFF9CA3AF);
  static const Color _metalMid = Color(0xFF6B7280);
  static const Color _metalDark = Color(0xFF374151);

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height) / 70;
    canvas.save();
    canvas.translate((size.width - 70 * s) / 2, (size.height - 70 * s) / 2);
    canvas.scale(s);

    final dark = Color.lerp(color, Colors.black, 0.4)!;
    final light = Color.lerp(color, Colors.white, 0.45)!;
    final running = flow != null;
    final t = flow?.value ?? 0;

    Paint metalGrad(Rect r) => Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFE5E7EB), _metal, _metalMid],
        stops: [0, .45, 1],
      ).createShader(r);

    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = _metalDark;

    // ---- flange (horizontal plate with 2 bolts) ----
    void flange(double top) {
      final f = RRect.fromLTRBR(26, top, 44, top + 4, const Radius.circular(1.2));
      canvas.drawRRect(f, metalGrad(f.outerRect));
      canvas.drawRRect(f, stroke);
      canvas.drawCircle(Offset(28.8, top + 2), 0.9, Paint()..color = _metalDark);
      canvas.drawCircle(Offset(41.2, top + 2), 0.9, Paint()..color = _metalDark);
    }

    // ---- top inlet: flange + stub (pipe drop meets the flange) ----
    final topStub = Rect.fromLTRB(31, 31, 39, 36);
    canvas.drawRect(topStub, metalGrad(topStub));
    canvas.drawRect(topStub, stroke);
    flange(28);

    // ---- bottom outlet: stub (water when running) + flange ----
    final botStub = Rect.fromLTRB(31, 56, 39, 61);
    canvas.drawRect(
      botStub,
      running ? (Paint()..color = _water) : metalGrad(botStub),
    );
    canvas.drawRect(
      botStub,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = running ? _waterDark : _metalDark,
    );
    if (running) {
      canvas.save();
      canvas.clipRect(botStub);
      final dash = Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round;
      for (double d = -5 + t * 5; d < 7; d += 5) {
        canvas.drawLine(Offset(35, 56 + d), Offset(35, 56 + d + 2), dash);
      }
      canvas.restore();
    }
    flange(61);

    // drops out of the bottom flange
    if (running) {
      for (int i = 0; i < 3; i++) {
        final p = (t + i / 3) % 1.0;
        canvas.drawCircle(
          Offset(35 + (i - 1) * p * 6, 65.5 + p * 6),
          1.6 - p * 0.5,
          Paint()..color = _water.withValues(alpha: 1 - p),
        );
      }
    }

    // ---- angled bonnet (up-left, like the old image) ----
    canvas.save();
    canvas.translate(35, 45);
    canvas.rotate(-55 * math.pi / 180);
    final bonnet = RRect.fromLTRBR(-5, -19, 5, -4, const Radius.circular(1.5));
    canvas.drawRRect(
      bonnet,
      Paint()
        ..shader = LinearGradient(
          colors: [light, color, dark],
          stops: const [0, .5, 1],
        ).createShader(bonnet.outerRect),
    );
    canvas.drawRRect(
      bonnet,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.9
        ..color = dark,
    );
    final nut = RRect.fromLTRBR(-7, -24, 7, -18.5, const Radius.circular(1.2));
    canvas.drawRRect(nut, Paint()..color = _metalDark);
    final nutLine = Paint()
      ..color = _metalMid
      ..strokeWidth = 0.7;
    canvas.drawLine(const Offset(-2.4, -24), const Offset(-2.4, -18.5), nutLine);
    canvas.drawLine(const Offset(2.4, -24), const Offset(2.4, -18.5), nutLine);
    canvas.restore();

    // ---- main body (upright, status colour) ----
    final bodyRect = Rect.fromLTRB(24, 34, 46, 58);
    canvas.drawOval(
      bodyRect,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.5),
          radius: 1.0,
          colors: [light, color, dark],
          stops: const [0, .55, 1],
        ).createShader(bodyRect),
    );
    canvas.drawOval(
      bodyRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = dark,
    );
    // shine
    canvas.drawArc(
      bodyRect.deflate(3.5),
      math.pi * 1.05,
      math.pi * 0.4,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.6),
    );
    // seam where the bonnet joins the body
    canvas.drawCircle(const Offset(35, 45), 2.2, Paint()..color = dark);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ValvePainter old) =>
      old.color != color || old.flow != flow;
}