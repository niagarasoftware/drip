import 'package:flutter/material.dart';

class PipeClock extends StatefulWidget {
  final Widget Function(BuildContext, Animation<double>) builder;
  const PipeClock({super.key, required this.builder});

  @override
  State<PipeClock> createState() => _PipeClockState();
}

class _PipeClockState extends State<PipeClock>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _c);
}