import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tuple/tuple.dart';

import '../../../models/customer/site_model.dart';
import '../../../StateManagement/duration_notifier.dart';
import '../../../StateManagement/mqtt_payload_provider.dart';
import 'fert_layout.dart';

/// Channel colour by status. TODO: check codes 2-4 against your controller.
Color channelStatusColor(int status) {
  switch (status) {
    case 1:
      return const Color(0xFF22C55E); // injecting
    case 2:
      return const Color(0xFF3B82F6); // completed
    case 3:
      return const Color(0xFFEAB308); // pending
    case 4:
      return const Color(0xFFDC2626); // fault
    default:
      return const Color(0xFF9CA3AF); // off
  }
}

class ChannelWidget extends StatelessWidget {
  final Channel channel;
  final int cIndex, channelLength;
  final List<Agitator> agitator;
  final String siteSno;
  final bool isMobile;

  const ChannelWidget({
    super.key,
    required this.channel,
    required this.cIndex,
    required this.channelLength,
    required this.agitator,
    required this.siteSno,
    required this.isMobile,
  });

  /// One agitator per channel -> its own; otherwise the first one is shared.
  Agitator? get _myAgitator {
    if (agitator.isEmpty) return null;
    if (agitator.length >= channelLength && cIndex < agitator.length) {
      return agitator[cIndex];
    }
    return agitator.first;
  }

