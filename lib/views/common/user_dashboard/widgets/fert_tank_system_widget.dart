import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:oro_drip_irrigation/models/customer/site_model.dart';
import 'package:provider/provider.dart';

import '../../../../StateManagement/mqtt_payload_provider.dart';
import '../../../../utils/my_function.dart';
import 'sensor_icons.dart';
import '../../../../models/customer/fert_tank_fill_model.dart';
import 'fert_tank_fill_popover.dart';

/// Fertilizer tank concept (shown only when fertilizerChannel exists).
///
/// WEB (horizontal, wraps instead of scrolling). Tanks flow left -> right and
/// WRAP to the next row when [maxWidth] is reached. Every row is joined to the
/// same main-source collector line, and every row has its own injector lines:
///
///  [Main]─[Pump]─┬──[in]─[Tank 1]─[out1][out2]──┬──[in]─[Tank 2]─[out3]
///                │                              └ rail ...      │   │
///                │                                    ─────────●───●── I1
///                │                                    ──────────────●── I2
///                │
///                └──[in]─[Tank 3]─[out4]
///                                 │
///                                 ───────●──  I3
///
/// MOBILE (vertical): one row per outlet valve, mirrored right -> left.
///
/// Lines are BROKEN at every icon so they never run behind a widget.
class FertTankSystemWidget extends StatelessWidget {
  final FertTankSystem system;
  final int customerId, controllerId, modelId;
  final String deviceId;
  final bool isWide;

  /// Web only: total width (incl. padding) the widget may use before the
  /// tanks wrap to the next row. null = never wrap.
  final double? maxWidth;

  const FertTankSystemWidget({
    super.key,
    required this.system,
    required this.customerId,
    required this.controllerId,
    required this.modelId,
    required this.deviceId,
    required this.isWide,
    this.maxWidth,
  });

  static const double colW = 76;
  static const double connW = 22;
  static const double rowH = 74;
  static const double iconCy = 20;
  static const double injGap = 30;

  // mobile-only constants
  static const double injGapMobile = 18;
  static const double valveColW = 56;
  static const double mainColW = 56;
  static const double tankColW = 56;

  // horizontal (web) layout constants
  static const double hGap = 16;
  static const double injRowGap = 20;
  static const double injTop = 78; // injector lines start below tank labels
  static const double valveDropFrom = 46;
  static const double rowGap = 34; // space between wrapped tank rows

  // icon half sizes + gap used to break the lines
  static const double valveR = 11; // valve circle 22
  static const double pumpR = 20; // pump circle 40
  static const double boxHalf = 23; // source / tank box 46
  static const double lineGap = 3; // space between line end and icon

  // top spacing: captions sit above the top rail, rail sits above the icons
  static const double capTop = -28;
  static const double railY = -12;

  static final Color lineColor = Colors.blueGrey.shade100;
  static final Color injColor = Colors.blueGrey.shade100;

  double _cy(int row) => row * rowH + iconCy;

  @override
  Widget build(BuildContext context) =>
      isWide ? _buildHorizontal(context) : _buildVertical(context);

  // ============================================================
  // WEB: horizontal layout (wrapping)
  // ============================================================
  static double _rightOf(List<_HUnit> us) {
    double lastEnd = 0, maxCx = 0;
    final inj = <double>{};
    for (final u in us) {
      lastEnd = math.max(lastEnd, u.end);
      final vs = u.tank.outletValves;
      if (vs.isNotEmpty) {
        maxCx = math.max(maxCx, u.valveX + (vs.length - 0.5) * colW);
      }
      for (final v in vs) {
        inj.addAll(v.channelSNos);
      }
    }
    return math.max(lastEnd, inj.isEmpty ? 0.0 : maxCx + 24 + 28) + 6;
  }

  static _HRow _makeRow(List<_HUnit> units, double y) {
    final injNames = <double, String>{};
    double lastEnd = 0, maxCx = 0;
    for (final u in units) {
      lastEnd = math.max(lastEnd, u.end);
      final vs = u.tank.outletValves;
      if (vs.isNotEmpty) {
        maxCx = math.max(maxCx, u.valveX + (vs.length - 0.5) * colW);
      }
      for (final v in vs) {
        for (int i = 0; i < v.channelSNos.length; i++) {
          injNames[v.channelSNos[i]] = v.channelNames[i];
        }
      }
    }
    final injSNos = injNames.keys.toList()..sort();
    final injEnd = injSNos.isEmpty ? lastEnd : maxCx + 24;
    final right = math.max(lastEnd, injSNos.isEmpty ? 0.0 : injEnd + 28) + 6;
    final h = injSNos.isEmpty
        ? rowH
        : math.max(rowH, injTop + (injSNos.length - 1) * injRowGap + 14);
    return _HRow(units, y, h, injSNos, injNames, injEnd, right);
  }

