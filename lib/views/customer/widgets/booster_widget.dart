import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../StateManagement/mqtt_payload_provider.dart';
import '../../../models/customer/site_model.dart';
import 'fert_layout.dart';

class BoosterWidget extends StatelessWidget {
  final FertilizerSiteModel fertilizerSite;
  final bool isMobile;
  const BoosterWidget({
    super.key,
    required this.fertilizerSite,
    required this.isMobile,
  });

  @override
  Widget build(BuildContext context) {
    return Selector<MqttPayloadProvider, String?>(
      selector: (_, provider) => provider.getBoosterPumpOnOffStatus(
          fertilizerSite.boosterPump[0].sNo.toString()),
      builder: (_, status, __) {
        final statusParts = status?.split(',') ?? [];
        if (statusParts.length > 1) {
          fertilizerSite.boosterPump[0].status =
              int.tryParse(statusParts[1]) ?? 0;
        }
        final pumpStatus = fertilizerSite.boosterPump[0].status;

        return SizedBox(
          width: kBoosterW,
          height: kFertBodyH,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // booster pump drawing
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 46,
                child: Tooltip(
                  message: fertilizerSite.boosterPump[0].name,
                  child: _BoosterIcon(status: pumpStatus),
                ),
              ),

              // EC
              if (fertilizerSite.ec?.isNotEmpty ?? false)
                Positioned(
                  top: 54,
                  left: 14,
                  child: _SensorValue(
                    label: 'Ec',
                    sNo: fertilizerSite.ec![0].sNo.toString(),
                    onValue: (v) => fertilizerSite.ec![0].value = v,
                    current: () => fertilizerSite.ec![0].value.toString(),
                  ),
                ),

              // pH
              if (fertilizerSite.ph?.isNotEmpty ?? false)
                Positioned(
                  top: 68,
                  left: 14,
                  child: _SensorValue(
                    label: 'pH',
                    sNo: fertilizerSite.ph![0].sNo.toString(),
                    onValue: (v) => fertilizerSite.ph![0].value = v,
                    current: () => fertilizerSite.ph![0].value.toString(),
                  ),
                ),

              // selector
              if (fertilizerSite.selector.isNotEmpty)
                Positioned(
                  top: 84,
                  left: 14,
                  child: Container(
                    width: 50,
                    height: 22,
                    decoration: BoxDecoration(
                      color: switch (fertilizerSite.selector[0].status) {
                        0 => Colors.grey.shade300,
                        1 => Colors.greenAccent,
                        2 => Colors.orangeAccent,
                        _ => Colors.redAccent,
                      },
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Center(
                      child: Text(
                        fertilizerSite.selector[0].name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.black, fontSize: 9),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _SensorValue extends StatelessWidget {
  final String label;
  final String sNo;
  final void Function(String) onValue;
  final String Function() current;

  const _SensorValue({
    required this.label,
    required this.sNo,
    required this.onValue,
    required this.current,
  });

  @override
  Widget build(BuildContext context) {
    return Selector<MqttPayloadProvider, String?>(
      selector: (_, p) => p.getSensorUpdatedValve(sNo),
      builder: (_, status, __) {
        final parts = status?.split(',') ?? [];
        if (parts.length > 1) onValue(parts[1]);
        final v = double.tryParse(current());
        return SizedBox(
          width: 54,
          child: Row(
            children: [
              Text('$label : ',
                  style: const TextStyle(fontSize: 10, color: Colors.black45)),
              Text(
                v == null ? '-' : v.toStringAsFixed(2),
                style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// Drawn booster pump: suction on top, discharge at the bottom.
class _BoosterIcon extends StatefulWidget {
  final int status;
  const _BoosterIcon({required this.status});

  @override
  State<_BoosterIcon> createState() => _BoosterIconState();
}

class _BoosterIconState extends State<_BoosterIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 600),
  );

  bool get _on => widget.status == 1;

  @override
  void initState() {
    super.initState();
    if (_on) _spin.repeat();
  }

  @override
  void didUpdateWidget(covariant _BoosterIcon old) {
    super.didUpdateWidget(old);
    if (_on && !_spin.isAnimating) {
      _spin.repeat();
    } else if (!_on && _spin.isAnimating) {
      _spin.stop();
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  Color get _color {
    switch (widget.status) {
      case 1:
        return const Color(0xFF22C55E); // on
      case 2:
        return const Color(0xFFDC2626); // fault
      default:
        return const Color(0xFF9CA3AF); // off
    }
  }

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BoosterPainter(_color, spin: _on ? _spin : null),
  );
}

class _BoosterPainter extends CustomPainter {
  final Color color;
  final Animation<double>? spin;
  _BoosterPainter(this.color, {this.spin}) : super(repaint: spin);

  static const _metal = Color(0xFF9CA3AF);
  static const _metalMid = Color(0xFF6B7280);
  static const _metalDark = Color(0xFF374151);

  Paint _metalGrad(Rect r) => Paint()
    ..shader = const LinearGradient(
      colors: [Color(0xFFE5E7EB), _metal, _metalMid],
      stops: [0, .45, 1],
    ).createShader(r);

  @override
  void paint(Canvas canvas, Size size) {
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = _metalDark;
    final dark = Color.lerp(color, Colors.black, 0.4)!;
    final light = Color.lerp(color, Colors.white, 0.45)!;

    // suction neck (top) and discharge neck (bottom)
    const inNeck = Rect.fromLTRB(31, kBoosterTop, 39, 12);
    const outNeck = Rect.fromLTRB(31, 34, 39, kBoosterBottom);
    canvas.drawRect(inNeck, _metalGrad(inNeck));
    canvas.drawRect(inNeck, edge);
    canvas.drawRect(outNeck, _metalGrad(outNeck));
    canvas.drawRect(outNeck, edge);

    // motor on the right
    const shaft = Rect.fromLTRB(44, 20, 48, 26);
    canvas.drawRect(shaft, Paint()..color = _metalDark);
    final motor = RRect.fromLTRBR(47, 14, 65, 32, const Radius.circular(2));
    canvas.drawRRect(motor, _metalGrad(motor.outerRect));
    canvas.drawRRect(motor, edge);
    final fin = Paint()
      ..color = _metalDark.withValues(alpha: 0.35)
      ..strokeWidth = 0.8;
    for (double y = 17; y <= 29; y += 3) {
      canvas.drawLine(Offset(49, y), Offset(63, y), fin);
    }

    // volute (status colour)
    const c = Offset(35, 23);
    canvas.drawCircle(
      c,
      12,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.5),
          colors: [light, color, dark],
          stops: const [0, .55, 1],
        ).createShader(Rect.fromCircle(center: c, radius: 12)),
    );
    canvas.drawCircle(
      c,
      12,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = dark,
    );

    // impeller window
    canvas.drawCircle(c, 6, Paint()..color = Colors.white);
    final a0 = (spin?.value ?? 0) * 2 * math.pi;
    final blade = Paint()
      ..color = dark
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 3; i++) {
      final a = a0 + i * 2 * math.pi / 3;
      canvas.drawLine(c, c + Offset(math.cos(a), math.sin(a)) * 4.6, blade);
    }
    canvas.drawCircle(c, 1.3, Paint()..color = _metalDark);
  }

  @override
  bool shouldRepaint(covariant _BoosterPainter old) =>
      old.color != color || old.spin != spin;
}

/*
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../StateManagement/mqtt_payload_provider.dart';
import '../../../models/customer/site_model.dart';
import '../../../utils/constants.dart';

class BoosterWidget extends StatelessWidget {
  final FertilizerSiteModel fertilizerSite;
  final bool isMobile;
  const BoosterWidget({
    super.key,
    required this.fertilizerSite, required this.isMobile
  });

  @override
  Widget build(BuildContext context) {
    return Selector<MqttPayloadProvider, String?>(
      selector: (_, provider) => provider.getBoosterPumpOnOffStatus(fertilizerSite.boosterPump[0].sNo.toString()),
      builder: (_, status, __) {

        final statusParts = status?.split(',') ?? [];
        if(statusParts.isNotEmpty){
          fertilizerSite.boosterPump[0].status = int.parse(statusParts[1]);
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.end,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            SizedBox(
                width: 70,
                height: 119,
                child : Stack(
                  children: [
                    AppConstants.getAsset('booster', fertilizerSite.boosterPump[0].status,'', 0),

                    Positioned(
                      top: 85,
                      left: 18,
                      child: fertilizerSite.selector.isNotEmpty ? Container(
                        decoration: BoxDecoration(
                          color: fertilizerSite.selector[0].status == 0? Colors.grey.shade300:
                          fertilizerSite.selector[0].status == 1? Colors.greenAccent:
                          fertilizerSite.selector[0].status == 2? Colors.orangeAccent:Colors.redAccent,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        width: 50,
                        height: 25,
                        child: Center(
                          child: Text(fertilizerSite.selector[0].name , style: const TextStyle(
                            color: Colors.black,
                            fontSize: 9,
                            fontWeight: FontWeight.normal,
                          )),
                        ),
                      ):
                      const SizedBox(),
                    ),
                    Positioned(
                      top: 50,
                      left: 18,
                      child: fertilizerSite.ec!.isNotEmpty ?
                      Selector<MqttPayloadProvider, String?>(
                        selector: (_, provider) => provider.getSensorUpdatedValve(fertilizerSite.ec![0].sNo.toString()),
                        builder: (_, status, __) {
                          final statusParts = status?.split(',') ?? [];
                          if (statusParts.isNotEmpty) {
                            fertilizerSite.ec![0].value = statusParts[1];
                          }

                          return SizedBox(
                            width: 55,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Center(child: Text('Ec : ', style: TextStyle(fontSize: 10, color: Colors.black45))),
                                Center(
                                  child: Text(
                                    double.parse('${fertilizerSite.ec?[0].value}')
                                        .toStringAsFixed(2),
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                ),
                                const SizedBox(width: 5,),
                              ],
                            ),
                          );
                        },
                      ) :
                      const SizedBox(),
                    ),
                    Positioned(
                      top: 63,
                      left: 18,
                      child: fertilizerSite.ph!.isNotEmpty ? Selector<MqttPayloadProvider, String?>(
                        selector: (_, provider) => provider.getSensorUpdatedValve(fertilizerSite.ph![0].sNo.toString()),
                        builder: (_, status, __) {
                          final statusParts = status?.split(',') ?? [];
                          if (statusParts.isNotEmpty) {
                            fertilizerSite.ph![0].value = statusParts[1];
                          }

                          return SizedBox(
                            width: 55,
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Center(child: Text('pH : ', style: TextStyle(fontSize: 10, color: Colors.black45))),
                                Center(
                                  child: Text(
                                    double.parse('${fertilizerSite.ph?[0].value}')
                                        .toStringAsFixed(2),
                                    style: const TextStyle(fontSize: 10),
                                  ),
                                ),
                                const SizedBox(width: 5,),
                              ],
                            ),
                          );
                        },
                      ) :
                      const SizedBox(),
                    ),
                  ],
                )
            ),

            if(!isMobile)...[
              if(kIsWeb)...[
                SizedBox(
                  width: 70,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      const SizedBox(width:10),
                      SizedBox(
                        width:6.5,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(width: 1, height: 10,color: Colors.grey.shade300),
                            const SizedBox(width: 3.5),
                            Container(width: 1, height: 6.5,color: Colors.grey.shade300),
                          ],
                        ),
                      ),
                      SizedBox(
                        width : 53.5,
                        child: Column(
                          children: [
                            const SizedBox(height: 5),
                            Container(width: 53.5, height: 1,color: Colors.grey.shade300),
                            const SizedBox(height: 3.5),
                            Container(width: 53.5, height: 1,color: Colors.grey.shade300),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ]
            ]
          ],
        );
      },
    );
  }
}*/
