import 'package:flutter/material.dart';

import 'pipe_painter.dart';

const double kTileW = 67;
const double kTileH = 120;

class LineNode {
  final Widget child;
  final int cols;
  final PipeSpec spec;
  final double height;

  /// true = device is drawn OVER the pipe (inline sensors).
  final bool overPipe;

  const LineNode({
    required this.child,
    required this.spec,
    this.cols = 1,
    this.height = kTileH,
    this.overPipe = false,
  });
}

class PipeTile extends StatelessWidget {
  final LineNode node;
  final Animation<double> clock;
  final double? rowHeight;

  const PipeTile({
    super.key,
    required this.node,
    required this.clock,
    this.rowHeight,
  });

  @override
  Widget build(BuildContext context) {
    final device = Positioned(
      left: 0,
      right: 0,
      top: 0,
      height: node.height,
      child: node.child,
    );

    final pipe = Positioned.fill(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: CustomPaint(painter: PipePainter(node.spec, clock: clock)),
        ),
      ),
    );

    return SizedBox(
      width: node.cols * kTileW,
      height: rowHeight ?? node.height,
      child: Stack(
        children: node.overPipe ? [pipe, device] : [device, pipe],
      ),
    );
  }
}