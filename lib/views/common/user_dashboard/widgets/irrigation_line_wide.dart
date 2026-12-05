import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:oro_drip_irrigation/views/common/user_dashboard/widgets/pipe_clock.dart';
import 'package:oro_drip_irrigation/views/common/user_dashboard/widgets/pipe_line_layout.dart';
import 'package:oro_drip_irrigation/views/common/user_dashboard/widgets/pipe_painter.dart';
import 'package:oro_drip_irrigation/views/common/user_dashboard/widgets/sensor_widget.dart';
import 'package:provider/provider.dart';

import '../../../../Widgets/pump_widget.dart';
import '../../../../models/customer/site_model.dart';
import '../../../../view_models/customer/customer_screen_controller_view_model.dart';
import '../../../customer/widgets/booster_widget.dart';
import '../../../customer/widgets/channel_widget.dart';
import '../../../customer/widgets/fan_widget.dart';
import '../../../customer/widgets/fert_layout.dart';
import '../../../customer/widgets/filter_unit.dart';
import '../../../customer/widgets/fogger_widget.dart';
import '../../../customer/widgets/gate_widget.dart';
import '../../../customer/widgets/light_widget.dart';
import '../../../customer/widgets/source_column_widget.dart';
import 'customer_widget_builders.dart';
import 'fert_tank_system_widget.dart';
import 'fertilizer_live_panel.dart';
import 'flow_resolver.dart';
import 'flow_status.dart';
import 'line_node.dart';

class IrrigationLineWide extends StatelessWidget {
  final int customerId, controllerId, modelId;
  final String deviceId;
  final List<WaterSourceModel> inletWaterSources;
  final List<WaterSourceModel> outletWaterSources;
  final List<FilterSiteModel> cFilterSite;
  final List<FilterSiteModel> lFilterSite;
  final List<FertilizerSiteModel> cFertilizerSite;
  final List<FertilizerSiteModel> lFertilizerSite;

  final List<ValveModel> valves;
  final List<MainValveModel> mainValves;
  final List<LightModel> lights;
  final List<GateModel> gates;
  final List<FanModel> fans;
  final List<FoggerModel> fogger;
  final List<SensorModel> prsSwitch;
  final List<SensorModel> pressureIn;
  final List<SensorModel> pressureOut;
  final List<SensorModel> waterMeter;
  final List<SensorModel> humidity;
  final List<SensorModel> co2;
  final List<SensorModel> temperature;
  final List<SensorModel> soilTemperature;
  final double containerWidth;
  final bool isNava;

  IrrigationLineWide({
    super.key,
    required this.inletWaterSources,
    required this.outletWaterSources,
    required this.cFilterSite,
    required this.cFertilizerSite,
    required this.lFilterSite,
    required this.lFertilizerSite,
    required this.valves,
    required this.mainValves,
    required this.lights,
    required this.fans,
    required this.gates,
    required this.fogger,
    required this.prsSwitch,
    required this.pressureIn,
    required this.pressureOut,
    required this.waterMeter,
    required this.humidity,
    required this.co2,
    required this.temperature,
    required this.soilTemperature,
    required this.customerId,
    required this.controllerId,
    required this.deviceId,
    required this.containerWidth,
    required this.modelId,
    required this.isNava,
  });

  final ValueNotifier<int> popoverUpdateNotifier = ValueNotifier<int>(0);

  bool get _hasFert => cFertilizerSite.isNotEmpty || lFertilizerSite.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 14 = PipeLineLayout left padding, 10 = room for the row elbow
          final maxW = constraints.maxWidth - 24;
          final nodes = _buildNodes(context, maxW);

