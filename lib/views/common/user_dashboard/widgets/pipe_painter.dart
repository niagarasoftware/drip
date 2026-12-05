import 'package:flutter/material.dart';

/// y of the main line inside a tile.
const double kPortY = 22;

/// y where the drop enters the valve body.
const double kDropY = 45;

/// Colours
const Color kFertGreen = Color(0xFF43A047);
const Color kDirtyBrown = Color(0xFF8B5A2B);
const Color kWaterBlue = Color(0xFF2196F3);
const Color kFaultRed = Color(0xFFE53935);

/// Pipe colours (light theme)
const Color kPipeWall = Color(0xFFCBD5E1);     // outer wall (light slate)
const Color kPipeIdle = Color(0xFFF1F5F9);     // inside when no water
const Color kFittingDark = Color(0xFF94A3B8);  // fitting outline

// ---- filter geometry (tile-local) ----
const double kFilterInY = 34;
const double kFilterOutY = 82;
const double kManifoldY = 94;
const double kDrainX = 8;
const double kDrainTopY = 42;
const double kDrainEndY = 86;
const double kRiserInset = 6;

enum PipeFlow { none, idle, flowing, fault }

/// A free-form pipe through [points] (e.g. valve outlet -> sump).
class PipeRun {
  final List<Offset> points;
  final PipeFlow flow;
  final Color? color;
  const PipeRun({required this.points, required this.flow, this.color});
}

// ============================================================
// fertilizer loop
// ============================================================
class FertInject {
  final double fromX, fromY, jogY, toX;
  final PipeFlow flow;
  const FertInject({
    required this.fromX,
    required this.fromY,
    required this.jogY,
    required this.toX,
    required this.flow,
  });
}

class FertLoop {
  final double inX, pumpTop, pumpBottom, bendX, bendY, lineY, outX;
  final List<FertInject> injects;
  final PipeFlow suction, loop;
  final Color? loopColor;

  const FertLoop({
    required this.inX,
    required this.pumpTop,
    required this.pumpBottom,
    required this.bendX,
    required this.bendY,
    required this.lineY,
    required this.outX,
    required this.injects,
    required this.suction,
    required this.loop,
    this.loopColor,
  });
}

// ============================================================
// filter
// ============================================================
class FilterPart {
  final bool first, last, backwash;
  final PipeFlow inlet, outlet, manifold, drain;

  const FilterPart({
    required this.first,
    required this.last,
    required this.backwash,
    required this.inlet,
    required this.outlet,
    required this.manifold,
    required this.drain,
  });
}

// ============================================================
// spec
// ============================================================
class PipeSpec {
  final bool left, right, up, down;
  final double portY;
  final double? dropTo;
  final double? dropX;      // drop x (null = tile centre)
  final PipeFlow? dropFlow;
  final List<double> taps;
  final double tapTop;
  final PipeFlow flow;
  final Color? color;
  final FertLoop? loop;
  final FilterPart? filter;
  final List<PipeRun> runs;

  /// Optional flow for each half of the main line (null = [flow]).
  /// e.g. last open valve: left half flowing, right half idle.
  final PipeFlow? leftFlow;
  final PipeFlow? rightFlow;

  /// Water in the drop moves UP into the main line (source riser).
  final bool dropUp;

  /// Tile sits in a right-to-left row of the snake layout (set by
  /// PipeLineLayout). Simple tiles draw their pipes mirrored; tiles with a
  /// fert loop / filter / free runs only reverse the main line, because
  /// their widgets are not mirrored.
  final bool mirrored;

  const PipeSpec({
    this.left = true,
    this.right = true,
    this.up = false,
    this.down = false,
    this.portY = kPortY,
    this.dropTo,
    this.dropX,
    this.dropFlow,
    this.taps = const [],
    this.tapTop = kDropY,
    this.flow = PipeFlow.idle,
    this.color,
    this.loop,
    this.filter,
    this.runs = const [],
    this.leftFlow,
    this.rightFlow,
    this.dropUp = false,
    this.mirrored = false,
  });

  PipeSpec copyWith({
    PipeFlow? flow,
    PipeFlow? dropFlow,
    Color? color,
    bool? left,
    bool? right,
    bool? up,
    bool? down,
    double? dropTo,
    double? dropX,
    FertLoop? loop,
    FilterPart? filter,
    List<PipeRun>? runs,
    PipeFlow? leftFlow,
    PipeFlow? rightFlow,
    bool? dropUp,
    bool? mirrored,
  }) =>
      PipeSpec(
        left: left ?? this.left,
        right: right ?? this.right,
        up: up ?? this.up,
        down: down ?? this.down,
        portY: portY,
        dropTo: dropTo ?? this.dropTo,
        dropX: dropX ?? this.dropX,
        dropFlow: dropFlow ?? this.dropFlow,
        taps: taps,
        tapTop: tapTop,
        flow: flow ?? this.flow,
        color: color ?? this.color,
        loop: loop ?? this.loop,
        filter: filter ?? this.filter,
        runs: runs ?? this.runs,
        leftFlow: leftFlow ?? this.leftFlow,
        rightFlow: rightFlow ?? this.rightFlow,
        dropUp: dropUp ?? this.dropUp,
        mirrored: mirrored ?? this.mirrored,
      );

