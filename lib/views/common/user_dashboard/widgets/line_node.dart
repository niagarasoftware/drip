import 'package:flutter/material.dart';
import 'pipe_painter.dart';

const double kTileW = 67;
const double kTileH = 120;

class LineNode {
  final Widget child;      // device widget with TRANSPARENT image, no pipe in it
  final int cols;          // how many 67px columns it occupies (fert site > 1)
  final PipeSpec spec;
  const LineNode({required this.child, required this.spec, this.cols = 1});
}

class PipeTile extends StatelessWidget {
  final LineNode node;
  final Animation<double> clock;
  const PipeTile({super.key, required this.node, required this.clock});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: node.cols * kTileW,
      height: kTileH,
      child: Stack(
        children: [
          Positioned.fill(
            child: RepaintBoundary(
              child: CustomPaint(painter: PipePainter(node.spec, clock: clock)),
            ),
          ),
          Positioned.fill(child: node.child),
        ],
      ),
    );
  }
}