          return Align(
            alignment: Alignment.topLeft,
            child: PipeClock(
              builder: (_, clock) => PipeLineLayout(
                nodes: nodes,
                clock: clock,
                maxWidth: maxW,
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // Build the line: upstream -> downstream, FlowCtx carries the water
  // ============================================================
  List<LineNode> _buildNodes(BuildContext context, double maxW) {
    final ctx = FlowCtx();
    final pipe = <LineNode>[];

    // ---------- 1. water sources + pumps ----------
    void addSources(List<WaterSourceModel> sources,
        {required bool isInlet, required bool isAvailInlet}) {
      for (int i = 0; i < sources.length; i++) {
        final source = sources[i];

        final pumps = source.outletPump;
        // pumps of one source run in parallel: flowing if ANY is on
        final anyOn = pumps.any(FlowStatus.pumpOn);

        // SOURCE (hangs under the main line)
        var srcSpec = resolveSource(ctx).copyWith(dropTo: kDropY);
        if (anyOn) {
          // water rises out of the source and runs right to the pumps
          srcSpec = srcSpec.copyWith(
            dropFlow: PipeFlow.flowing,
            rightFlow: PipeFlow.flowing,
            dropUp: true,
          );
        }

        pipe.add(LineNode(
          spec: srcSpec,
          child: SourceColumnWidget(
            source: source,
            isInletSource: isInlet,
            isAvailInlet: isAvailInlet,
            index: i,
            total: sources.length,
            popoverUpdateNotifier: popoverUpdateNotifier,
            deviceId: deviceId,
            customerId: customerId,
            controllerId: controllerId,
            modelId: modelId,
            isMobile: false,
            isAvailFrtSite: _hasFert,
          ),
        ));

        if (pumps.isEmpty) continue;

        for (final pump in pumps) {
          // PUMP (hangs under the main line)
          pipe.add(LineNode(
            spec: resolvePump(ctx,
                isOn: anyOn, hasFault: FlowStatus.pumpFault(pump))
                .copyWith(dropTo: kDropY),
            child: PumpWidget(
              pump: pump,
              isSourcePump: isInlet,
              deviceId: deviceId,
              customerId: customerId,
              controllerId: controllerId,
              isMobile: false,
              modelId: modelId,
              pumpPosition: 'First',
              isNova: isNava,
              isAvailFrtSite: _hasFert,
            ),
          ));

          // pump water meter (sits on the main line)
          if (pump.waterMeter.isNotEmpty) {
            pipe.add(_sensorNode(ctx, pump.waterMeter.first, 'Water Meter',
                'assets/png/water_meter_wj.png'));
          }
        }
      }
    }

    addSources(inletWaterSources, isInlet: true, isAvailInlet: true);
    addSources(outletWaterSources,
        isInlet: false, isAvailInlet: inletWaterSources.isNotEmpty);

    // ---------- 2. filter stations ----------
    // P-in on the line -> filters in parallel -> outlet manifold -> P-out
    void addFilters(List<FilterSiteModel> sites) {
      for (final site in sites) {
        if (site.pressureIn != null) {
          pipe.add(_pressureNode(ctx, site.pressureIn!));
        }

        final filters = site.filters;
        final anyFiltering = filters.any((f) =>
        !FlowStatus.filterBackwash(f) && !FlowStatus.filterFault(f));
        final waterIn = ctx.alive;

        for (int i = 0; i < filters.length; i++) {
          final f = filters[i];
          final isLast = i == filters.length - 1;

          pipe.add(LineNode(
            spec: resolveFilterUnit(
              ctx,
              first: i == 0,
              last: isLast,
              backwash: FlowStatus.filterBackwash(f),
              fault: FlowStatus.filterFault(f),
              anyFiltering: anyFiltering,
            ),
            child: FilterUnit(
              filter: f,
              siteSno: site.sNo.toString(),
              waterOn: waterIn,
              showDp: isLast && site.pressureIn != null, // same rule as before
            ),
          ));
        }

        // every filter backwashing -> no water after the station
        if (filters.isNotEmpty && !anyFiltering) ctx.alive = false;

        if (site.pressureOut != null) {
          pipe.add(_pressureNode(ctx, site.pressureOut!));
        }
      }
    }

    addFilters(cFilterSite);
    addFilters(lFilterSite);

    // ---------- 3. fertilizer sites (booster loop under the main line) ----------
    void addFert(List<FertilizerSiteModel> sites) {
      final maxCols = math.max(1, (maxW / kTileW).floor());

      for (final site in sites) {
        // ---- 3a. tank system: its own node, BEFORE the fertilizer site ----
        if (site.hasTankSystem) {
          final size =
          FertTankSystemWidget.measure(site.tankSystem!, maxWidth: maxW);
          final tankCols =
          (size.width / kTileW).ceil().clamp(1, maxCols).toInt();

          pipe.add(LineNode(
            cols: tankCols,
            height: size.height + kFertShift,
            // main line just passes over the tank system
            spec: resolveSensor(ctx),
            child: Padding(
              padding: const EdgeInsets.only(top: kFertShift),
              child: _buildTankSystem(context, site, tankCols * kTileW),
            ),
          ));
        }

        // ---- 3b. fertilizer site: booster + channels only ----
        final restW = _fertRestW(site);
        final cols = (restW / kTileW).ceil().clamp(1, maxCols).toInt();
        final widget = _buildFertilizer(context, [site], isNava, maxW).first;

        pipe.add(LineNode(
          cols: cols,
          height: kFertBodyH + kFertShift,
          spec: resolveFertSite(
            ctx,
            boosterOn: site.boosterPump.isNotEmpty &&
                site.boosterPump[0].status == 1,
            channelOn: site.channel.map(FlowStatus.channelOn).toList(),
            tapOffset: 0,
            drawLoop: true,
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: kFertShift),
            child: widget,
          ),
        ));
      }
    }

    addFert(cFertilizerSite);
    addFert(lFertilizerSite);


    // ---------- 4. inline sensors (sit on the main line) ----------
    void addSensors(List<SensorModel> list, String type, String img) {
      for (final s in list) {
        pipe.add(_sensorNode(ctx, s, type, img));
      }
    }

    addSensors(prsSwitch, 'Pressure Switch', 'assets/png/pressure_switch_wj.png');
    addSensors(pressureIn, 'Pressure Sensor', 'assets/png/pressure_sensor_wj.png');
    addSensors(waterMeter, 'Water Meter', 'assets/png/water_meter_wj.png');

    // ---------- 5. main valves (in series: closed cuts the line) ----------
    final mvWidgets = mainValveList(
      list: mainValves,
      customerId: customerId,
      controllerId: controllerId,
      modelId: modelId,
      isNarrow: false,
    );

    for (int i = 0; i < mvWidgets.length; i++) {
      final open =
      i < mainValves.length ? FlowStatus.valveOpen(mainValves[i]) : true;
      pipe.add(LineNode(
        spec: resolveValve(ctx, isOpen: open, pressureFault: false)
            .copyWith(dropTo: kDropY),
        child: mvWidgets[i],
      ));
    }

    // ---------- 6. valves (branches under the main line) ----------
    final vWidgets = valveList(
      valves: valves,
      customerId: customerId,
      controllerId: controllerId,
      modelId: modelId,
      isNarrow: false,
      prsOutIsAval: pressureOut.isNotEmpty,
    );

    // last valve that is open: main line carries water up to here
    int lastOpen = -1;
    for (int i = 0; i < valves.length; i++) {
      if (FlowStatus.valveOpen(valves[i])) lastOpen = i;
    }

    for (int i = 0; i < vWidgets.length; i++) {
      final open = i < valves.length ? FlowStatus.valveOpen(valves[i]) : false;

      // valve with a water source (sump / tank) -> 2 columns: valve + sump
      final hasSump = i < valves.length && valves[i].waterSources.isNotEmpty;

      var spec = resolveBranchValve(ctx, isOpen: open, waterBeyond: i <= lastOpen);

      // last open valve: water goes down its drop, nothing flows on to the right
      if (i == lastOpen && spec.flow == PipeFlow.flowing) {
        spec = spec.copyWith(rightFlow: PipeFlow.idle);
      }

      if (hasSump) {
        spec = spec.copyWith(
          dropX: kTileW / 2, // drop from the main line goes into the valve (left column)
          runs: [
            // valve outlet -> sump: flows only when the valve is open
            PipeRun(points: _sumpFeed, flow: spec.dropFlow ?? spec.flow),
          ],
        );
      }

      pipe.add(LineNode(
        cols: hasSump ? 2 : 1,
        spec: spec,
        child: vWidgets[i],
      ));
    }

    // no water moves past the last open valve
    ctx.alive = false;

    addSensors(pressureOut, 'Pressure Sensor', 'assets/png/pressure_sensor_wjl.png');

    // ---------- close the two open ends of the pipe ----------
    if (pipe.isNotEmpty) {
      pipe[0] = _withSpec(pipe[0], pipe[0].spec.copyWith(left: false));
      final last = pipe.length - 1;
      pipe[last] = _withSpec(pipe[last], pipe[last].spec.copyWith(right: false));
    }

    // ---------- 7. devices NOT on the pipe (no pipe drawn) ----------
    const off = PipeSpec(flow: PipeFlow.none);
    LineNode offNode(Widget w) => LineNode(spec: off, child: w);

    final extras = <LineNode>[
      ...lights.map((l) => offNode(LightWidget(objLight: l, isWide: true))),
      ...fans.map((f) => offNode(FanWidget(objFan: f, isWide: true))),
      ...co2.map((s) => offNode(_sensor(s, 'CO2 Sensor', 'assets/png/co2_sensor_wj.png'))),
      ...humidity.map((s) => offNode(_sensor(s, 'Humidity Sensor', 'assets/png/humidity_sensor_wj.png'))),
      ...temperature.map((s) => offNode(_sensor(s, 'Temperature Sensor', 'assets/png/temperature_sensor.png'))),
      ...soilTemperature.map((s) => offNode(_sensor(s, 'Soil Temperature Sensor', 'assets/png/Soil_temperature.png'))),
      ...gates.map((g) => offNode(GateWidget(objGate: g))),
      ...fogger.map((f) => offNode(FoggerWidget(objFogger: f, isWide: true))),
    ];

    return [...pipe, ...extras];
  }

  // ============================================================
  // helpers
  // ============================================================

  /// Copy a node with a new spec (keeps cols, height and overPipe).
  LineNode _withSpec(LineNode n, PipeSpec spec) => LineNode(
    child: n.child,
    cols: n.cols,
    height: n.height,
    overPipe: n.overPipe,
    spec: spec,
  );

  Widget _sensor(SensorModel s, String type, String img) => SensorWidget(
    sensor: s,
    sensorType: type,
    imagePath: img,
    customerId: customerId,
    controllerId: controllerId,
  );

  /// Inline sensor: sits ON the main line (line goes through its centre).
  LineNode _sensorNode(FlowCtx ctx, SensorModel s, String type, String img) =>
      LineNode(
        spec: resolveSensor(ctx),
        overPipe: true,
        child: _sensor(s, type, img),
      );


  /// Filter-site pressure sensor (PressureSensor model) on the main line.
  LineNode _pressureNode(FlowCtx ctx, PressureSensor s) => LineNode(
    spec: resolveSensor(ctx),
    overPipe: true,
    child: PressureSensorInline(sensor: s),
  );

  // ↓↓↓ ADD THIS ↓↓↓

  /// Valve outlet -> side of the sump (2-column valve tile).
  /// Left column = valve (centre x 33.5), right column = sump.
  static const List<Offset> _sumpFeed = [
    Offset(kTileW / 2, 82),   // valve outlet (bottom flange)
    Offset(kTileW / 2, 85),   // short drop
    Offset(kTileW - 5, 85),   // across to the right edge of the valve column
    Offset(kTileW - 5, 74),   // up
    Offset(kTileW + 16, 74),  // into the sump's left wall
  ];

  /// Width of booster + channels + riser gap + agitator.
  double _fertRestW(FertilizerSiteModel site) =>
      kBoosterW + site.channel.length * kChannelW + kRiserGap;

  // ============================================================
  // Fertilizer site widget
  // ============================================================
  List<Widget> _buildFertilizer(
      BuildContext context,
      List<FertilizerSiteModel> fertilizerSite,
      bool isNova,
      double avail,
      ) {
    return List.generate(fertilizerSite.length, (siteIndex) {
      final site = fertilizerSite[siteIndex];
      final widgets = <Widget>[];

      // booster (sucks from the main line)
      widgets.add(BoosterWidget(fertilizerSite: site, isMobile: false));

      // channels (inject into the fert line)
      for (int channelIndex = 0;
      channelIndex < site.channel.length;
      channelIndex++) {
        widgets.add(ChannelWidget(
          channel: site.channel[channelIndex],
          cIndex: channelIndex,
          channelLength: site.channel.length,
          agitator: site.agitator,
          siteSno: site.sNo.toString(),
          isMobile: false,
        ));
      }

      // space for the return riser back to the main line
      widgets.add(const SizedBox(width: kRiserGap));

      /* if (site.agitator.isNotEmpty) {
        widgets.add(AgitatorWidget(fertilizerSite: site, isMobile: false));
      }*/

      // tank system is no longer drawn here -> see _buildTankSystem
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: InkWell(
          onTap: () => _openFertLivePanel(context),
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: widgets,
              ),
              Positioned(left: 3, bottom: 0, child: _siteLabel(site.name)),
            ],
          ),
        ),
      );
    }).toList();
  }

  /// Tank system on its own (separate node, placed before the fert site).
  Widget _buildTankSystem(
      BuildContext context, FertilizerSiteModel site, double maxW) {
    return InkWell(
      onTap: () => _openFertLivePanel(context),
      child: FertTankSystemWidget(
        system: site.tankSystem!,
        customerId: customerId,
        controllerId: controllerId,
        modelId: modelId,
        deviceId: deviceId,
        isWide: true,
        maxWidth: maxW,
      ),
    );
  }

  Widget _siteLabel(String name) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: Colors.grey, width: 0.5),
    ),
    child: Text(name,
        style: const TextStyle(fontSize: 10, color: Colors.black)),
  );

  void _openFertLivePanel(BuildContext context) {
    final customerVM = context.read<CustomerScreenControllerViewModel>();
    showRightSheet(
      context,
      ChangeNotifierProvider.value(
        value: customerVM,
        child: FertilizerLivePanel(
          deviceId: deviceId,
          controllerId: controllerId,
          customerId: customerId,
          isWide: true,
        ),
      ),
    );
  }

  void showRightSheet(BuildContext context, Widget child) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: "LiveData",
      barrierColor: Colors.black45,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: Colors.white,
          elevation: 10,
          child: SizedBox(width: 600, height: double.infinity, child: child),
        ),
      ),
      transitionBuilder: (_, animation, __, child) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero)
            .animate(animation),
        child: child,
      ),
    );
  }
}