  @override
  Widget build(BuildContext context) {
    return Selector<MqttPayloadProvider, Tuple2<String?, String?>>(
      selector: (_, provider) => Tuple2(
        provider.getChannelOnOffStatus(channel.sNo.toString()),
        provider.getChannelOtherData(channel.sNo.toString()),
      ),
      builder: (_, data, __) {
        final statusParts = data.item1?.split(',') ?? [];
        if (statusParts.length > 1) {
          channel.status = int.tryParse(statusParts[1]) ?? 0;
        }

        final otherParts = data.item2?.split(',') ?? [];
        if (otherParts.length >= 7) {
          channel.frtMethod = otherParts[1];
          channel.duration = otherParts[2];
          channel.completedDrQ = otherParts[3];
          channel.onTime = otherParts[4];
          channel.offTime = otherParts[5];
          channel.flowRateLpH = otherParts[6];
        }

        final color = channelStatusColor(channel.status);
        final running =
            channel.status == 1 && channel.completedDrQ != '00:00:00';
        final ag = _myAgitator;

        return SizedBox(
          width: kChannelW,
          height: kFertBodyH,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // tank + agitator + injector
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: 50,
                child: ag == null
                    ? _ChannelTank(color: color, hasAgitator: false, agitatorOn: false)
                    : _AgitatorStatus(
                  agitator: ag,
                  builder: (on) => Tooltip(
                    message: '${ag.name} : ${on ? 'ON' : 'OFF'}',
                    child: _ChannelTank(
                      color: color,
                      hasAgitator: true,
                      agitatorOn: on,
                    ),
                  ),
                ),
              ),

              // channel number (left of the shaft)
              Positioned(
                top: 15,
                left: 19,
                child: CircleAvatar(
                  radius: 7,
                  backgroundColor: Colors.white.withValues(alpha: 0.9),
                  child: Text(
                    '${cIndex + 1}',
                    style: const TextStyle(fontSize: 9, fontWeight: FontWeight.bold),
                  ),
                ),
              ),

              // duration
              Positioned(
                top: 54,
                left: 14,
                width: 54,
                child: Center(
                  child: Text(
                    channel.duration,
                    style: const TextStyle(
                        color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              // flow rate
              Positioned(
                top: 67,
                left: 14,
                width: 54,
                child: Center(
                  child: Text(
                    '${channel.flowRateLpH}-lph',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        color: Colors.black, fontSize: 9, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              // dosing meters
              if (channel.dosingMeter.isNotEmpty)
                Positioned(
                  top: 80,
                  left: 14,
                  width: 54,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final dm in channel.dosingMeter) _DosingMeterValue(meter: dm),
                    ],
                  ),
                ),
              // completed amount while running
              if (running)
                Positioned(
                  top: 96,
                  left: 14,
                  width: 54,
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.greenAccent,
                      borderRadius: BorderRadius.circular(2),
                      border: Border.all(color: Colors.grey, width: .5),
                    ),
                    child: ChangeNotifierProvider(
                      create: (_) => IncreaseDurationNotifier(
                        channel.duration,
                        channel.completedDrQ,
                        double.tryParse(channel.flowRateLpH) ?? 0,
                      ),
                      child: Consumer<IncreaseDurationNotifier>(
                        builder: (context, n, _) => Center(
                          child: Text(
                            channel.frtMethod == '1' || channel.frtMethod == '3'
                                ? n.onCompletedDrQ
                                : '${n.onCompletedDrQ} L',
                            style: const TextStyle(
                                color: Colors.black, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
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

/// Listens to one agitator's MQTT status.
class _AgitatorStatus extends StatelessWidget {
  final Agitator agitator;
  final Widget Function(bool on) builder;
  const _AgitatorStatus({required this.agitator, required this.builder});

  @override
  Widget build(BuildContext context) {
    return Selector<MqttPayloadProvider, String?>(
      selector: (_, p) => p.getAgitatorOnOffStatus(agitator.sNo.toString()),
      builder: (_, status, __) {
        final parts = status?.split(',') ?? [];
        if (parts.length > 1) {
          agitator.status = int.tryParse(parts[1]) ?? agitator.status;
        }
        return builder(agitator.status == 1);
      },
    );
  }
}

/// Tank drawing; animates the agitator while it is on.
class _ChannelTank extends StatefulWidget {
  final Color color;
  final bool hasAgitator;
  final bool agitatorOn;
  const _ChannelTank({
    required this.color,
    required this.hasAgitator,
    required this.agitatorOn,
  });

  @override
  State<_ChannelTank> createState() => _ChannelTankState();
}

class _ChannelTankState extends State<_ChannelTank>
    with SingleTickerProviderStateMixin {
  late final AnimationController _mix = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.agitatorOn) _mix.repeat();
  }

  @override
  void didUpdateWidget(covariant _ChannelTank old) {
    super.didUpdateWidget(old);
    if (widget.agitatorOn && !_mix.isAnimating) {
      _mix.repeat();
    } else if (!widget.agitatorOn && _mix.isAnimating) {
      _mix.stop();
    }
  }

  @override
  void dispose() {
    _mix.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(end: widget.color),
      duration: const Duration(milliseconds: 400),
      builder: (_, c, __) => CustomPaint(
        painter: _ChannelPainter(
          c ?? widget.color,
          hasAgitator: widget.hasAgitator,
          agitatorOn: widget.agitatorOn,
          mix: widget.agitatorOn ? _mix : null,
        ),
      ),
    );
  }
}

/// Fert tank + agitator (motor, shaft, paddle) + injector valve.
class _ChannelPainter extends CustomPainter {
  final Color color;
  final bool hasAgitator;
  final bool agitatorOn;
  final Animation<double>? mix;

  _ChannelPainter(
      this.color, {
        required this.hasAgitator,
        required this.agitatorOn,
        this.mix,
      }) : super(repaint: mix);

  static const _metal = Color(0xFF9CA3AF);
  static const _metalMid = Color(0xFF6B7280);
  static const _metalDark = Color(0xFF374151);

  @override
  void paint(Canvas canvas, Size size) {
    final dark = Color.lerp(color, Colors.black, 0.4)!;
    final t = mix?.value ?? 0;

    // ---- tank body ----
    final body = RRect.fromLTRBR(16, 10, 54, 34, const Radius.circular(4));
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFF9FAFB), Color(0xFFE5E7EB), Color(0xFFD1D5DB)],
        ).createShader(body.outerRect),
    );

    // ---- liquid (70 %), ripples while the agitator runs ----
    const top = 34 - 24 * 0.7;
    final liquid = Path()..moveTo(16, top);
    for (double x = 16; x <= 54; x += 2) {
      final wave = agitatorOn ? 1.3 * math.sin((x - 16) / 38 * 3 * math.pi + t * 2 * math.pi) : 0.0;
      liquid.lineTo(x, top + wave);
    }
    liquid
      ..lineTo(54, 34)
      ..lineTo(16, 34)
      ..close();

    canvas.save();
    canvas.clipRRect(body);
    canvas.drawPath(
      liquid,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color.lerp(color, Colors.white, 0.3)!, color],
        ).createShader(const Rect.fromLTRB(16, top, 54, 34)),
    );

    // ---- agitator shaft + paddle (inside the tank) ----
    if (hasAgitator) {
      final shaft = Paint()
        ..color = _metalDark
        ..strokeWidth = 1.6;
      canvas.drawLine(const Offset(35, 10), const Offset(35, 30), shaft);

      // two blades, foreshortened to look like they spin
      final a = t * 2 * math.pi;
      final blade = Paint()
        ..color = _metalDark
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round;
      final w1 = 8 * math.cos(a);
      final w2 = 8 * math.sin(a);
      canvas.drawLine(Offset(35 - w1, 29.5), Offset(35 + w1, 29.5), blade);
      canvas.drawLine(Offset(35 - w2, 29.5), Offset(35 + w2, 29.5),
          blade..color = _metalMid);
      canvas.drawCircle(const Offset(35, 29.5), 1.6, Paint()..color = _metalDark);
    }
    canvas.restore();

    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = _metalDark,
    );

    // ---- lid ----
    canvas.drawRRect(
      RRect.fromLTRBR(14, 7, 56, 11, const Radius.circular(2)),
      Paint()..color = _metalMid,
    );

    // ---- agitator motor on the lid ----
    if (hasAgitator) {
      final motor = RRect.fromLTRBR(29, 0, 41, 7.5, const Radius.circular(1.5));
      canvas.drawRRect(
        motor,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFFE5E7EB), _metal, _metalMid],
          ).createShader(motor.outerRect),
      );
      canvas.drawRRect(
        motor,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = _metalDark,
      );
      // status band: green when mixing
      canvas.drawRect(
        const Rect.fromLTRB(29.5, 4.5, 40.5, 7),
        Paint()..color = agitatorOn ? const Color(0xFF22C55E) : const Color(0xFFD1D5DB),
      );
    }

    // ---- outlet neck + injector valve ----
    canvas.drawRect(const Rect.fromLTRB(33, 34, 37, 36.5), Paint()..color = _metalMid);
    canvas.drawCircle(const Offset(35, 40.5), 4.5, Paint()..color = color);
    canvas.drawCircle(
      const Offset(35, 40.5),
      4.5,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = dark,
    );
    canvas.drawLine(
      const Offset(32, 40.5),
      const Offset(38, 40.5),
      Paint()
        ..color = Colors.white
        ..strokeWidth = 1.2,
    );
  }

