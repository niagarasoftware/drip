import 'package:flutter/material.dart';

/// Runs the "water moving" animation and hands it to [builder].
class PipeClock extends StatefulWidget {
  final Widget Function(BuildContext context, Animation<double> clock) builder;
  const PipeClock({super.key, required this.builder});

  @override
  State<PipeClock> createState() => _PipeClockState();
}

class _PipeClockState extends State<PipeClock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _c);
}