/*
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:oro_drip_irrigation/views/common/user_dashboard/widgets/pipe_clock.dart';
import 'package:oro_drip_irrigation/views/common/user_dashboard/widgets/pipe_line_layout.dart';
import 'package:oro_drip_irrigation/views/common/user_dashboard/widgets/pipe_painter.dart';
import 'package:oro_drip_irrigation/views/common/user_dashboard/widgets/sensor_widget.dart';
import 'package:provider/provider.dart';

import '../../../../Widgets/pump_widget.dart';
import '../../../../models/customer/site_model.dart';
import '../../../../view_models/customer/customer_screen_controller_view_model.dart';
import '../../../customer/widgets/booster_widget.dart';
import '../../../customer/widgets/channel_widget.dart';
import '../../../customer/widgets/fan_widget.dart';
import '../../../customer/widgets/fert_layout.dart';
import '../../../customer/widgets/filter_unit.dart';
import '../../../customer/widgets/fogger_widget.dart';
import '../../../customer/widgets/gate_widget.dart';
import '../../../customer/widgets/light_widget.dart';
import '../../../customer/widgets/source_column_widget.dart';
import 'customer_widget_builders.dart';
import 'fert_tank_system_widget.dart';
import 'fertilizer_live_panel.dart';
import 'flow_resolver.dart';
import 'flow_status.dart';
import 'line_node.dart';

class IrrigationLineWide extends StatelessWidget {
  final int customerId, controllerId, modelId;
  final String deviceId;
  final List<WaterSourceModel> inletWaterSources;
  final List<WaterSourceModel> outletWaterSources;
  final List<FilterSiteModel> cFilterSite;
  final List<FilterSiteModel> lFilterSite;
  final List<FertilizerSiteModel> cFertilizerSite;
  final List<FertilizerSiteModel> lFertilizerSite;

  final List<ValveModel> valves;
  final List<MainValveModel> mainValves;
  final List<LightModel> lights;
  final List<GateModel> gates;
  final List<FanModel> fans;
  final List<FoggerModel> fogger;
  final List<SensorModel> prsSwitch;
  final List<SensorModel> pressureIn;
  final List<SensorModel> pressureOut;
  final List<SensorModel> waterMeter;
  final List<SensorModel> humidity;
  final List<SensorModel> co2;
  final List<SensorModel> temperature;
  final List<SensorModel> soilTemperature;
  final double containerWidth;
  final bool isNava;

  IrrigationLineWide({
    super.key,
    required this.inletWaterSources,
    required this.outletWaterSources,
    required this.cFilterSite,
    required this.cFertilizerSite,
    required this.lFilterSite,
    required this.lFertilizerSite,
    required this.valves,
    required this.mainValves,
    required this.lights,
    required this.fans,
    required this.gates,
    required this.fogger,
    required this.prsSwitch,
    required this.pressureIn,
    required this.pressureOut,
    required this.waterMeter,
    required this.humidity,
    required this.co2,
    required this.temperature,
    required this.soilTemperature,
    required this.customerId,
    required this.controllerId,
    required this.deviceId,
    required this.containerWidth,
    required this.modelId,
    required this.isNava,
  });

  final ValueNotifier<int> popoverUpdateNotifier = ValueNotifier<int>(0);

  bool get _hasFert => cFertilizerSite.isNotEmpty || lFertilizerSite.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // 14 = PipeLineLayout left padding, 10 = room for the row elbow
          final maxW = constraints.maxWidth - 24;
          final nodes = _buildNodes(context, maxW);

          return Align(
            alignment: Alignment.topLeft,
            child: PipeClock(
              builder: (_, clock) => PipeLineLayout(
                nodes: nodes,
                clock: clock,
                maxWidth: maxW,
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // Build the line: upstream -> downstream, FlowCtx carries the water
  // ============================================================
  List<LineNode> _buildNodes(BuildContext context, double maxW) {
    final ctx = FlowCtx();
    final pipe = <LineNode>[];

    // ---------- 1. water sources + pumps ----------
    void addSources(List<WaterSourceModel> sources,
        {required bool isInlet, required bool isAvailInlet}) {
      for (int i = 0; i < sources.length; i++) {
        final source = sources[i];

        // SOURCE (hangs under the main line)
        pipe.add(LineNode(
          spec: resolveSource(ctx).copyWith(dropTo: kDropY),
          child: SourceColumnWidget(
            source: source,
            isInletSource: isInlet,
            isAvailInlet: isAvailInlet,
            index: i,
            total: sources.length,
            popoverUpdateNotifier: popoverUpdateNotifier,
            deviceId: deviceId,
            customerId: customerId,
            controllerId: controllerId,
            modelId: modelId,
            isMobile: false,
            isAvailFrtSite: _hasFert,
          ),
        ));

        final pumps = source.outletPump;
        if (pumps.isEmpty) continue;

        // pumps of one source run in parallel: flowing if ANY is on
        final anyOn = pumps.any(FlowStatus.pumpOn);

        for (final pump in pumps) {
          // PUMP (hangs under the main line)
          pipe.add(LineNode(
            spec: resolvePump(ctx,
                isOn: anyOn, hasFault: FlowStatus.pumpFault(pump))
                .copyWith(dropTo: kDropY),
            child: PumpWidget(
              pump: pump,
              isSourcePump: isInlet,
              deviceId: deviceId,
              customerId: customerId,
              controllerId: controllerId,
              isMobile: false,
              modelId: modelId,
              pumpPosition: 'First',
              isNova: isNava,
              isAvailFrtSite: _hasFert,
            ),
          ));

          // pump water meter (sits on the main line)
          if (pump.waterMeter.isNotEmpty) {
            pipe.add(_sensorNode(ctx, pump.waterMeter.first, 'Water Meter',
                'assets/png/water_meter_wj.png'));
          }
        }
      }
    }

    addSources(inletWaterSources, isInlet: true, isAvailInlet: true);
    addSources(outletWaterSources,
        isInlet: false, isAvailInlet: inletWaterSources.isNotEmpty);

    // ---------- 2. filter stations ----------
    // P-in on the line -> filters in parallel -> outlet manifold -> P-out
    void addFilters(List<FilterSiteModel> sites) {
      for (final site in sites) {
        if (site.pressureIn != null) {
          pipe.add(_pressureNode(ctx, site.pressureIn!));
        }

        final filters = site.filters;
        final anyFiltering = filters.any((f) =>
        !FlowStatus.filterBackwash(f) && !FlowStatus.filterFault(f));
        final waterIn = ctx.alive;

        for (int i = 0; i < filters.length; i++) {
          final f = filters[i];
          final isLast = i == filters.length - 1;

          pipe.add(LineNode(
            spec: resolveFilterUnit(
              ctx,
              first: i == 0,
              last: isLast,
              backwash: FlowStatus.filterBackwash(f),
              fault: FlowStatus.filterFault(f),
              anyFiltering: anyFiltering,
            ),
            child: FilterUnit(
              filter: f,
              siteSno: site.sNo.toString(),
              waterOn: waterIn,
              showDp: isLast && site.pressureIn != null, // same rule as before
            ),
          ));
        }

        // every filter backwashing -> no water after the station
        if (filters.isNotEmpty && !anyFiltering) ctx.alive = false;

        if (site.pressureOut != null) {
          pipe.add(_pressureNode(ctx, site.pressureOut!));
        }
      }
    }

    addFilters(cFilterSite);
    addFilters(lFilterSite);

    // ---------- 3. fertilizer sites (booster loop under the main line) ----------
    void addFert(List<FertilizerSiteModel> sites) {
      final maxCols = math.max(1, (maxW / kTileW).floor());

      for (final site in sites) {
        final restW = _fertRestW(site);

        double widthPx = restW;
        double bodyH = kFertBodyH;
        double tankW = 0;
        bool beside = true; // tank system left of the booster

        if (site.hasTankSystem) {
          final sideMax = maxW - restW;
          final side =
          FertTankSystemWidget.measure(site.tankSystem!, maxWidth: sideMax);
          if (side.width <= sideMax) {
            tankW = side.width;
            widthPx = tankW + restW;
            bodyH = math.max(side.height, kFertBodyH);
          } else {
            // tank system on top, booster + channels below it
            beside = false;
            final full =
            FertTankSystemWidget.measure(site.tankSystem!, maxWidth: maxW);
            widthPx = math.max(full.width, restW);
            bodyH = full.height + kFertBodyH;
          }
        }

        final cols = (widthPx / kTileW).ceil().clamp(1, maxCols).toInt();
        final widget = _buildFertilizer(context, [site], isNava, maxW).first;

        pipe.add(LineNode(
          cols: cols,
          height: bodyH + kFertShift,
          spec: resolveFertSite(
            ctx,
            boosterOn: site.boosterPump.isNotEmpty &&
                site.boosterPump[0].status == 1,
            channelOn: site.channel.map(FlowStatus.channelOn).toList(),
            tapOffset: tankW,
            drawLoop: beside,
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: kFertShift),
            child: widget,
          ),
        ));
      }
    }

    addFert(cFertilizerSite);
    addFert(lFertilizerSite);


    // ---------- 4. inline sensors (sit on the main line) ----------
    void addSensors(List<SensorModel> list, String type, String img) {
      for (final s in list) {
        pipe.add(_sensorNode(ctx, s, type, img));
      }
    }

    addSensors(prsSwitch, 'Pressure Switch', 'assets/png/pressure_switch_wj.png');
    addSensors(pressureIn, 'Pressure Sensor', 'assets/png/pressure_sensor_wj.png');
    addSensors(waterMeter, 'Water Meter', 'assets/png/water_meter_wj.png');

    // ---------- 5. main valves (in series: closed cuts the line) ----------
    final mvWidgets = mainValveList(
      list: mainValves,
      customerId: customerId,
      controllerId: controllerId,
      modelId: modelId,
      isNarrow: false,
    );

    for (int i = 0; i < mvWidgets.length; i++) {
      final open =
      i < mainValves.length ? FlowStatus.valveOpen(mainValves[i]) : true;
      pipe.add(LineNode(
        spec: resolveValve(ctx, isOpen: open, pressureFault: false)
            .copyWith(dropTo: kDropY),
        child: mvWidgets[i],
      ));
    }

    // ---------- 6. valves (branches under the main line) ----------
    final vWidgets = valveList(
      valves: valves,
      customerId: customerId,
      controllerId: controllerId,
      modelId: modelId,
      isNarrow: false,
      prsOutIsAval: pressureOut.isNotEmpty,
    );

    // last valve that is open: main line carries water up to here
    int lastOpen = -1;
    for (int i = 0; i < valves.length; i++) {
      if (FlowStatus.valveOpen(valves[i])) lastOpen = i;
    }

    for (int i = 0; i < vWidgets.length; i++) {
      final open = i < valves.length ? FlowStatus.valveOpen(valves[i]) : false;

      // valve with a water source (sump / tank) -> 2 columns: valve + sump
      final hasSump = i < valves.length && valves[i].waterSources.isNotEmpty;

      var spec = resolveBranchValve(ctx, isOpen: open, waterBeyond: i <= lastOpen);

      if (hasSump) {
        spec = spec.copyWith(
          dropX: kTileW / 2, // drop from the main line goes into the valve (left column)
          runs: [
            // valve outlet -> sump: flows only when the valve is open
            PipeRun(points: _sumpFeed, flow: spec.dropFlow ?? spec.flow),
          ],
        );
      }

      pipe.add(LineNode(
        cols: hasSump ? 2 : 1,
        spec: spec,
        child: vWidgets[i],
      ));
    }

    // nothing open -> no water after the valves
    if (lastOpen < 0) ctx.alive = false;

    addSensors(pressureOut, 'Pressure Sensor', 'assets/png/pressure_sensor_wjl.png');

    // ---------- close the two open ends of the pipe ----------
    if (pipe.isNotEmpty) {
      pipe[0] = _withSpec(pipe[0], pipe[0].spec.copyWith(left: false));
      final last = pipe.length - 1;
      pipe[last] = _withSpec(pipe[last], pipe[last].spec.copyWith(right: false));
    }

    // ---------- 7. devices NOT on the pipe (no pipe drawn) ----------
    const off = PipeSpec(flow: PipeFlow.none);
    LineNode offNode(Widget w) => LineNode(spec: off, child: w);

    final extras = <LineNode>[
      ...lights.map((l) => offNode(LightWidget(objLight: l, isWide: true))),
      ...fans.map((f) => offNode(FanWidget(objFan: f, isWide: true))),
      ...co2.map((s) => offNode(_sensor(s, 'CO2 Sensor', 'assets/png/co2_sensor_wj.png'))),
      ...humidity.map((s) => offNode(_sensor(s, 'Humidity Sensor', 'assets/png/humidity_sensor_wj.png'))),
      ...temperature.map((s) => offNode(_sensor(s, 'Temperature Sensor', 'assets/png/temperature_sensor.png'))),
      ...soilTemperature.map((s) => offNode(_sensor(s, 'Soil Temperature Sensor', 'assets/png/Soil_temperature.png'))),
      ...gates.map((g) => offNode(GateWidget(objGate: g))),
      ...fogger.map((f) => offNode(FoggerWidget(objFogger: f, isWide: true))),
    ];

    return [...pipe, ...extras];
  }

  // ============================================================
  // helpers
  // ============================================================

  /// Copy a node with a new spec (keeps cols, height and overPipe).
  LineNode _withSpec(LineNode n, PipeSpec spec) => LineNode(
    child: n.child,
    cols: n.cols,
    height: n.height,
    overPipe: n.overPipe,
    spec: spec,
  );

  Widget _sensor(SensorModel s, String type, String img) => SensorWidget(
    sensor: s,
    sensorType: type,
    imagePath: img,
    customerId: customerId,
    controllerId: controllerId,
  );

  /// Inline sensor: sits ON the main line (line goes through its centre).
  LineNode _sensorNode(FlowCtx ctx, SensorModel s, String type, String img) =>
      LineNode(
        spec: resolveSensor(ctx),
        overPipe: true,
        child: _sensor(s, type, img),
      );


  /// Filter-site pressure sensor (PressureSensor model) on the main line.
  LineNode _pressureNode(FlowCtx ctx, PressureSensor s) => LineNode(
    spec: resolveSensor(ctx),
    overPipe: true,
    child: PressureSensorInline(sensor: s),
  );

  // ↓↓↓ ADD THIS ↓↓↓

  /// Valve outlet -> side of the sump (2-column valve tile).
  /// Left column = valve (centre x 33.5), right column = sump.
  static const List<Offset> _sumpFeed = [
    Offset(kTileW / 2, 82),   // valve outlet (bottom flange)
    Offset(kTileW / 2, 85),   // short drop
    Offset(kTileW - 5, 85),   // across to the right edge of the valve column
    Offset(kTileW - 5, 74),   // up
    Offset(kTileW + 16, 74),  // into the sump's left wall
  ];

  /// Width of booster + channels + riser gap + agitator.
  double _fertRestW(FertilizerSiteModel site) =>
      kBoosterW + site.channel.length * kChannelW + kRiserGap;

  // ============================================================
  // Fertilizer site widget
  // ============================================================
  List<Widget> _buildFertilizer(
      BuildContext context,
      List<FertilizerSiteModel> fertilizerSite,
      bool isNova,
      double avail,
      ) {
    return List.generate(fertilizerSite.length, (siteIndex) {
      final site = fertilizerSite[siteIndex];
      final widgets = <Widget>[];

      // booster (sucks from the main line)
      widgets.add(BoosterWidget(fertilizerSite: site, isMobile: false));

      // channels (inject into the fert line)
      for (int channelIndex = 0;
      channelIndex < site.channel.length;
      channelIndex++) {
        widgets.add(ChannelWidget(
          channel: site.channel[channelIndex],
          cIndex: channelIndex,
          channelLength: site.channel.length,
          agitator: site.agitator,
          siteSno: site.sNo.toString(),
          isMobile: false,
        ));
      }

      // space for the return riser back to the main line
      widgets.add(const SizedBox(width: kRiserGap));

     */