  /// Only plain pipe tiles can be drawn fully mirrored.
  bool get isSimple => loop == null && filter == null && runs.isEmpty;

  /// Flow leaving the right edge of the tile (used by the row elbow).
  PipeFlow get outFlow => rightFlow ?? flow;
}

// ============================================================
// painter
// ============================================================
class PipePainter extends CustomPainter {
  final PipeSpec spec;
  final Animation<double>? clock;

  PipePainter(this.spec, {this.clock}) : super(repaint: clock);

  static Color fillFor(PipeFlow f, Color? c) {
    switch (f) {
      case PipeFlow.flowing:
        return c ?? kWaterBlue;
      case PipeFlow.fault:
        return kFaultRed;
      case PipeFlow.idle:
        return kPipeIdle; // light inside when no water
      case PipeFlow.none:
        return Colors.transparent;
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (spec.flow == PipeFlow.none) return;

    // right-to-left row: flip plain tiles, so water runs right -> left
    final flipAll = spec.mirrored && spec.isSimple;
    // complex tiles in a right-to-left row: only the main line is reversed
    final revMain = spec.mirrored && !spec.isSimple;
    if (flipAll) {
      canvas.save();
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }

    final w = size.width;
    final cx = w / 2;
    final dx = spec.dropX ?? cx;
    final y = spec.portY;

    // ---- free-form runs (valve -> sump, ...) ----
    for (final r in spec.runs) {
      if (r.points.length < 2) continue;
      final p = Path()..moveTo(r.points.first.dx, r.points.first.dy);
      for (final pt in r.points.skip(1)) {
        p.lineTo(pt.dx, pt.dy);
      }
      paintPipe(canvas, p, r.flow, r.color, clock);
      _fitting(canvas, Rect.fromCenter(center: r.points.last, width: 5, height: 10));
    }

    // ---- fertilizer loop ----
    final loop = spec.loop;
    if (loop != null) {
      // suction: main line -> booster
      paintPipe(
        canvas,
        Path()
          ..moveTo(loop.inX, y)
          ..lineTo(loop.inX, loop.pumpTop),
        loop.suction,
        null,
        clock,
      );
      // booster -> fert line -> return riser -> main line
      paintPipe(
        canvas,
        Path()
          ..moveTo(loop.inX, loop.pumpBottom)
          ..lineTo(loop.inX, loop.bendY)
          ..lineTo(loop.bendX, loop.bendY)
          ..lineTo(loop.bendX, loop.lineY)
          ..lineTo(loop.outX, loop.lineY)
          ..lineTo(loop.outX, y),
        loop.loop,
        loop.loopColor,
        clock,
      );
      // channel injections
      for (final j in loop.injects) {
        paintPipe(
          canvas,
          Path()
            ..moveTo(j.fromX, j.fromY)
            ..lineTo(j.fromX, j.jogY)
            ..lineTo(j.toX, j.jogY)
            ..lineTo(j.toX, loop.lineY),
          j.flow,
          kFertGreen,
          clock,
        );
        _fitting(canvas,
            Rect.fromCenter(center: Offset(j.toX, loop.lineY), width: 9, height: 9));
      }
    }

    // ---- filter ----
    final f = spec.filter;
    if (f != null) {
      // inlet: main line -> filter top
      paintPipe(canvas, Path()..moveTo(cx, y)..lineTo(cx, kFilterInY),
          f.inlet, null, clock);

      // outlet: down normally, UP during backwash
      final out = f.backwash
          ? (Path()..moveTo(cx, kManifoldY)..lineTo(cx, kFilterOutY))
          : (Path()..moveTo(cx, kFilterOutY)..lineTo(cx, kManifoldY));
      paintPipe(canvas, out, f.outlet, null, clock);

      // outlet manifold (+ riser on the last filter)
      final riserX = w - kRiserInset;
      final m = Path()..moveTo(f.first ? cx : 0, kManifoldY);
      if (f.last) {
        m
          ..lineTo(riserX, kManifoldY)
          ..lineTo(riserX, y)
          ..lineTo(w, y);
      } else {
        m.lineTo(w, kManifoldY);
      }
      paintPipe(canvas, m, f.manifold, null, clock);

      // drain while backwashing
      if (f.backwash) {
        paintPipe(
          canvas,
          Path()
            ..moveTo(cx - 11, kDrainTopY)
            ..lineTo(kDrainX, kDrainTopY)
            ..lineTo(kDrainX, kDrainEndY),
          f.drain,
          kDirtyBrown,
          clock,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
                center: const Offset(kDrainX, kDrainEndY + 2), width: 10, height: 4),
            const Radius.circular(1),
          ),
          Paint()..color = kFittingDark,
        );
      }

      _fitting(canvas,
          Rect.fromCenter(center: Offset(cx, kManifoldY), width: 10, height: 10));
      if (f.last) {
        _fitting(canvas,
            Rect.fromCenter(center: Offset(riserX, y), width: 11, height: 11));
      }
    }

