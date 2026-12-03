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
          // progress badge – right of the body (the bonnet is on the left)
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

/// Inline Y-pattern irrigation valve on a vertical pipe (like the picture):
/// - big threaded end on top (from y = 28 – the pipe drop joins it directly)
///   and at the bottom, with a short outlet pipe; water shows while running;
/// - body with a stepped bonnet cast into it, pointing up-left:
///   cylinder -> cap flange -> larger cap -> knob, with red and green
///   solenoid wires coming out of the top of the knob.
/// Body and bonnet are tinted with the status colour (grey = default).
class _ValvePainter extends CustomPainter {
  final Color color;
  final Animation<double>? flow;

  _ValvePainter(this.color, {this.flow}) : super(repaint: flow);

  static const Color _water = Color(0xFF3B82F6);
  static const Color _pipe = Color(0xFFE5E7EB);
  static const Color _pipeEdge = Color(0xFF9CA3AF);
  static const Color _wireRed = Color(0xFFDC2626);
  static const Color _wireGreen = Color(0xFF16A34A);

  /// Bonnet direction (mirrored: up-left) and where it leaves the body.
  static const double _bonnetAngle = -32 * math.pi / 180;
  static const Offset _base = Offset(33, 47);

  @override
  void paint(Canvas canvas, Size size) {
    final s = math.min(size.width, size.height) / 70;
    canvas.save();
    canvas.translate((size.width - 70 * s) / 2, (size.height - 70 * s) / 2);
    canvas.scale(s);

    final dark = Color.lerp(color, Colors.black, 0.45)!;
    final mid = Color.lerp(color, Colors.black, 0.2)!;
    final light = Color.lerp(color, Colors.white, 0.4)!;
    final running = flow != null;
    final t = flow?.value ?? 0;

    Paint grad(Rect r, Color b, {bool vertical = false}) => Paint()
      ..shader = LinearGradient(
        begin: vertical ? Alignment.topCenter : Alignment.centerLeft,
        end: vertical ? Alignment.bottomCenter : Alignment.centerRight,
        colors: [
          Color.lerp(b, Colors.white, 0.4)!,
          b,
          Color.lerp(b, Colors.black, 0.45)!,
        ],
        stops: const [0, .45, 1],
      ).createShader(r);

    Paint outline([double w = 0.9]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeJoin = StrokeJoin.round
      ..color = dark;

    // ---- pipe stubs (light PVC); water inside while running ----
    void pipe(double top, double bottom) {
      final r = Rect.fromLTRB(32, top, 38, bottom);
      canvas.drawRect(
        r,
        Paint()
          ..shader = LinearGradient(
            colors: running
                ? const [Color(0xFFBFDBFE), Color(0xFF60A5FA), Color(0xFF2563EB)]
                : const [Colors.white, _pipe, Color(0xFFB8BEC6)],
            stops: const [0, .45, 1],
          ).createShader(r),
      );
      if (running) {
        canvas.save();
        canvas.clipRect(r);
        final dash = Paint()
          ..color = Colors.white.withValues(alpha: 0.85)
          ..strokeWidth = 1.4
          ..strokeCap = StrokeCap.round;
        for (double d = -5 + t * 5; d < bottom - top + 5; d += 5) {
          canvas.drawLine(Offset(35, top + d), Offset(35, top + d + 2), dash);
        }
        canvas.restore();
      }
      final e = Paint()
        ..color = _pipeEdge
        ..strokeWidth = 0.7;
      canvas.drawLine(Offset(32, top), Offset(32, bottom), e);
      canvas.drawLine(Offset(38, top), Offset(38, bottom), e);
    }

    pipe(62, 67); // short outlet pipe below the bottom thread
    // open end of the outlet pipe + drops while running
    final mouth =
    Rect.fromCenter(center: const Offset(35, 67), width: 6, height: 1.6);
    canvas.drawOval(
        mouth, Paint()..color = running ? _water : const Color(0xFFB8BEC6));
    canvas.drawOval(
      mouth,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6
        ..color = _pipeEdge,
    );
    if (running) {
      for (int i = 0; i < 3; i++) {
        final p = (t + i / 3) % 1.0;
        canvas.drawCircle(
          Offset(35 + (i - 1) * p * 4, 68.2 + p * 3),
          1.3 - p * 0.4,
          Paint()..color = _water.withValues(alpha: 1 - p),
        );
      }
    }

    // ---- body ----
    final body = RRect.fromLTRBR(30.5, 36, 42.5, 57.5, const Radius.circular(4));
    canvas.drawRRect(body, grad(body.outerRect, color));
    canvas.drawRRect(body, outline(1));
    canvas.drawLine(
      const Offset(40.4, 40),
      const Offset(40.4, 53.5),
      Paint()
        ..color = dark.withValues(alpha: 0.35)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );

    // ---- block on the right side, centre of the body (3 px corners) ----
    const tab = Rect.fromLTRB(41.7, 41.75, 47.5, 51.75);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        tab,
        topRight: const Radius.circular(3),
        bottomRight: const Radius.circular(3),
      ),
      grad(tab, color),
    );
    // outline the top, right and bottom only, so it joins the body seamlessly
    canvas.drawPath(
      Path()
        ..moveTo(42.5, tab.top)
        ..lineTo(tab.right - 3, tab.top)
        ..arcToPoint(Offset(tab.right, tab.top + 3),
            radius: const Radius.circular(3))
        ..lineTo(tab.right, tab.bottom - 3)
        ..arcToPoint(Offset(tab.right - 3, tab.bottom),
            radius: const Radius.circular(3))
        ..lineTo(42.5, tab.bottom),
      outline(1),
    );
    // light catching the top edge
    canvas.drawLine(
      Offset(43, tab.top + 1.1),
      Offset(tab.right - 3, tab.top + 1.1),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.45)
        ..strokeWidth = 0.8
        ..strokeCap = StrokeCap.round,
    );

    // ---- big threaded ends (the top one joins the pipe drop directly) ----
    void threaded(double top, double bottom, {required bool lipOnTop}) {
      final r = RRect.fromLTRBR(29.2, top, 40.8, bottom, const Radius.circular(1));
      canvas.drawRRect(r, grad(r.outerRect, mid));
      final thread = Paint()
        ..color = dark.withValues(alpha: 0.75)
        ..strokeWidth = 0.6;
      final threadLight = Paint()
        ..color = Colors.white.withValues(alpha: 0.3)
        ..strokeWidth = 0.4;
      for (double y = top + 1.2; y < bottom - 0.4; y += 1.2) {
        canvas.drawLine(Offset(29.4, y), Offset(40.6, y), thread);
        canvas.drawLine(Offset(29.4, y + 0.45), Offset(40.6, y + 0.45), threadLight);
      }
      canvas.drawRRect(r, outline(0.8));
      final lip = RRect.fromLTRBR(
        28.8,
        lipOnTop ? top : bottom - 1.6,
        41.2,
        lipOnTop ? top + 1.6 : bottom,
        const Radius.circular(0.8),
      );
      canvas.drawRRect(lip, grad(lip.outerRect, mid));
      canvas.drawRRect(lip, outline(0.7));
    }

    threaded(28, 36.5, lipOnTop: true); // inlet – pipe drop joins at y = 28
    threaded(55.5, 63, lipOnTop: false); // outlet

    // ---- bonnet (mirrored so local +x points up-left) ----
    canvas.save();
    canvas.translate(_base.dx, _base.dy);
    canvas.scale(-1, 1);
    canvas.rotate(_bonnetAngle);

    Paint side(Rect r, Color b) => grad(r, b, vertical: true);

    // a cylinder section from x0 to x1 with radius `half`, oval end face
    void cylinder(double x0, double x1, double half, Color b) {
      final r = Rect.fromLTRB(x0, -half, x1, half);
      canvas.drawRect(r, side(r, b));
      final e = outline(0.9);
      canvas.drawLine(Offset(x0, -half), Offset(x1, -half), e);
      canvas.drawLine(Offset(x0, half), Offset(x1, half), e);
      final f = Rect.fromCenter(
          center: Offset(x1, 0), width: half * 0.7, height: half * 2);
      canvas.drawOval(
        f,
        Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.2, -0.5),
            radius: 1.0,
            colors: [light, b, Color.lerp(b, Colors.black, 0.3)!],
            stops: const [0, .6, 1],
          ).createShader(f),
      );
      canvas.drawOval(f, outline(0.8));
    }

    // fillet – body and bonnet are one casting
    final fillet = Path()
      ..moveTo(4, -7.5)
      ..quadraticBezierTo(0.5, -7.5, -1, -10)
      ..lineTo(-4, -10)
      ..lineTo(-4, 10)
      ..lineTo(-1, 10)
      ..quadraticBezierTo(0.5, 7.5, 4, 7.5)
      ..close();
    canvas.drawPath(fillet, side(const Rect.fromLTRB(-4, -10, 4, 10), color));
    for (final sgn in const [-1.0, 1.0]) {
      canvas.drawPath(
        Path()
          ..moveTo(4, 7.5 * sgn)
          ..quadraticBezierTo(0.5, 7.5 * sgn, -1, 10 * sgn),
        outline(),
      );
    }

    // stepped bonnet
    const neck = Rect.fromLTRB(3.5, -7.5, 9, 7.5);
    canvas.drawRect(neck, side(neck, color));
    canvas.drawLine(const Offset(3.5, -7.5), const Offset(9, -7.5), outline());
    canvas.drawLine(const Offset(3.5, 7.5), const Offset(9, 7.5), outline());
    cylinder(9, 11.2, 8.6, mid); // cap flange
    cylinder(11.2, 16.5, 7.4, color); // cap
    cylinder(16.5, 18.2, 4.6, mid); // cap top ring
    cylinder(18.2, 21.5, 2.4, dark); // knob

    for (final y in const [-7.1, 7.1]) {
      canvas.drawCircle(Offset(11.4, y), 0.5, Paint()..color = dark);
    }
    // highlight along the top of the bonnet
    canvas.drawLine(
      const Offset(4, -5.4),
      const Offset(16, -5.4),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.4)
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );

    // ---- red and green solenoid wires out of the top of the knob ----
    Paint wire(Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round
      ..color = c;
    canvas.drawPath(
      Path()
        ..moveTo(21.6, -0.9)
        ..quadraticBezierTo(24.6, -1.4, 25.6, -4.8),
      wire(_wireRed),
    );
    canvas.drawPath(
      Path()
        ..moveTo(21.6, 0.9)
        ..quadraticBezierTo(25.8, 0.8, 27.4, -2.6),
      wire(_wireGreen),
    );
    // little connector tips on the wire ends
    final tip = Paint()..color = const Color(0xFFD1D5DB);
    canvas.drawCircle(const Offset(25.7, -5.2), 0.7, tip);
    canvas.drawCircle(const Offset(27.6, -3.0), 0.7, tip);

    canvas.restore(); // bonnet
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ValvePainter old) =>
      old.color != color || old.flow != flow;
}