  static _HLayout _hLayout(FertTankSystem system, double? maxWidth) {
    final mains = system.mainSources;
    final mainW =
    mains.map((m) => _mainW(m, colW)).toList();
    final collectorX = (mainW.isEmpty ? 0.0 : mainW.reduce(math.max)) + 16;
    final x0 = collectorX + 24;

    _HUnit geom(FertTank t, double start) {
      final tankX = start + connW + t.inletValves.length * colW;
      final tankRight = tankX + colW;
      final valveX = tankRight + 8;
      final end = t.outletValves.isEmpty
          ? tankRight
          : valveX + t.outletValves.length * colW;
      return _HUnit(t, start, tankX, tankRight, valveX, end);
    }

    final rows = <_HRow>[];
    var cur = <_HUnit>[];
    double x = x0;
    double y = 0;

    for (final t in system.tanks) {
      var u = geom(t, x);
      if (cur.isNotEmpty &&
          maxWidth != null &&
          _rightOf([...cur, u]) > maxWidth) {
        // wrap: close this row, start a new one under it
        final r = _makeRow(cur, y);
        rows.add(r);
        y += r.h + rowGap;
        cur = <_HUnit>[];
        x = x0;
        u = geom(t, x0);
      }
      cur.add(u);
      x = u.end + hGap;
    }
    if (cur.isNotEmpty) rows.add(_makeRow(cur, y));

    final width = rows.isEmpty
        ? collectorX + 6
        : rows.map((r) => r.right).reduce(math.max);
    final bottom = rows.isEmpty ? 0.0 : rows.last.y + rows.last.h;
    final height = math.max(mains.length * rowH, bottom);

    return _HLayout(rows, collectorX, width, height);
  }

  /// Size used by the parent. Pass the same [maxWidth] given to the widget.
  static Size measure(FertTankSystem system, {double? maxWidth}) {
    if (!kIsWeb) return _measureVertical(system);
    final l = _hLayout(system, maxWidth == null ? null : maxWidth - 8);
    return Size(l.width + 8, l.height + 42 + 8);
  }

  Widget _buildHorizontal(BuildContext context) {
    final L = _hLayout(system, maxWidth == null ? null : maxWidth! - 8);
    final mains = system.mainSources;
    final c = <Widget>[];

    c.add(Positioned(
        left: 0, top: capTop, child: _caption('FERT MAIN SOURCE')));
    if (L.rows.isNotEmpty) {
      c.add(Positioned(
          left: L.rows.first.units.first.start + connW,
          top: capTop,
          child: _caption('FERTILIZER TANKS')));
    }

    // ---------- main sources ----------
    for (int i = 0; i < mains.length; i++) {
      c.add(Positioned(
          left: 0, top: i * rowH, child: _mainRow(context, mains[i])));
      final sx = _mainEndX(mains[i]);
      c.add(_h(sx, _cy(i), L.collectorX - sx));
    }

    // ---------- collector: one vertical line that every row joins ----------
    double colTop = _cy(0);
    double colBottom = _cy(math.max(0, mains.length - 1));
    for (final r in L.rows) {
      colTop = math.min(colTop, r.units.length > 1 ? r.rail : r.y0);
      colBottom = math.max(colBottom, r.y0);
    }
    if (colBottom > colTop) c.add(_v(L.collectorX, colTop, colBottom));

    // ---------- tank rows ----------
    for (final r in L.rows) {
      final y0 = r.y0;
      double yInj(int j) => r.y + injTop + j * injRowGap;

      // rail above the row (only when the row has more than one tank)
      if (r.units.length > 1) {
        c.add(_h(L.collectorX, r.rail, r.units.last.start - L.collectorX));
      }

      final injMinX = <int, double>{};
      final valveDrops = <List<double>>[]; // [cx, lastFeedY]
      final dots = <Offset>[];

      for (int ui = 0; ui < r.units.length; ui++) {
        final u = r.units[ui];
        final t = u.tank;

        // feed into this tank unit
        if (ui > 0) c.add(_v(u.start, r.rail, y0));
        final feedX = ui == 0 ? L.collectorX : u.start;

        // one broken line through: inlet valves -> tank -> outlet valves
        final obs = <List<double>>[];
        for (int i = 0; i < t.inletValves.length; i++) {
          obs.add([u.start + connW + i * colW + colW / 2, valveR]);
          c.add(Positioned(
            left: u.start + connW + i * colW,
            top: r.y,
            width: colW,
            child: _valveChip(context, t.inletValves[i], isInlet: true),
          ));
        }
        obs.add([u.tankX + colW / 2, boxHalf]);
        c.add(Positioned(
            left: u.tankX, top: r.y, width: colW, child: _tankBox(t)));

        double endX = u.tankX + colW / 2;
        if (t.outletValves.isNotEmpty) {
          endX = u.valveX + (t.outletValves.length - 0.5) * colW;
        }

        for (int s = 0; s < t.outletValves.length; s++) {
          final v = t.outletValves[s];
          final cx = u.valveX + s * colW + colW / 2;
          obs.add([cx, valveR]);
          c.add(Positioned(
            left: u.valveX + s * colW,
            top: r.y,
            width: colW,
            child: _valveChip(context, v, isInlet: false),
          ));

          int lastFeed = -1;
          for (int j = 0; j < r.injSNos.length; j++) {
            if (v.channelSNos.contains(r.injSNos[j])) {
              lastFeed = j;
              injMinX[j] = math.min(injMinX[j] ?? double.infinity, cx);
              dots.add(Offset(cx, yInj(j)));
            }
          }
          if (lastFeed >= 0) valveDrops.add([cx, yInj(lastFeed)]);
        }

        c.addAll(_hBroken(feedX, endX, y0, obs));
      }

      // injector lines + chips for THIS row
      for (int j = 0; j < r.injSNos.length; j++) {
        final sx = injMinX[j] ?? r.injEnd;
        c.add(_h(sx, yInj(j), r.injEnd - sx));
        c.add(Positioned(
          left: r.injEnd,
          top: yInj(j) - 10,
          width: 28,
          height: 20,
          child: _injChip(r.injNames[r.injSNos[j]] ?? ''),
        ));
      }
      if (r.injSNos.isNotEmpty) {
        c.add(Positioned(
            left: r.injEnd,
            top: r.y + injTop - 28,
            child: _caption('INJECTORS')));
      }
      for (final d in valveDrops) {
        c.add(_v(d[0], r.y + valveDropFrom, d[1]));
      }
      for (final p in dots) {
        c.add(_dot(p.dx, p.dy));
      }
    }

    return Padding(
      padding: const EdgeInsets.only(top: 42, left: 4, right: 4, bottom: 8),
      child: SizedBox(
        width: L.width,
        height: L.height,
        child: Stack(clipBehavior: Clip.none, children: c),
      ),
    );
  }

