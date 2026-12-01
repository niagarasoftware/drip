import 'package:flutter/material.dart';
import 'line_node.dart';
import 'pipe_painter.dart';

class PipeLineLayout extends StatelessWidget {
  final List<LineNode> nodes;
  final Animation<double> clock;
  final double maxWidth;

  const PipeLineLayout({
    super.key,
    required this.nodes,
    required this.clock,
    required this.maxWidth,
  });

  List<List<LineNode>> _rows() {
    final rows = <List<LineNode>>[];
    var cur = <LineNode>[];
    double used = 0;
    for (final n in nodes) {
      final w = n.cols * kTileW;
      if (cur.isNotEmpty && used + w > maxWidth) {
        rows.add(cur);
        cur = [];
        used = 0;
      }
      cur.add(n);
      used += w;
    }
    if (cur.isNotEmpty) rows.add(cur);
    return rows;
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows();
    return Padding(
      padding: const EdgeInsets.only(left: 14, top: 8), // room for elbow on the left
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int r = 0; r < rows.length; r++)
            _RowWithElbow(
              nodes: rows[r],
              clock: clock,
              isLast: r == rows.length - 1,
            ),
        ],
      ),
    );
  }
}

class _RowWithElbow extends StatelessWidget {
  final List<LineNode> nodes;
  final Animation<double> clock;
  final bool isLast;
  const _RowWithElbow({
    required this.nodes,
    required this.clock,
    required this.isLast,
  });

  @override
  Widget build(BuildContext context) {
    final usedW = nodes.fold<double>(0, (s, n) => s + n.cols * kTileW);
    final last = nodes.last.spec;

    return CustomPaint(
      foregroundPainter: isLast
          ? null
          : _ElbowPainter(
        usedW: usedW,
        portY: last.portY,
        flow: last.flow,
        color: last.color,
        clock: clock,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final n in nodes) PipeTile(node: n, clock: clock)],
      ),
    );
  }
}

/// Draws: end of this row -> right 8 -> down to the gap -> left across ->
/// down -> into the first tile of the next row at the same portY.
class _ElbowPainter extends CustomPainter {
  final double usedW, portY;
  final PipeFlow flow;
  final Color? color;
  final Animation<double> clock;

  _ElbowPainter({
    required this.usedW,
    required this.portY,
    required this.flow,
    required this.color,
    required this.clock,
  }) : super(repaint: clock);

  @override
  void paint(Canvas canvas, Size size) {
    if (flow == PipeFlow.none) return;
    const out = 8.0;
    const gapY = kTileH - 4;           // horizontal return run near row bottom
    final path = Path()
      ..moveTo(usedW, portY)
      ..lineTo(usedW + out, portY)
      ..lineTo(usedW + out, gapY)
      ..lineTo(-out, gapY)
      ..lineTo(-out, kTileH + portY)
      ..lineTo(0, kTileH + portY);
    PipePainter.paintPipe(canvas, path, flow, color, clock);
  }

  @override
  bool shouldRepaint(_ElbowPainter o) =>
      o.usedW != usedW || o.flow != flow || o.color != color || o.portY != portY;
}