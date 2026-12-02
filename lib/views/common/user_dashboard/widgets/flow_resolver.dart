import 'package:flutter/material.dart';
import 'package:oro_drip_irrigation/views/common/user_dashboard/widgets/pipe_painter.dart';

import '../../../customer/widgets/fert_layout.dart';

class FlowCtx {
  bool alive = false; // is water reaching this point?
  bool fault = false; // stays red after a fault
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

/// Source tank (no pump): idle unless something upstream is alive.
PipeSpec resolveSource(FlowCtx ctx) => PipeSpec(flow: _flow(ctx));

/// Filter: passes flow when on/cleaning, fault on high differential pressure.
PipeSpec resolveFilter(FlowCtx ctx, {required bool passes, required bool dpFault}) {
  if (dpFault) ctx.fault = true;
  if (!passes) ctx.alive = false;
  return PipeSpec(flow: _flow(ctx));
}

/// IN-SERIES valve (main valve): closed cuts flow AFTER this tile.
PipeSpec resolveValve(FlowCtx ctx, {required bool isOpen, required bool pressureFault}) {
  final incoming = _flow(ctx);
  if (pressureFault) ctx.fault = true;
  if (!isOpen) ctx.alive = false;
  return PipeSpec(flow: pressureFault ? PipeFlow.fault : incoming);
}

/// BRANCH valve (irrigation valves side by side): shows flow only when water
/// arrives AND it is open, but does NOT cut the header for the next valve.
/// Branch valve hanging under the main line.
/// [waterBeyond] = an open valve exists at or after this one, so the main
/// line in this tile still carries water.
PipeSpec resolveBranchValve(
    FlowCtx ctx, {
      required bool isOpen,
      required bool waterBeyond,
      bool fault = false,
    }) {
  if (fault || ctx.fault) {
    return const PipeSpec(
        flow: PipeFlow.fault, dropFlow: PipeFlow.fault, dropTo: kDropY);
  }
  final header =
  (ctx.alive && waterBeyond) ? PipeFlow.flowing : PipeFlow.idle;
  final drop = (ctx.alive && isOpen) ? PipeFlow.flowing : PipeFlow.idle;
  return PipeSpec(flow: header, dropFlow: drop, dropTo: kDropY);
}

/// Pass-through sensor (pressure / water meter / etc).
PipeSpec resolveSensor(FlowCtx ctx, {bool fault = false}) {
  if (fault) ctx.fault = true;
  return PipeSpec(flow: _flow(ctx));
}

/// Fertilizer site: main pipe follows ctx, channel stubs go green when ON.
/// [tapOffset] = width of anything drawn left of the booster (tank system).
/// Fertilizer site: main line follows ctx, one green drop to each channel tank.
/// Fertilizer site: booster sucks from the main line, pushes through the
/// fert line, channels inject, mixed water returns to the main line.
PipeSpec resolveFertSite(
    FlowCtx ctx, {
      required bool boosterOn,
      required List<bool> channelOn,
      double tapOffset = 0, // width of a tank system drawn left of the booster
      bool drawLoop = true,
    }) {
  final main = _flow(ctx);
  if (!drawLoop) return PipeSpec(flow: main);

  PipeFlow f(bool on) {
    if (ctx.fault) return PipeFlow.fault;
    return (ctx.alive && on) ? PipeFlow.flowing : PipeFlow.idle;
  }

  final injects = <FertInject>[
    for (int i = 0; i < channelOn.length; i++)
      FertInject(
        fromX: tapOffset + kBoosterW + kChannelW * i + kChannelW / 2,
        fromY: kFertShift + kInjectFromY,
        jogY: kFertShift + kInjectJogY,
        toX: tapOffset + kBoosterW + kChannelW * i + kSideX,
        flow: f(boosterOn && channelOn[i]),
      ),
  ];

  final mixing = boosterOn && ctx.alive && channelOn.any((e) => e);

  return PipeSpec(
    flow: main,
    loop: FertLoop(
      inX: tapOffset + kBoosterW / 2,
      pumpTop: kFertShift + kBoosterTop,
      pumpBottom: kFertShift + kBoosterBottom,
      bendX: tapOffset + kSideX,
      bendY: kFertShift + kBoosterJogY,
      lineY: kFertShift + kFertLineY,
      outX: tapOffset + kBoosterW + kChannelW * channelOn.length + kRiserGap / 2,
      injects: injects,
      suction: f(boosterOn),
      loop: f(boosterOn),
      loopColor: mixing ? kFertGreen : null,
    ),
  );
}

PipeFlow _flow(FlowCtx c) {
  if (c.fault) return PipeFlow.fault;
  return c.alive ? PipeFlow.flowing : PipeFlow.idle;
}

/// One filter of a filter station (filters work in parallel).
/// [anyFiltering] = at least one filter is passing water (it also feeds
/// the clean backwash water).
PipeSpec resolveFilterUnit(
    FlowCtx ctx, {
      required bool first,
      required bool last,
      required bool backwash,
      required bool anyFiltering,
      bool fault = false,
    }) {
  PipeFlow f(bool on) {
    if (ctx.fault || fault) return PipeFlow.fault;
    return (ctx.alive && on) ? PipeFlow.flowing : PipeFlow.idle;
  }

  final filtering = !backwash && !fault;

  return PipeSpec(
    flow: _flow(ctx),   // inlet manifold (main line)
    right: !last,       // inlet manifold ends at the last filter
    filter: FilterPart(
      first: first,
      last: last,
      backwash: backwash,
      inlet: f(filtering),
      outlet: backwash ? f(anyFiltering) : f(filtering),
      manifold: f(anyFiltering),
      drain: f(backwash && anyFiltering),
    ),
  );
}