  // ============================================================
  // MOBILE: vertical layout (mirrored right -> left)
  // ============================================================
  Widget _buildVertical(BuildContext context) {
    final tanks = system.tanks;
    final mains = system.mainSources;

    // keeps text/icons readable inside the mirrored canvas
    Widget unflip(Widget w) => Transform.flip(flipX: true, child: w);

    // ---------- main section ----------
    final mainWidths = mains
        .map((m) => _mainW(m, mainColW))
        .toList();
    final maxMainW = mainWidths.isEmpty ? 0.0 : mainWidths.reduce(math.max);
    final collectorX = maxMainW + 16;

    // ---------- tank groups ----------
    final groups = <_Group>[];
    int row = 0;
    for (final t in tanks) {
      final k = math.max(1, t.outletValves.length);
      final inletW = t.inletValves.isEmpty
          ? 0.0
          : t.inletValves.length * valveColW + connW;
      final tankX = collectorX + connW + inletW;
      final tankRight = tankX + tankColW;
      final forkX = tankRight + 12;
      final valveX = forkX + 12;
      groups.add(_Group(t, row, k, tankX, tankRight, forkX, valveX));
      row += k;
    }
    final totalRows = math.max(row, mains.length);

    // ---------- injector columns ----------
    final injNames = <double, String>{};
    for (final t in tanks) {
      for (final v in t.outletValves) {
        for (int i = 0; i < v.channelSNos.length; i++) {
          injNames[v.channelSNos[i]] = v.channelNames[i];
        }
      }
    }
    final injSNos = injNames.keys.toList()..sort();

    double crossStart = 0;
    for (final g in groups) {
      if (g.tank.outletValves.isNotEmpty) {
        crossStart = math.max(crossStart, g.valveX + valveColW);
      }
    }
    double injX(int j) => crossStart + 16 + j * injGapMobile;
    final crossEnd =
    injSNos.isEmpty ? crossStart : injX(injSNos.length - 1) + 6;

    final tanksEnd = groups.isEmpty
        ? collectorX
        : groups.map((g) => g.tankRight).reduce(math.max);
    final width = math.max(crossEnd, tanksEnd) + 6;

    // ---------- vertical layout ----------
    final chipTop = _cy(totalRows - 1) + 26;
    const joinTopY = railY;
    final height = injSNos.isEmpty ? totalRows * rowH : chipTop + 24;

    // ---------- build drawing (in normal coords, mirrored at the end) ----------
    final c = <Widget>[];

    if (mains.isNotEmpty) {
      c.add(Positioned(
          left: 0, top: capTop, child: unflip(_caption('FERT MAIN SOURCE'))));
    }

    c.add(Positioned(
        left: collectorX,
        top: capTop,
        child: unflip(_caption('FERTILIZER TANKS'))));
    if (injSNos.isNotEmpty) {
      c.add(Positioned(
          left: crossStart + 4,
          top: capTop,
          child: unflip(_caption('INJECTORS'))));
    }

    // main source rows
    for (int i = 0; i < mains.length; i++) {
      c.add(Positioned(
          left: 0,
          top: i * rowH,
          child: _mainRow(context, mains[i],
              unflipContent: true, cw: mainColW)));
      final sx = _mainEndX(mains[i], cw: mainColW);
      c.add(_h(sx, _cy(i), collectorX - sx));
    }

    // collector
    final lastGroupRow = groups.isEmpty ? 0 : groups.last.row;
    final collectorBottom = _cy(math.max(lastGroupRow, mains.length - 1));
    if (collectorBottom > _cy(0)) {
      c.add(_v(collectorX, _cy(0), collectorBottom));
    }

    // tank groups
    for (final g in groups) {
      final t = g.tank;
      final y = _cy(g.row);
      final tankCx = g.tankX + tankColW / 2;

      final obs = <List<double>>[];
      for (int i = 0; i < t.inletValves.length; i++) {
        final cx = collectorX + connW + i * valveColW + valveColW / 2;
        obs.add([cx, valveR]);
        c.add(Positioned(
          left: collectorX + connW + i * valveColW,
          top: g.row * rowH,
          width: valveColW,
          child: unflip(_valveChip(context, t.inletValves[i],
              isInlet: true, reverseIcon: true, labelW: valveColW - 6)),
        ));
      }
      obs.add([tankCx, boxHalf]);
      c.addAll(_hBroken(collectorX, tankCx, y, obs));

      c.add(Positioned(
        left: g.tankX,
        top: g.row * rowH,
        width: tankColW,
        child: unflip(_tankBox(t, cw: tankColW)),
      ));

      if (t.outletValves.isEmpty) continue;

      final tx = tankCx + boxHalf + lineGap;
      c.add(_h(tx, y, g.forkX - tx));
      if (g.rows > 1) c.add(_v(g.forkX, y, _cy(g.row + g.rows - 1)));

      for (int s = 0; s < t.outletValves.length; s++) {
        final v = t.outletValves[s];
        final r = g.row + s;
        final vy = _cy(r);
        final valveCx = g.valveX + valveColW / 2;

        final fx2 = valveCx - valveR - lineGap;
        c.add(_h(g.forkX, vy, fx2 - g.forkX));

        c.add(Positioned(
          left: g.valveX,
          top: r * rowH,
          width: valveColW,
          child: unflip(_valveChip(context, v,
              isInlet: false, reverseIcon: true, labelW: valveColW - 6)),
        ));

        final feeds = <int>[];
        for (int j = 0; j < injSNos.length; j++) {
          if (v.channelSNos.contains(injSNos[j])) feeds.add(j);
        }
        final sx = valveCx + valveR + lineGap;
        final ex = feeds.isEmpty ? crossStart : injX(feeds.last);
        c.add(_h(sx, vy, ex - sx));
        for (final j in feeds) {
          c.add(_dot(injX(j), vy));
        }
      }
    }

    // injector columns + chips
    if (injSNos.isNotEmpty) {
      final firstX = injX(0);
      final lastX = injX(injSNos.length - 1);

      c.add(_h(firstX, joinTopY, (lastX + 10) - (firstX - 8)));

      for (int j = 0; j < injSNos.length; j++) {
        c.add(_v(injX(j), joinTopY, chipTop));
        c.add(Positioned(
          left: injX(j) - 14,
          top: chipTop,
          width: 28,
          height: 20,
          child: unflip(_injChip(injNames[injSNos[j]] ?? '')),
        ));
      }
    }

    return Padding(
      padding: const EdgeInsets.only(top: 42, left: 4, right: 4, bottom: 8),
      child: Transform.flip(
        flipX: true, // <-- the mirror (right -> left)
        child: SizedBox(
          width: width,
          height: height,
          child: Stack(clipBehavior: Clip.none, children: c),
        ),
      ),
    );
  }

