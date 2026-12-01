import 'package:flutter/material.dart';
import 'pipe_painter.dart';

class FlowCtx {
  bool alive = false;     // is water reaching this point?
  bool fault = false;     // stays red after a fault
  FlowCtx();
}

/// Pump: ON starts flow, OFF stops it.
PipeSpec resolvePump(FlowCtx ctx, {required bool isOn, required bool hasFault}) {
  if (hasFault) {
    ctx.fault = true;
    ctx.alive = false;
  } else {
    ctx.alive = isOn;
  }
  return PipeSpec(flow: _flow(ctx));
}

/// Source tank (no pump): pipe is idle unless something upstream is alive.
PipeSpec resolveSource(FlowCtx ctx) => PipeSpec(flow: _flow(ctx));

/// Filter: passes flow when on/cleaning, fault on high differential pressure.
PipeSpec resolveFilter(FlowCtx ctx, {required bool passes, required bool dpFault}) {
  if (dpFault) ctx.fault = true;
  if (!passes) ctx.alive = false;
  return PipeSpec(flow: _flow(ctx));
}

/// Valve: open keeps flow alive downstream; closed cuts it AFTER this tile.
PipeSpec resolveValve(FlowCtx ctx, {required bool isOpen, required bool pressureFault}) {
  final incoming = _flow(ctx);          // pipe before the valve
  if (pressureFault) ctx.fault = true;
  if (!isOpen) ctx.alive = false;
  return PipeSpec(flow: pressureFault ? PipeFlow.fault : incoming);
}

/// Pass-through sensor (pressure / water meter / etc).
PipeSpec resolveSensor(FlowCtx ctx, {bool fault = false}) {
  if (fault) ctx.fault = true;
  return PipeSpec(flow: _flow(ctx));
}

/// Fertilizer site: main pipe follows ctx, channel stubs go green when ON.
PipeSpec resolveFertSite(
    FlowCtx ctx, {
      required List<bool> channelOn,
      required double tileW,
    }) {
  final taps = <double>[];
  // booster takes column 0, channels follow
  for (int i = 0; i < channelOn.length; i++) {
    taps.add(tileW * (i + 1) + tileW / 2);
  }
  final anyOn = channelOn.any((e) => e);
  return PipeSpec(
    flow: _flow(ctx),
    taps: taps,
    color: (anyOn && ctx.alive) ? const Color(0xFF43A047) : null,
  );
}

PipeFlow _flow(FlowCtx c) {
  if (c.fault) return PipeFlow.fault;
  return c.alive ? PipeFlow.flowing : PipeFlow.idle;
}