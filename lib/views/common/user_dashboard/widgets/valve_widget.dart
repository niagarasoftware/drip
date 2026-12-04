import 'package:flutter/material.dart';
import 'package:popover/popover.dart';
import 'package:provider/provider.dart';

import '../../../../StateManagement/mqtt_payload_provider.dart';
import '../../../../models/customer/site_model.dart';
import '../../../../utils/constants.dart';
import '../../../../utils/my_function.dart';
import '../../../customer/widgets/float_switch_popover.dart';
import '../../../customer/widgets/line_icons.dart';
import '../../../customer/widgets/valve_sensors_popover.dart';
import 'valve_icon.dart';

class ValveWidget extends StatelessWidget {
  final ValveModel valve;
  final int customerId, controllerId, modelId;
  final bool isLastValve;
  const ValveWidget({
    super.key,
    required this.valve,
    required this.customerId,
    required this.controllerId,
    required this.isLastValve,
    required this.modelId,
  });

  void _openSensorsPopover(
      BuildContext context, {
        String? section,
        double popoverHeight = 340,
        bool hasAnySensor = false,
      }) {
    showPopover(
      context: context,
      bodyBuilder: (context) => ValveSensorsPopover(
        valve: valve,
        customerId: customerId,
        controllerId: controllerId,
        initialSection: section,
      ),
      direction: PopoverDirection.bottom,
      width: hasAnySensor ? 580 : 270,
      height: popoverHeight,
      arrowHeight: 15,
      arrowWidth: 30,
      barrierColor: Colors.black54,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Selector<MqttPayloadProvider, String?>(
      selector: (_, provider) => provider.getValveOnOffStatus(
        [...AppConstants.ecoGemModelList].contains(modelId)
            ? double.parse(valve.sNo.toString()).toStringAsFixed(3)
            : valve.sNo.toString(),
      ),
      builder: (_, status, __) {
        // ---- Parse incoming MQTT status ----
        final statusParts = status?.split(',') ?? [];
        if (statusParts.length > 1) {
          valve.status = int.tryParse(statusParts[1]) ?? 0;
          valve.completePercent = statusParts.length > 2
              ? (int.tryParse(statusParts[2]) ?? 0)
              : 0;
          if (statusParts.length > 3) {
            valve.lastRunningDT = statusParts[3];
          }
        }

        // ---- Sensor availability flags ----
        final bool hasMoisture = valve.moistureSensors.isNotEmpty;
        final bool hasSoilTemperature = valve.soilTemperature.isNotEmpty;
        final bool hasInputPressure = valve.inputPressure.isNotEmpty;
        final bool hasLateralPressure = valve.lateralPressure.isNotEmpty;
        final bool hasWaterSource = valve.waterSources.isNotEmpty;
        final bool hasAnySensor =
            hasMoisture || hasSoilTemperature || hasInputPressure || hasLateralPressure;

        final ValueNotifier<int> popoverUpdateNotifier = ValueNotifier<int>(0);

        // ---- Valve icon (drawn, colour = status) ----
        Widget valveIcon({required bool withSensors}) => MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            onTap: () => _openSensorsPopover(
              context,
              hasAnySensor: withSensors,
              popoverHeight: withSensors ? 340 : 70,
            ),
            child: Tooltip(
              message: valve.name,
              child: ValveIcon(
                status: valve.status,
                percent: valve.completePercent,
              ),
            ),
          ),
        );

        // ---- Sensor chip builder ----
        Widget buildSensorChip({
          required IconData icon,
          required Color color,
          required String label,
          required VoidCallback onTap,
        }) {
          return GestureDetector(
            onTap: onTap,
            child: Container(
              margin: const EdgeInsets.all(1),
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color, width: 0.7),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 9, color: color),
                  const SizedBox(width: 1),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        List<Widget> buildSensorChips({double popoverHeight = 340}) {
          final chips = <Widget>[];

          if (hasMoisture) {
            chips.add(Consumer<MqttPayloadProvider>(
              builder: (_, provider, __) {
                for (var sensor in valve.moistureSensors) {
                  final parts = provider
                      .getSensorUpdatedValve(sensor.sNo.toString())
                      ?.split(',') ??
                      [];
                  if (parts.length > 1) sensor.value = parts[1];
                }
                final sensorList = valve.moistureSensors
                    .map((sensor) => {'name': sensor.name, 'value': sensor.value})
                    .toList();

                return buildSensorChip(
                  icon: Icons.water_drop,
                  color: MyFunction().getMoistureColor(sensorList),
                  label: 'M',
                  onTap: () => _openSensorsPopover(context,
                      section: 'moisture',
                      popoverHeight: popoverHeight,
                      hasAnySensor: true),
                );
              },
            ));
          }

          if (hasInputPressure) {
            chips.add(Consumer<MqttPayloadProvider>(
              builder: (_, provider, __) {
                for (var sensor in valve.inputPressure) {
                  final parts = provider
                      .getSensorUpdatedValve(sensor.sNo.toString())
                      ?.split(',') ??
                      [];
                  if (parts.length > 1) sensor.value = parts[1];
                }
                return buildSensorChip(
                  icon: Icons.speed,
                  color: Colors.orange,
                  label: 'IP',
                  onTap: () => _openSensorsPopover(context,
                      section: 'inputPressure',
                      popoverHeight: popoverHeight,
                      hasAnySensor: true),
                );
              },
            ));
          }

          if (hasLateralPressure) {
            chips.add(Consumer<MqttPayloadProvider>(
              builder: (_, provider, __) {
                for (var sensor in valve.lateralPressure) {
                  final parts = provider
                      .getSensorUpdatedValve(sensor.sNo.toString())
                      ?.split(',') ??
                      [];
                  if (parts.length > 1) sensor.value = parts[1];
                }
                return buildSensorChip(
                  icon: Icons.speed,
                  color: Colors.lightBlue,
                  label: 'LT',
                  onTap: () => _openSensorsPopover(context,
                      section: 'lateralPressure',
                      popoverHeight: popoverHeight,
                      hasAnySensor: true),
                );
              },
            ));
          }

          if (hasSoilTemperature) {
            chips.add(Consumer<MqttPayloadProvider>(
              builder: (_, provider, __) {
                for (var sensor in valve.soilTemperature) {
                  final parts = provider
                      .getSensorUpdatedValve(sensor.sNo.toString())
                      ?.split(',') ??
                      [];
                  if (parts.length > 1) sensor.value = parts[1];
                }
                return buildSensorChip(
                  icon: Icons.thermostat,
                  color: Colors.deepOrange,
                  label: 'SOT',
                  onTap: () => _openSensorsPopover(context,
                      section: 'soilTemp',
                      popoverHeight: popoverHeight,
                      hasAnySensor: true),
                );
              },
            ));
          }

          return chips;
        }

        List<Widget> buildSensorPositioned({double popoverHeight = 340}) {
          final chips = buildSensorChips(popoverHeight: popoverHeight);
          if (chips.isEmpty) return const [];

          final topRow = chips.take(2).toList();
          final bottomRow =
          chips.length > 2 ? chips.skip(2).toList() : const <Widget>[];

          return [
            Positioned(
              top: 19,
              left: 0,
              right: 0,
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 1,
                runSpacing: 1,
                children: topRow,
              ),
            ),
            if (bottomRow.isNotEmpty)
              Positioned(
                top: 65,
                left: 0,
                right: 0,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 1,
                  runSpacing: 1,
                  children: bottomRow,
                ),
              ),
          ];
        }

        Widget nameText(String text) => Text(
          text,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 10, color: Colors.black54),
        );