  static Size _measureVertical(FertTankSystem system) {
    final tanks = system.tanks;
    final mains = system.mainSources;

    final mainWidths = mains
        .map((m) => _mainW(m, mainColW))
        .toList();
    final maxMainW = mainWidths.isEmpty ? 0.0 : mainWidths.reduce(math.max);
    final collectorX = maxMainW + 16;

    int row = 0;
    double crossStart = 0;
    double tanksEnd = collectorX;
    final injNos = <double>{};

    for (final t in tanks) {
      final k = math.max(1, t.outletValves.length);
      final inletW = t.inletValves.isEmpty
          ? 0.0
          : t.inletValves.length * valveColW + connW;
      final tankX = collectorX + connW + inletW;
      final tankRight = tankX + tankColW;
      final valveX = tankRight + 24;
      if (t.outletValves.isNotEmpty) {
        crossStart = math.max(crossStart, valveX + valveColW);
      }
      tanksEnd = math.max(tanksEnd, tankRight);
      for (final v in t.outletValves) {
        injNos.addAll(v.channelSNos);
      }
      row += k;
    }

    final totalRows = math.max(row, mains.length);
    final crossEnd = injNos.isEmpty
        ? crossStart
        : crossStart + 16 + (injNos.length - 1) * injGapMobile + 14;
    final width = math.max(crossEnd, tanksEnd) + 6 + 8;

    final chipTop = (totalRows - 1) * rowH + iconCy + 26;
    final h = injNos.isEmpty ? totalRows * rowH : chipTop + 24;
    return Size(width, h + 42 + 8);
  }