    // ---- drop (valves / pumps / sources) ----
    if (spec.dropTo != null) {
      // path direction = direction the water dashes move
      final drop = spec.dropUp
          ? (Path()
        ..moveTo(dx, spec.dropTo!)
        ..lineTo(dx, y))
          : (Path()
        ..moveTo(dx, y)
        ..lineTo(dx, spec.dropTo!));
      paintPipe(
        canvas,
        drop,
        spec.dropFlow ?? spec.flow,
        spec.color,
        clock,
      );
    }

    // ---- main line ----
    // Each half can have its own flow (last open valve: water stops at
    // its drop). Same flow -> one path, so the dashes run on unbroken.
    // "left"/"right" in the spec mean upstream/downstream; in a reversed
    // complex tile upstream is on the visual right.
    final lf = spec.leftFlow ?? spec.flow;
    final rf = spec.rightFlow ?? spec.flow;
    Path seg(double a, double b) => Path()
      ..moveTo(a, y)
      ..lineTo(b, y);
    final upPath = spec.left ? (revMain ? seg(w, cx) : seg(0, cx)) : null;
    final downPath = spec.right ? (revMain ? seg(cx, 0) : seg(cx, w)) : null;
    if (upPath != null && downPath != null && lf == rf) {
      paintPipe(canvas, Path()..addPath(upPath, Offset.zero)..addPath(downPath, Offset.zero),
          lf, spec.color, clock);
    } else {
      if (upPath != null) paintPipe(canvas, upPath, lf, spec.color, clock);
      if (downPath != null) paintPipe(canvas, downPath, rf, spec.color, clock);
    }

    final path = Path();
    if (spec.up) {
      path.moveTo(cx, y);
      path.lineTo(cx, 0);
    }
    if (spec.down) {
      path.moveTo(cx, y);
      path.lineTo(cx, size.height);
    }
    for (final x in spec.taps) {
      path.moveTo(x, y);
      path.lineTo(x, spec.tapTop);
    }
    paintPipe(canvas, path, spec.flow, spec.color, clock);

    // ---- fittings: small joints (same size as the fertilizer injections) ----
    const double j = 9; // joint size

    if (spec.dropTo != null) {
      // where the drop leaves the main line (pump / valve / source)
      _fitting(canvas, Rect.fromCenter(center: Offset(dx, y), width: j, height: j));
    } else if (f != null) {
      // filter inlet tee
      _fitting(canvas, Rect.fromCenter(center: Offset(cx, y), width: j, height: j));
    }
    if (loop != null) {
      _fitting(canvas, Rect.fromCenter(center: Offset(loop.inX, y), width: j, height: j));
      _fitting(canvas, Rect.fromCenter(center: Offset(loop.outX, y), width: j, height: j));
    }

    if (flipAll) canvas.restore();
  }

  /// Light metal fitting (tees, collars, joints).
  static void _fitting(Canvas canvas, Rect r) {
    final rr = RRect.fromRectAndRadius(r, const Radius.circular(2));
    canvas.drawRRect(
      rr,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF8FAFC), Color(0xFFE2E8F0), Color(0xFFCBD5E1)],
          stops: [0, .5, 1],
        ).createShader(r),
    );
    canvas.drawRRect(
      rr,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = kFittingDark,
    );
  }

  /// Draws one pipe: light wall + coloured inside + moving dashes when flowing.
  static void paintPipe(Canvas canvas, Path path, PipeFlow flow, Color? color,
      Animation<double>? clock) {
    if (flow == PipeFlow.none) return;

    // outer wall
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeJoin = StrokeJoin.round
        ..color = kPipeWall,
    );

    // inside (water / idle / fault)
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeJoin = StrokeJoin.round
        ..color = fillFor(flow, color),
    );

    // moving dashes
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