/* if (site.agitator.isNotEmpty) {
        widgets.add(AgitatorWidget(fertilizerSite: site, isMobile: false));
      }*//*


      if (site.hasTankSystem) {
        return _buildWebTankSite(context, site, widgets, avail);
      }

      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: InkWell(
          onTap: () => _openFertLivePanel(context),
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: widgets,
              ),
              Positioned(left: 3, bottom: 0, child: _siteLabel(site.name)),
            ],
          ),
        ),
      );
    }).toList();
  }

  /// Tank system + booster/channels, adaptive.
  Widget _buildWebTankSite(BuildContext context, FertilizerSiteModel site,
      List<Widget> rest, double avail) {
    final restW = _fertRestW(site); // same width as the tile maths
    final system = site.tankSystem!;

    FertTankSystemWidget tankW(double maxW) => FertTankSystemWidget(
      system: system,
      customerId: customerId,
      controllerId: controllerId,
      modelId: modelId,
      deviceId: deviceId,
      isWide: true,
      maxWidth: maxW,
    );

    final sideMax = avail - restW;
    final side = FertTankSystemWidget.measure(system, maxWidth: sideMax);

    final Widget body = side.width <= sideMax
        ? Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [tankW(sideMax), ...rest],
    ) : Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        tankW(avail),
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: rest,
        ),
      ],
    );

    return InkWell(
      onTap: () => _openFertLivePanel(context),
      child: Stack(
        children: [
          body,
          Positioned(left: 3, bottom: 0, child: _siteLabel(site.name)),
        ],
      ),
    );
  }

  Widget _siteLabel(String name) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: Colors.grey, width: 0.5),
    ),
    child: Text(name,
        style: const TextStyle(fontSize: 10, color: Colors.black)),
  );

  void _openFertLivePanel(BuildContext context) {
    final customerVM = context.read<CustomerScreenControllerViewModel>();
    showRightSheet(
      context,
      ChangeNotifierProvider.value(
        value: customerVM,
        child: FertilizerLivePanel(
          deviceId: deviceId,
          controllerId: controllerId,
          customerId: customerId,
          isWide: true,
        ),
      ),
    );
  }

  void showRightSheet(BuildContext context, Widget child) {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: "LiveData",
      barrierColor: Colors.black45,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: Colors.white,
          elevation: 10,
          child: SizedBox(width: 600, height: double.infinity, child: child),
        ),
      ),
      transitionBuilder: (_, animation, __, child) => SlideTransition(
        position: Tween(begin: const Offset(1, 0), end: Offset.zero)
            .animate(animation),
        child: child,
      ),
    );
  }
}*/