  // ============================================================
  // drawing helpers
  // ============================================================
  Widget _h(double left, double y, double w) => Positioned(
    left: left,
    top: y - 1,
    width: math.max(0, w),
    height: 2,
    child: ColoredBox(color: lineColor),
  );

  Widget _v(double x, double y1, double y2) => Positioned(
    left: x - 1,
    top: y1 - 1,
    width: 2,
    height: math.max(0, (y2 - y1) + 2),
    child: ColoredBox(color: lineColor),
  );

  /// Horizontal line from x1 to x2 that STOPS before every obstacle
  /// ([centerX, halfWidth]) and continues after it.
  List<Widget> _hBroken(
      double x1, double x2, double y, List<List<double>> obstacles) {
    final sorted = [...obstacles]..sort((a, b) => a[0].compareTo(b[0]));
    final out = <Widget>[];
    double cur = x1;
    for (final o in sorted) {
      final l = o[0] - o[1] - lineGap;
      final r = o[0] + o[1] + lineGap;
      if (l > cur) out.add(_h(cur, y, math.min(l, x2) - cur));
      cur = math.max(cur, r);
      if (cur >= x2) return out;
    }
    if (x2 > cur) out.add(_h(cur, y, x2 - cur));
    return out;
  }

  Widget _dot(double cx, double cy) => Positioned(
    left: cx - 5,
    top: cy - 5,
    width: 10,
    height: 10,
    child: DecoratedBox(
      decoration: BoxDecoration(color: injColor, shape: BoxShape.circle),
    ),
  );