        // ---- Water-source valve: valve (left) feeds the sump (right) ----
        if (hasWaterSource) {
          final ws = valve.waterSources[0];

          return SizedBox(
            width: 134, // 2 tiles x 67
            height: 100,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // LEFT: valve
                SizedBox(
                  width: 67,
                  height: 100,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          valveIcon(withSensors: hasAnySensor),
                          nameText(valve.name),
                        ],
                      ),
                      ...buildSensorPositioned(),
                    ],
                  ),
                ),

                // RIGHT: sump (drawn), level badges, float switch
                SizedBox(
                  width: 67,
                  height: 100,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 67,
                            height: 70,
                            child: ws.level.isNotEmpty
                                ? Consumer<MqttPayloadProvider>(
                              builder: (_, provider, __) {
                                final parts = provider
                                    .getSensorUpdatedValve(
                                    ws.level[0].sNo.toString())
                                    ?.split(',') ??
                                    [];
                                final pct = parts.length > 2
                                    ? double.tryParse(parts[2])
                                    : null;
                                return SourceIcon(
                                    levelPercent: pct, showInlet: false);
                              },
                            )
                                : const SourceIcon(showInlet: false),
                          ),
                          nameText(ws.name),
                        ],
                      ),
                      if (ws.level.isNotEmpty) ...[
                        Positioned(
                          top: 20,
                          left: 2,
                          right: 2,
                          child: Consumer<MqttPayloadProvider>(
                            builder: (_, provider, __) {
                              final parts = provider
                                  .getSensorUpdatedValve(ws.level[0].sNo.toString())
                                  ?.split(',') ??
                                  [];
                              if (parts.length > 1) ws.level.first.value = parts[1];
                              return Container(
                                height: 17,
                                decoration: BoxDecoration(
                                  color: Colors.yellow,
                                  borderRadius: BorderRadius.circular(2),
                                  border: Border.all(color: Colors.grey, width: 0.5),
                                ),
                                child: Center(
                                  child: Text(
                                    MyFunction().getUnitByParameter(
                                      context,
                                      'Level Sensor',
                                      ws.level.first.value.toString(),
                                    ) ??
                                        '',
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        Positioned(
                          top: 43,
                          left: 18,
                          right: 18,
                          child: Consumer<MqttPayloadProvider>(
                            builder: (_, provider, __) {
                              final parts = provider
                                  .getSensorUpdatedValve(ws.level[0].sNo.toString())
                                  ?.split(',') ??
                                  [];
                              final pct = parts.length > 2
                                  ? parts[2]
                                  : ws.level.first.value.toString();
                              return Container(
                                height: 17,
                                decoration: BoxDecoration(
                                  color: Colors.yellow,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: Colors.grey, width: 0.5),
                                ),
                                child: Center(
                                  child: Text(
                                    '$pct%',
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      FloatSwitchPopover(
                        source: ws,
                        popoverUpdateNotifier: popoverUpdateNotifier,
                        isMobile: false,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // ---- Plain valve layout ----
        return SizedBox(
          width: 70,
          height: 100,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  valveIcon(withSensors: hasAnySensor),
                  nameText(valve.name),
                ],
              ),
              ...buildSensorPositioned(popoverHeight: 340),
            ],
          ),
        );
      },
    );
  }
}

/*
import 'package:flutter/material.dart';
import 'package:popover/popover.dart';
import 'package:provider/provider.dart';

import '../../../../StateManagement/mqtt_payload_provider.dart';
import '../../../../models/customer/site_model.dart';
import '../../../../utils/constants.dart';
import '../../../../utils/my_function.dart';
import '../../../customer/widgets/float_switch_popover.dart';
import '../../../customer/widgets/valve_sensors_popover.dart';

class ValveWidget extends StatelessWidget {
  final ValveModel valve;
  final int customerId, controllerId, modelId;
  final bool isLastValve;
  const ValveWidget({
    super.key,
    required this.valve,
    required this.customerId,
    required this.controllerId,
    required this.isLastValve,
    required this.modelId,
  });

  void _openSensorsPopover(
      BuildContext context, {
        String? section,
        double popoverHeight = 340,
        bool hasAnySensor = false,
      }) {
    showPopover(
      context: context,
      bodyBuilder: (context) => ValveSensorsPopover(
        valve: valve,
        customerId: customerId,
        controllerId: controllerId,
        initialSection: section,
      ),
      direction: PopoverDirection.bottom,
      width: hasAnySensor ? 580 : 270,
      height: popoverHeight,
      arrowHeight: 15,
      arrowWidth: 30,
      barrierColor: Colors.black54,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Selector<MqttPayloadProvider, String?>(
      selector: (_, provider) => provider.getValveOnOffStatus(
        [...AppConstants.ecoGemModelList].contains(modelId)
            ? double.parse(valve.sNo.toString()).toStringAsFixed(3)
            : valve.sNo.toString(),
      ),
      builder: (_, status, __) {
        // ---- Parse incoming MQTT status ----
        final statusParts = status?.split(',') ?? [];
        if (statusParts.length > 1) {
          valve.status = int.tryParse(statusParts[1]) ?? 0;
          valve.completePercent = statusParts.length > 2
              ? (int.tryParse(statusParts[2]) ?? 0)
              : 0;
          if (statusParts.length > 3) {
            valve.lastRunningDT = statusParts[3];
          }
        }

        // ---- Sensor availability flags (single source of truth) ----
        final bool hasMoisture = valve.moistureSensors.isNotEmpty;
        final bool hasSoilTemperature = valve.soilTemperature.isNotEmpty;
        final bool hasInputPressure = valve.inputPressure.isNotEmpty;
        final bool hasLateralPressure = valve.lateralPressure.isNotEmpty;
        final bool hasWaterSource = valve.waterSources.isNotEmpty;
        final bool hasAnySensor =
            hasMoisture || hasSoilTemperature || hasInputPressure || hasLateralPressure;

        final ValueNotifier<int> popoverUpdateNotifier = ValueNotifier<int>(0);

        // ---- Sensor chip builder ----
        Widget buildSensorChip({
          required IconData icon,
          required Color color,
          required String label,
          required VoidCallback onTap,
        }) {
          return GestureDetector(
            onTap: onTap,
            child: Container(
              margin: const EdgeInsets.all(1),
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: color, width: 0.7),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 9, color: color),
                  const SizedBox(width: 1),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                      color: color,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // Builds each sensor-type chip and returns them as a flat list,
        // in a fixed order: moisture, input pressure, lateral pressure, soil temp.
        List<Widget> buildSensorChips({double popoverHeight = 340}) {
          final chips = <Widget>[];

          if (hasMoisture) {
            chips.add(Consumer<MqttPayloadProvider>(
              builder: (_, provider, __) {
                for (var sensor in valve.moistureSensors) {
                  final sensorUpdate =
                  provider.getSensorUpdatedValve(sensor.sNo.toString());
                  final parts = sensorUpdate?.split(',') ?? [];
                  if (parts.length > 1) {
                    sensor.value = parts[1];
                  }
                }
                final sensorList = valve.moistureSensors
                    .map((sensor) => {
                  'name': sensor.name,
                  'value': sensor.value,
                }).toList();

                return buildSensorChip(
                  icon: Icons.water_drop,
                  color: MyFunction().getMoistureColor(sensorList),
                  label: 'M',
                  onTap: () => _openSensorsPopover(
                    context,
                    section: 'moisture',
                    popoverHeight: popoverHeight,
                    hasAnySensor: true,
                  ),
                );
              },
            ));
          }

          if (hasInputPressure) {
            chips.add(Consumer<MqttPayloadProvider>(
              builder: (_, provider, __) {
                for (var sensor in valve.inputPressure) {
                  final sensorUpdate =
                  provider.getSensorUpdatedValve(sensor.sNo.toString());
                  final parts = sensorUpdate?.split(',') ?? [];
                  if (parts.length > 1) {
                    sensor.value = parts[1];
                  }
                }
                return buildSensorChip(
                  icon: Icons.speed,
                  color: Colors.orange,
                  label: 'IP',
                  onTap: () => _openSensorsPopover(
                    context,
                    section: 'inputPressure',
                    popoverHeight: popoverHeight,
                    hasAnySensor: true,
                  ),
                );
              },
            ));
          }

          if (hasLateralPressure) {
            chips.add(Consumer<MqttPayloadProvider>(
              builder: (_, provider, __) {
                for (var sensor in valve.lateralPressure) {
                  final sensorUpdate =
                  provider.getSensorUpdatedValve(sensor.sNo.toString());
                  final parts = sensorUpdate?.split(',') ?? [];
                  if (parts.length > 1) {
                    sensor.value = parts[1];
                  }
                }
                return buildSensorChip(
                  icon: Icons.speed,
                  color: Colors.lightBlue,
                  label: 'LT',
                  onTap: () => _openSensorsPopover(
                    context,
                    section: 'lateralPressure',
                    popoverHeight: popoverHeight,
                    hasAnySensor: true,
                  ),
                );
              },
            ));
          }

          if (hasSoilTemperature) {
            chips.add(Consumer<MqttPayloadProvider>(
              builder: (_, provider, __) {
                for (var sensor in valve.soilTemperature) {
                  final sensorUpdate =
                  provider.getSensorUpdatedValve(sensor.sNo.toString());
                  final parts = sensorUpdate?.split(',') ?? [];
                  if (parts.length > 1) {
                    sensor.value = parts[1];
                  }
                }
                return buildSensorChip(
                  icon: Icons.thermostat,
                  color: Colors.deepOrange,
                  label: 'SOT',
                  onTap: () => _openSensorsPopover(
                    context,
                    section: 'soilTemp',
                    popoverHeight: popoverHeight,
                    hasAnySensor: true,
                  ),
                );
              },
            ));
          }

          return chips;
        }

        // Returns the sensor chips as two stacked Positioned rows:
        // the first 2 chips at top:19, any remaining chips at top:65.
        List<Widget> buildSensorPositioned({double popoverHeight = 340}) {
          final chips = buildSensorChips(popoverHeight: popoverHeight);
          if (chips.isEmpty) return const [];

          final topRow = chips.take(2).toList();
          final bottomRow =
          chips.length > 2 ? chips.skip(2).toList() : const <Widget>[];

          final widgets = <Widget>[
            Positioned(
              top: 19,
              left: 0,
              right: 0,
              child: Wrap(
                alignment: WrapAlignment.center,
                spacing: 1,
                runSpacing: 1,
                children: topRow,
              ),
            ),
          ];

          if (bottomRow.isNotEmpty) {
            widgets.add(
              Positioned(
                top: 65,
                left: 0,
                right: 0,
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 1,
                  runSpacing: 1,
                  children: bottomRow,
                ),
              ),
            );
          }

          return widgets;
        }

        // ---- Water-source valve layout ----
        if (hasWaterSource) {
          return SizedBox(
            width: 140,
            height: 100,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                // LEFT: valve icon + name + optional last-opened time
                SizedBox(
                  width: 70,
                  height: 100,
                  child: Stack(
                    clipBehavior: Clip.none,
                    alignment: Alignment.center,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: GestureDetector(
                              onTap: () => _openSensorsPopover(
                                context,
                                hasAnySensor: hasAnySensor,
                                popoverHeight: hasAnySensor ? 340 : 70,
                              ),
                              child: SizedBox(
                                width: 70,
                                height: 70,
                                child: AppConstants.getAsset(
                                  'valve_cws',
                                  valve.status,
                                  '',
                                  valve.completePercent,
                                ),
                              ),
                            ),
                          ),
                          Text(
                            valve.name,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                      ...buildSensorPositioned(),
                    ],
                  ),
                ),

                // RIGHT: water source icon + level + float switch
                SizedBox(
                  width: 70,
                  height: 100,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: 70,
                            height: 70,
                            child: AppConstants.getAsset(
                              'source',
                              0,
                              'After Valve',
                              0,
                            ),
                          ),
                          Text(
                            valve.waterSources[0].name,
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.black54,
                            ),
                          ),
                        ],
                      ),
                      if (valve.waterSources[0].level.isNotEmpty) ...[
                        Positioned(
                          top: 20,
                          left: 2,
                          right: 2,
                          child: Consumer<MqttPayloadProvider>(
                            builder: (_, provider, __) {
                              final sensorUpdate = provider
                                  .getSensorUpdatedValve(valve
                                  .waterSources[0].level[0].sNo
                                  .toString());
                              final parts = sensorUpdate?.split(',') ?? [];

                              if (parts.length > 1) {
                                valve.waterSources[0].level.first.value =
                                parts[1];
                              }

                              return Container(
                                height: 17,
                                decoration: BoxDecoration(
                                  color: Colors.yellow,
                                  borderRadius: BorderRadius.circular(2),
                                  border: Border.all(
                                    color: Colors.grey,
                                    width: 0.5,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    MyFunction().getUnitByParameter(
                                      context,
                                      'Level Sensor',
                                      valve.waterSources[0].level.first.value
                                          .toString(),
                                    ) ??
                                        '',
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                        Positioned(
                          top: 43,
                          left: 18,
                          right: 18,
                          child: Consumer<MqttPayloadProvider>(
                            builder: (_, provider, __) {
                              final sensorUpdate = provider
                                  .getSensorUpdatedValve(valve
                                  .waterSources[0].level[0].sNo
                                  .toString());
                              final parts = sensorUpdate?.split(',') ?? [];

                              if (parts.length > 2) {
                                valve.waterSources[0].level.first.value =
                                parts[2];
                              }

                              return Container(
                                height: 17,
                                decoration: BoxDecoration(
                                  color: Colors.yellow,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: Colors.grey,
                                    width: 0.5,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    '${valve.waterSources[0].level.first.value}%',
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      if (valve.waterSources.isNotEmpty)
                        FloatSwitchPopover(
                          source: valve.waterSources[0],
                          popoverUpdateNotifier: popoverUpdateNotifier,
                          isMobile: false,
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        }

        // ---- Plain valve (no water source) layout ----
        return SizedBox(
          width: 70,
          height: 100,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      onTap: () => _openSensorsPopover(
                        context,
                        popoverHeight: hasAnySensor ? 340 : 70,
                        hasAnySensor: hasAnySensor,
                      ),
                      child: SizedBox(
                        width: 70,
                        height: 70,
                        child: AppConstants.getAsset(
                          isLastValve ? 'valve_lj' : 'valve',
                          valve.status,
                          '',
                          valve.completePercent,
                        ),
                      ),
                    ),
                  ),
                  Text(
                    valve.name,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.black54,
                    ),
                  ),
                ],
              ),
              ...buildSensorPositioned(popoverHeight: 340),
            ],
          ),
        );
      },
    );
  }
}*/