  @override
  bool shouldRepaint(covariant _ChannelPainter old) =>
      old.color != color ||
          old.hasAgitator != hasAgitator ||
          old.agitatorOn != agitatorOn ||
          old.mix != mix;
}

class _DosingMeterValue extends StatelessWidget {
  final DosingMeterModel meter;
  const _DosingMeterValue({required this.meter});

  @override
  Widget build(BuildContext context) {
    return Selector<MqttPayloadProvider, String?>(
      selector: (_, provider) => provider.getSensorUpdatedValve(meter.sNo.toString()),
      builder: (_, data, __) {
        final parts = data?.split(',') ?? [];
        if (parts.length > 1) meter.value = parts[1];

        return Tooltip(
          message: meter.name,
          child: Container(
            height: 14,
            width: 54,
            margin: const EdgeInsets.only(bottom: 1),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: Colors.grey.shade200, width: .5),
            ),
            child: Center(
              child: Text(
                '${meter.value} - lpm',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.black, fontSize: 9, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        );
      },
    );
  }
}

/*
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tuple/tuple.dart';
import '../../../models/customer/site_model.dart';
import '../../../StateManagement/duration_notifier.dart';
import '../../../StateManagement/mqtt_payload_provider.dart';
import '../../../utils/constants.dart';


class ChannelWidget extends StatelessWidget {
  final Channel channel;
  final int cIndex, channelLength;
  final List<Agitator> agitator;
  final String siteSno;
  final bool isMobile;
  const ChannelWidget({super.key, required this.channel, required this.cIndex,
    required this.channelLength, required this.agitator, required this.siteSno,
    required this.isMobile});

  @override
  Widget build(BuildContext context) {
    return Selector<MqttPayloadProvider, Tuple2<String?, String?>>(
      selector: (_, provider) => Tuple2(
        provider.getChannelOnOffStatus(channel.sNo.toString()),
        provider.getChannelOtherData(channel.sNo.toString()),
      ),

      builder: (_, data, __) {
        final status = data.item1;
        final other = data.item2;

        final statusParts = status?.split(',') ?? [];
        if (statusParts.length > 1) {
          channel.status = int.tryParse(statusParts[1]) ?? 0;
        }

        final otherParts = other?.split(',') ?? [];
        if (otherParts.isNotEmpty) {
          channel.frtMethod = otherParts[1];
          channel.duration = otherParts[2];
          channel.completedDrQ = otherParts[3];
          channel.onTime = otherParts[4];
          channel.offTime = otherParts[5];
          channel.flowRateLpH = otherParts[6];
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 70,
              height: 120,
              child: Stack(
                children: [
                  Image.asset(AppConstants.getFertilizerChannelImage(cIndex, channel.status,
                      channelLength, agitator, isMobile)),
                  Positioned(
                    top: 52,
                    left: 6,
                    child: CircleAvatar(
                      radius: 8,
                      backgroundColor: Colors.teal.shade100,
                      child: Text('${cIndex+1}', style: const TextStyle(fontSize: 10, fontWeight: FontWeight.bold),),
                    ),
                  ),
                  Positioned(
                    top: 50,
                    left: 18,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      width: 60,
                      child: Center(
                        child: Text(channel.duration, style: const TextStyle(
                          color: Colors.black,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    top: 65,
                    left: 18,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(3),
                      ),
                      width: 60,
                      child: Center(
                        child: Text('${channel.flowRateLpH}-lph', style: const TextStyle(
                          color: Colors.black,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                        ),
                      ),
                    ),
                  ),
                  if (channel.dosingMeter.isNotEmpty)
                    Positioned(
                      top: 78,
                      left: 18,
                      child: SizedBox(
                        width: 60,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final dm in channel.dosingMeter)
                              _DosingMeterValue(meter: dm),
                          ],
                        ),
                      ),
                    ),
                  channel.status == 1 && channel.completedDrQ !='00:00:00' ?
                  Positioned(
                    top: 97,
                    left: 0,
                    child: Container(
                      width: 55,
                      decoration: BoxDecoration(
                        color:Colors.greenAccent,
                        borderRadius: const BorderRadius.all(Radius.circular(2)),
                        border: Border.all(color: Colors.grey, width: .50,),
                      ),
                      child: ChangeNotifierProvider(
                        create: (_) => IncreaseDurationNotifier(channel.duration, channel.completedDrQ, double.parse(channel.flowRateLpH)),
                        child: Stack(
                          children: [
                            Consumer<IncreaseDurationNotifier>(
                              builder: (context, durationNotifier, _) {
                                return Center(
                                  child: Text(channel.frtMethod=='1' || channel.frtMethod=='3'?
                                  durationNotifier.onCompletedDrQ :
                                  '${durationNotifier.onCompletedDrQ} L',
                                    style: const TextStyle(
                                      color: Colors.black,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                  ):
                  const SizedBox(),
                ],
              ),
            ),

            if(!isMobile)...[
              if(kIsWeb)...[
                const SizedBox(height: 4),
                Container(width: 70, height: 1, color: Colors.grey.shade300),
                const SizedBox(height: 3.5),
                Container(width: 70, height: 1, color: Colors.grey.shade300),
              ]
            ]
          ],
        );
      },
    );
  }
}

class _DosingMeterValue extends StatelessWidget {
  final DosingMeterModel meter;
  const _DosingMeterValue({required this.meter});

  @override
  Widget build(BuildContext context) {
    return Selector<MqttPayloadProvider, String?>(
      selector: (_, provider) => provider.getSensorUpdatedValve(meter.sNo.toString()),
      builder: (_, data, __) {
        final parts = data?.split(',') ?? [];
        if (parts.length > 1) {
          meter.value = parts[1];
        }

        return Tooltip(
          message: meter.name,
          child: Container(
            height: 14,
            width: 60,
            margin: const EdgeInsets.only(bottom: 1),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(3),
              border: Border.all(color: Colors.grey.shade200, width: .5),
            ),
            child: Center(
              child: Text(
                '${meter.value} - lpm',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.black,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}*/