  Widget _injChip(String name) => Tooltip(
    message: name,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: injColor, width: 1),
      ),
      child: Center(
        child: Text(
          _shortNo(name),
          style: const TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            color: Colors.black54,
          ),
        ),
      ),
    ),
  );

  Widget _caption(String t) => Text(
    t,
    style: TextStyle(
      fontSize: 8,
      letterSpacing: 0.6,
      color: Colors.blueGrey.shade400,
      fontWeight: FontWeight.w600,
    ),
  );

  String _shortNo(String name) {
    final m = RegExp(r'(\d+)\s*$').firstMatch(name);
    return m == null ? name : m.group(1)!;
  }

  // ------------------------------------------------------------
  // Main source (sourceType 6) ── pump ── [water meter] ── pump ...
  // ------------------------------------------------------------

  /// Half width of the water meter icon, fitting to fitting (SensorIcon
  /// draws its fittings from x 12 to 58 of its 70 px box).
  static const double meterR = 23;

  /// Icons after the source, in order: each outlet pump, followed by its
  /// water meter when it has one.
  ///
  /// pump.waterMeter is already resolved from the config objects: the
  /// pump's config entry has "waterMeter": <sNo>, and
  /// PumpModel.fromConfigObject looks that serial number up in
  /// configObjects (site_model.dart). Empty list = no meter.
  static List<Object> _mainItems(FertMainSource m) => [
    for (final p in m.pumps) ...[
      p,
      if (p.waterMeter.isNotEmpty) p.waterMeter.first,
    ],
  ];

  /// Width of a main-source row (source + pumps + water meters).
  static double _mainW(FertMainSource m, double cw) =>
      cw + _mainItems(m).length * (connW + cw);

  static double _halfOf(Object item) => item is SensorModel ? meterR : pumpR;

  /// x where the line leaving this main-source row should start
  /// (just after its last icon).
  double _mainEndX(FertMainSource m, {double cw = colW}) {
    final items = _mainItems(m);
    final lastCx = _mainW(m, cw) - cw / 2;
    final half = items.isEmpty ? boxHalf : _halfOf(items.last);
    return lastCx + half + lineGap;
  }

  Widget _mainRow(BuildContext context, FertMainSource m,
      {bool unflipContent = false, double cw = colW}) {
    Widget uf(Widget w) =>
        unflipContent ? Transform.flip(flipX: true, child: w) : w;

    final src = m.source;
    final items = _mainItems(m);
    final w = _mainW(m, cw);

    final children = <Widget>[
      Positioned(
        left: 0,
        top: 0,
        width: cw,
        child: uf(_liveLevelBox(src, labelW: cw - 6)),
      ),
    ];

    double prevCx = cw / 2;
    double prevHalf = boxHalf;
    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      final left = cw + i * (connW + cw) + connW;
      final cx = left + cw / 2;

      final Widget chip;
      if (item is PumpModel) {
        // tap the main-source pump -> "fill fert tanks" popover
        chip = Builder(
          builder: (pumpCtx) => MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _openFillPopover(pumpCtx, m, item),
              child: _pumpChip(item, labelW: cw - 6),
            ),
          ),
        );
      } else {
        chip = _meterChip(item as SensorModel, labelW: cw - 6);
      }
      children.add(
          Positioned(left: left, top: 0, width: cw, child: uf(chip)));

      // connector stops before each icon
      final half = _halfOf(item);
      final sx = prevCx + prevHalf + lineGap;
      final ex = cx - half - lineGap;
      children.add(_h(sx, iconCy, ex - sx));
      prevCx = cx;
      prevHalf = half;
    }

    return SizedBox(
      width: w,
      height: rowH,
      child: Stack(clipBehavior: Clip.none, children: children),
    );
  }

  /// Inline water meter, same live value, icon and unit as the irrigation
  /// line's SensorWidget: value = field [1] of getSensorUpdatedValve(sNo).
  Widget _meterChip(SensorModel meter, {double labelW = colW - 6}) {
    return Selector<MqttPayloadProvider, String?>(
      selector: (_, provider) =>
          provider.getSensorUpdatedValve(meter.sNo.toString()),
      builder: (context, status, __) {
        final parts = status?.split(',') ?? [];
        if (parts.length > 1) meter.value = parts[1];
        final text = MyFunction().getUnitByParameter(
            context, 'Water Meter', meter.value.toString()) ??
            meter.value.toString();

        return Tooltip(
          message: meter.name,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // SensorIcon centre is y = 22; our pipe line is at iconCy = 20
              Transform.translate(
                offset: const Offset(0, iconCy - kSensorIconH / 2),
                child: SensorIcon(
                    type: 'Water Meter', value: meter.value.toString()),
              ),
              Transform.translate(
                offset: const Offset(0, iconCy - kSensorIconH / 2),
                child: Container(
                  height: 17,
                  constraints: const BoxConstraints(minWidth: 44, maxWidth: 66),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    color: Colors.yellow,
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(color: Colors.grey, width: 0.5),
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 10, fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: labelW,
                child: Text(
                  meter.name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: Colors.black54),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ------------------------------------------------------------
  // Fill fert tanks from the main source
  // ------------------------------------------------------------

  /// Opens the popover anchored to the tapped pump.
  void _openFillPopover(
      BuildContext pumpCtx, FertMainSource m, PumpModel pump) {
    showFertTankFillPopover(
      context: pumpCtx,
      // built on every tap -> always the latest levels
      source: TankFillSource.fromSystem(m, system),
      pumpSNo: pump.sNo,
      onStart: (request) => _sendFill(pumpCtx, request),
    );
  }

  /// Sends the fill command to the controller.
  ///
  /// [request.pumpSNo]  main fert source pump that runs
  /// [request.commands] one per selected tank, in fill order:
  ///                    c.tankSNo, c.inletValveSNo (valve to open), c.litres
  Future<void> _sendFill(BuildContext ctx, TankFillRequest request) async {
    for (final c in request.commands) {
      debugPrint('Fert tank fill -> $deviceId : $c');
    }

    final payload = request.toPayloadString();
    // e.g. "48.001,5.004,90.0"  (inletValve,pump,litres)

    // TODO: publish [payload] with your existing MQTT send, under your real
    // message key, to the topic for [deviceId]. If this throws, the popover
    // stays open and shows "Failed to send".
    debugPrint('Fert tank fill payload -> $deviceId : $payload');
  }

  Widget _pumpChip(PumpModel pump, {double labelW = colW - 6}) {
    final on = pump.status == 1;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: on ? Colors.green.shade400 : Colors.grey.shade300,
            border: Border.all(color: Colors.black38, width: 1),
          ),
          child: Center(
            child: SvgPicture.asset(
              'assets/svg_images/pump.svg',
              width: 30,
              height: 30,
              fit: BoxFit.contain,
              colorFilter:
              const ColorFilter.mode(Colors.black54, BlendMode.srcIn),
              placeholderBuilder: (_) =>
              const Icon(Icons.error, size: 20, color: Colors.red),
            ),
          ),
        ),
        const SizedBox(height: 2),
        SizedBox(
          width: labelW,
          child: Text(
            pump.name,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // Tank with level
  // ------------------------------------------------------------
  Widget _tankBox(FertTank t, {double cw = colW}) =>
      _liveLevelBox(t.source, labelW: cw - 6);

  /// Source / tank with its LIVE level, read like SensorWidget does:
  /// getSensorUpdatedValve(levelSensor.sNo) -> "sNo,feet,percent,..."
  /// (e.g. "26.001,4.13,82,0,1"). Field [2] is the %.
  /// The % is also stored in level.first.value, so the tank-fill popover
  /// works with the live level too. No level sensor -> "-".
  Widget _liveLevelBox(WaterSourceModel s, {double labelW = colW - 6}) {
    if (s.level.isEmpty) {
      return _levelBox(name: s.name, pct: null, labelW: labelW);
    }
    final sensor = s.level.first;
    return Selector<MqttPayloadProvider, String?>(
      selector: (_, provider) =>
          provider.getSensorUpdatedValve(sensor.sNo.toString()),
      builder: (_, status, __) {
        final parts = status?.split(',') ?? [];
        if (parts.length > 2) sensor.value = parts[2].trim();
        return _levelBox(
          name: s.name,
          pct: _parseLevel(sensor.value),
          labelW: labelW,
        );
      },
    );
  }

  /// "38", "38.0", "38%" -> 38.0   (null if missing / not a number)
  double? _parseLevel(dynamic raw) {
    if (raw == null) return null;
    final d = double.tryParse(raw.toString().replaceAll('%', '').trim());
    return d?.clamp(0, 100).toDouble();
  }

  /// Tank-shaped level indicator: steel body, yellow liquid, % in the middle.
  Widget _levelTank(double? pct) {
    return SizedBox(
      width: 46,
      height: 40,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: pct ?? 0),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                  painter: _TankPainter(pct == null ? null : v)),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              bottom: 5, // keep text on the body, above the legs
              child: Center(
                child: Text(
                  pct == null ? '-' : '${pct.round()}%',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF3F2A06),
                    shadows: [
                      Shadow(color: Colors.white, blurRadius: 3),
                      Shadow(color: Colors.white, blurRadius: 3),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _levelBox({
    required String name,
    required double? pct,
    double labelW = colW - 6,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _levelTank(pct),
        const SizedBox(height: 2),
        SizedBox(
          width: labelW,
          child: Text(
            name,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // Valves
  // ------------------------------------------------------------
  Widget _valveChip(BuildContext context, TankValveModel v,
      {bool isInlet = false,
        bool reverseIcon = false,
        double labelW = colW - 6}) {
    final rawKey = v.sNo.toString();
    final paddedKey = v.sNo.toStringAsFixed(3);

    return Selector<MqttPayloadProvider, String?>(
      selector: (_, provider) =>
      provider.getTankValveOnOffStatus(rawKey) ??
          provider.getTankValveOnOffStatus(paddedKey),
      builder: (_, status, __) {
        final parts = status?.split(',') ?? [];
        final int onOffStatus =
        parts.length > 1 ? (int.tryParse(parts[1]) ?? v.status) : v.status;
        final int percent = parts.length > 2
            ? (int.tryParse(parts[2]) ?? v.completePercent)
            : v.completePercent;

        // ---- Color mapping by status ----
        Color statusColor;
        switch (onOffStatus) {
          case 1:
            statusColor = Colors.green;
            break;
          case 2:
            statusColor = Colors.blue;
            break;
          case 3:
            statusColor = Colors.yellow;
            break;
          case 4:
            statusColor = Colors.orange;
            break;
          case 5:
            statusColor = Colors.red;
            break;
          default:
            statusColor = Colors.black54;
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 9),
            Tooltip(
              message: '${v.name}\n'
                  '${isInlet ? 'Inlet' : 'Outlet'}\n'
                  'status: $onOffStatus'
                  '${percent > 0 ? ' • $percent%' : ''}',
              child: Stack(
                alignment: Alignment.center,
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: statusColor,
                      border: Border.all(color: Colors.black26, width: 0.6),
                    ),
                    child: Center(
                      child: Transform.flip(
                        flipX: reverseIcon,
                        child: const FaIcon(
                          FontAwesomeIcons.faucetDrip,
                          size: 11,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  if (percent > 0 && percent < 100)
                    Positioned(
                      right: -4,
                      top: -4,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 3, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          '$percent%',
                          style: const TextStyle(
                            fontSize: 7,
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SizedBox(
              width: labelW,
              child: Text(
                v.name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9,
                  color:
                  statusColor == Colors.yellow ? Colors.black87 : statusColor,
                  fontWeight: isInlet ? FontWeight.w600 : FontWeight.w500,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ---------- tank drawing ----------
/// Draws a small vertical tank with a yellow liquid level.
class _TankPainter extends CustomPainter {
  final double? pct; // 0..100, null = no reading
  _TankPainter(this.pct);

  @override
  void paint(Canvas canvas, Size size) {
    const bodyW = 30.0;
    final left = (size.width - bodyW) / 2;
    final right = left + bodyW;
    const top = 1.0;
    final bottom = size.height - 5; // room for legs
    final cx = (left + right) / 2;

    final body = RRect.fromLTRBR(
        left, top, right, bottom, const Radius.elliptical(15, 5));

    // legs
    final leg = Paint()
      ..color = const Color(0xFF94A3B8)
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
        Offset(left + 5, bottom - 1), Offset(left + 4, size.height - 1), leg);
    canvas.drawLine(
        Offset(right - 5, bottom - 1), Offset(right - 4, size.height - 1), leg);

    // steel shell
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          colors: [
            Color(0xFFCBD5E1),
            Color(0xFFF8FAFC),
            Color(0xFFE2E8F0),
            Color(0xFFA8B3C2),
          ],
          stops: [0, .35, .7, 1],
        ).createShader(body.outerRect),
    );

    // yellow liquid
    final f = ((pct ?? 0) / 100).clamp(0.0, 1.0);
    if (f > 0) {
      canvas.save();
      canvas.clipRRect(body);
      final ly = bottom - (bottom - top) * f;
      final liquid = Rect.fromLTRB(left, ly, right, bottom);
      canvas.drawRect(
        liquid,
        Paint()
          ..shader = const LinearGradient(
            colors: [
              Color(0xFFF59E0B),
              Color(0xFFFDE68A),
              Color(0xFFFBBF24),
              Color(0xFFD97706),
            ],
            stops: [0, .35, .7, 1],
          ).createShader(liquid),
      );
      // liquid surface (3D look)
      if (f < 0.97) {
        canvas.drawOval(
          Rect.fromCenter(center: Offset(cx, ly), width: bodyW, height: 4),
          Paint()..color = const Color(0xFFFEF3C7),
        );
      }
      canvas.restore();
    }

    // top dome shine
    canvas.drawArc(
      Rect.fromLTRB(left + 3, top + 1, right - 3, top + 9),
      math.pi * 1.1,
      math.pi * 0.8,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = Colors.white.withValues(alpha: 0.9),
    );

    // outline
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF64748B),
    );
  }

  @override
  bool shouldRepaint(covariant _TankPainter old) => old.pct != pct;
}

// ---------- vertical (mobile) helper ----------
class _Group {
  final FertTank tank;
  final int row;
  final int rows;
  final double tankX, tankRight, forkX, valveX;
  _Group(this.tank, this.row, this.rows, this.tankX, this.tankRight, this.forkX,
      this.valveX);
}

// ---------- horizontal (web) helpers ----------
class _HUnit {
  final FertTank tank;
  final double start, tankX, tankRight, valveX, end;
  _HUnit(this.tank, this.start, this.tankX, this.tankRight, this.valveX,
      this.end);
}

/// One wrapped row of tanks (with its own injector lines).
class _HRow {
  final List<_HUnit> units;
  final double y, h;
  final List<double> injSNos;
  final Map<double, String> injNames;
  final double injEnd, right;
  _HRow(this.units, this.y, this.h, this.injSNos, this.injNames, this.injEnd,
      this.right);

  /// y of the icon centre line of this row
  double get y0 => y + FertTankSystemWidget.iconCy;

  /// y of the rail above this row
  double get rail => y + FertTankSystemWidget.railY;
}

class _HLayout {
  final List<_HRow> rows;
  final double collectorX, width, height;
  _HLayout(this.rows, this.collectorX, this.width, this.height);
}