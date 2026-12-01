import 'package:flutter/material.dart';

enum PipeFlow { none, idle, flowing, fault }

class PipeSpec {
  final bool left, right, up, down;
  final double portY;            // y of the main horizontal pipe in the tile
  final List<double> taps;       // x offsets of vertical stubs going UP (fert channels)
  final double tapTop;           // y where taps end
  final PipeFlow flow;
  final Color? color;            // override for flowing colour (e.g. fertilizer green)

  const PipeSpec({
    this.left = true,
    this.right = true,
    this.up = false,
    this.down = false,
    this.portY = 62,
    this.taps = const [],
    this.tapTop = 20,
    this.flow = PipeFlow.idle,
    this.color,
  });

  PipeSpec copyWith({PipeFlow? flow, Color? color, bool? left, bool? right}) =>
      PipeSpec(
        left: left ?? this.left,
        right: right ?? this.right,
        up: up,
        down: down,
        portY: portY,
        taps: taps,
        tapTop: tapTop,
        flow: flow ?? this.flow,
        color: color ?? this.color,
      );
}

class PipePainter extends CustomPainter {
  final PipeSpec spec;
  final Animation<double>? clock;
  PipePainter(this.spec, {this.clock}) : super(repaint: clock);

  static Color fillFor(PipeFlow f, Color? c) {
    switch (f) {
      case PipeFlow.flowing: return c ?? const Color(0xFF2196F3);
      case PipeFlow.fault:   return const Color(0xFFE53935);
      case PipeFlow.idle:    return const Color(0xFFBDBDBD);
      case PipeFlow.none:    return Colors.transparent;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (spec.flow == PipeFlow.none) return;
    final cx = size.width / 2;
    final y = spec.portY;

    final path = Path();
    if (spec.left)  { path.moveTo(0, y);  path.lineTo(cx, y); }
    if (spec.right) { path.moveTo(cx, y); path.lineTo(size.width, y); }
    if (spec.up)    { path.moveTo(cx, y); path.lineTo(cx, 0); }
    if (spec.down)  { path.moveTo(cx, y); path.lineTo(cx, size.height); }
    for (final x in spec.taps) {
      path.moveTo(x, y);
      path.lineTo(x, spec.tapTop);
    }

    paintPipe(canvas, path, spec.flow, spec.color, clock);
  }

  /// Shared by tiles and row connectors.
  static void paintPipe(Canvas canvas, Path path, PipeFlow flow, Color? color,
      Animation<double>? clock) {
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = Colors.grey.shade600,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..color = fillFor(flow, color),
    );

    if (flow == PipeFlow.flowing && clock != null) {
      final phase = clock.value * 12;
      final dash = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = Colors.white.withValues(alpha: 0.7);
      for (final m in path.computeMetrics()) {
        for (double d = -12 + phase; d < m.length; d += 12) {
          final s = d.clamp(0.0, m.length).toDouble();
          final e = (d + 4).clamp(0.0, m.length).toDouble();
          if (e > s) canvas.drawPath(m.extractPath(s, e), dash);
        }
      }
    }
  }

  @override
  bool shouldRepaint(PipePainter old) => old.spec != spec;
}