import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'line_node.dart';
import 'pipe_painter.dart';

/// Lays the line out as a snake:
///
///   row 1:  [A]→[B]→[C]→[D] ─┐
///   row 2:  ┌─ [H]←[G]←[F]←[E]┘
///   row 3:  └→ [I]→[J] ...
///
/// Even rows run left -> right, odd rows right -> left (tiles reversed,
/// pipes mirrored – icons and text are NOT mirrored). Each row starts
/// under the end of the row above and joins it with a short U-turn,
/// instead of a long pipe back across the screen.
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
    final widths = [
      for (final r in rows) r.fold<double>(0, (s, n) => s + n.cols * kTileW)
    ];

    // Each row starts right where the row above ended, so the turn pipe
    // is short:
    //  * right-to-left row: its right edge sits under the end of the row
    //    above (moved left only as far as it has to, to fit)
    //  * left-to-right row: its left edge sits under the end of the row
    //    above (moved left only if it would run past maxWidth)
    final lefts = <double>[];
    for (int r = 0; r < rows.length; r++) {
      final used = widths[r];
      if (r == 0) {
        lefts.add(0);
      } else if (r.isOdd) {
        final prevRight = lefts[r - 1] + widths[r - 1];
        final right = math.max(prevRight, used);
        lefts.add(right - used);
      } else {
        final prevLeft = lefts[r - 1];
        lefts.add(math.max(0.0, math.min(prevLeft, maxWidth - used)));
      }
    }

    return Padding(
      padding: const EdgeInsets.only(left: 14, top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (int r = 0; r < rows.length; r++)
            _SnakeRow(
              nodes: rows[r],
              clock: clock,
              left: lefts[r],
              usedW: widths[r],
              reversed: r.isOdd,
              // where the next row starts (its first tile's outer edge)
              nextEntryX: r + 1 < rows.length
                  ? (r.isOdd
                  ? lefts[r + 1] // next runs left -> right
                  : lefts[r + 1] + widths[r + 1]) // next runs right -> left
                  : null,
            ),
        ],
      ),
    );
  }
}

class _SnakeRow extends StatelessWidget {
  final List<LineNode> nodes; // in flow order (upstream first)
  final Animation<double> clock;
  final double left, usedW;
  final bool reversed; // right -> left
  final double? nextEntryX; // null = last row

  const _SnakeRow({
    required this.nodes,
    required this.clock,
    required this.left,
    required this.usedW,
    required this.reversed,
    required this.nextEntryX,
  });

  /// Same node, pipes drawn for a right-to-left row.
  LineNode _mirror(LineNode n) => LineNode(
    child: n.child,
    cols: n.cols,
    height: n.height,
    overPipe: n.overPipe,
    spec: n.spec.copyWith(mirrored: true),
  );

  @override
  Widget build(BuildContext context) {
    final rowH = nodes.fold<double>(0, (m, n) => math.max(m, n.height));
    final last = nodes.last.spec; // most downstream tile of this row
    final continues =
        nextEntryX != null && last.flow != PipeFlow.none && last.right;

    // tiles in screen order (left -> right)
    final shown = reversed ? nodes.reversed.map(_mirror).toList() : nodes;

    const out = 8.0;
    final exitX = reversed ? left : left + usedW;
    final turnX = reversed
        ? math.min(exitX, nextEntryX ?? exitX) - out
        : math.max(exitX, nextEntryX ?? exitX) + out;

    return CustomPaint(
      foregroundPainter: continues
          ? _TurnPainter(
        exitX: exitX,
        turnX: turnX,
        entryX: nextEntryX!,
        rowH: rowH,
        portY: last.portY,
        flow: last.outFlow,
        color: last.color,
        clock: clock,
      )
          : null,
      child: Padding(
        padding: EdgeInsets.only(left: left),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final n in shown)
              PipeTile(node: n, clock: clock, rowHeight: rowH),
          ],
        ),
      ),
    );
  }
}

/// U-turn from the end of one row into the start of the next:
/// out along this row's port line to [turnX], down, then in to [entryX].
class _TurnPainter extends CustomPainter {
  final double exitX, turnX, entryX, rowH, portY;
  final PipeFlow flow;
  final Color? color;
  final Animation<double> clock;

  _TurnPainter({
    required this.exitX,
    required this.turnX,
    required this.entryX,
    required this.rowH,
    required this.portY,
    required this.flow,
    required this.color,
    required this.clock,
  }) : super(repaint: clock);

  @override
  void paint(Canvas canvas, Size size) {
    if (flow == PipeFlow.none) return;
    final nextY = rowH + portY;
    final path = Path()
      ..moveTo(exitX, portY)
      ..lineTo(turnX, portY)
      ..lineTo(turnX, nextY)
      ..lineTo(entryX, nextY);
    PipePainter.paintPipe(canvas, path, flow, color, clock);
  }

  @override
  bool shouldRepaint(_TurnPainter o) =>
      o.exitX != exitX ||
          o.turnX != turnX ||
          o.entryX != entryX ||
          o.rowH != rowH ||
          o.portY != portY ||
          o.flow != flow ||
          o.color != color;
}