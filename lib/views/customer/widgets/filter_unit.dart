import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:oro_drip_irrigation/views/common/user_dashboard/widgets/pipe_painter.dart';
import 'package:oro_drip_irrigation/views/common/user_dashboard/widgets/sensor_icons.dart';
import 'package:provider/provider.dart';
import 'package:tuple/tuple.dart';

import '../../../models/customer/site_model.dart';
import '../../../StateManagement/duration_notifier.dart';
import '../../../StateManagement/mqtt_payload_provider.dart';

/// ΔP (in - out) at or above this = filters dirty, backwash needed.
const double kFilterDpLimit = 0.5; // bar

// ============================================================
// FILTER (sits in a 67 x 120 pipe tile, hangs under the main line)
// ============================================================
class FilterUnit extends StatelessWidget {
  final Filters filter;
  final String siteSno;
  final bool waterOn;  // water reaches the filter station
  final bool showDp;   // last filter shows the site ΔP

  const FilterUnit({
    super.key,
    required this.filter,
    required this.siteSno,
    required this.waterOn,
    this.showDp = false,
  });

  @override
  Widget build(BuildContext context) {
    return Selector<MqttPayloadProvider, Tuple2<String?, String?>>(
      selector: (_, p) => Tuple2(
        p.getFilterOnOffStatus(filter.sNo.toString()),
        p.getFilterOtherData(siteSno),
      ),
      builder: (_, data, __) {
        final statusParts = data.item1?.split(',') ?? [];
        final otherParts = data.item2?.split(',') ?? [];

        if (statusParts.length > 1) {
          filter.status = int.tryParse(statusParts[1]) ?? 0;
        }
        if (otherParts.length >= 4) {
          filter.defPrsVal = otherParts[3];
        }

        // same logic as your old FilterWidget
        int siteStatus = 0;
        if (filter.status == 1) {
          if (otherParts.length >= 4) {
            final v = int.tryParse(otherParts[1]) ?? 0;
            siteStatus = v < 0 ? 0 : v;
            filter.onDelayLeft = otherParts[2];
          }
        } else if (otherParts.length >= 4) {
          if (otherParts[1] == '-1') {
            siteStatus = 1;
            filter.onDelayLeft = otherParts[2];
          } else {
            filter.onDelayLeft = '00:00:00';
          }
        }

        final backwash = filter.status == 1;
        final startingSoon = otherParts.length >= 4 && otherParts[1] == '-1';
        final showTimer = filter.onDelayLeft != '00:00:00' && siteStatus != 0;

        final (Color color, String label) = backwash
            ? (const Color(0xFFD97706), 'Backwash')
            : startingSoon
            ? (const Color(0xFFEAB308), 'BW starts in')
            : waterOn
            ? (const Color(0xFF3B82F6), 'Filtering')
            : (const Color(0xFF94A3B8), 'Idle');

        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Tooltip(
                message: '${filter.name} : $label',
                child: _FilterVessel(color: color, backwash: backwash),
              ),
            ),

            // ΔP from the controller (last filter only), above the line
            if (showDp)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Center(child: _DpBadge(value: filter.defPrsVal)),
              ),

            // backwash time left / start-in countdown, over the vessel
            if (showTimer)
              Positioned(
                top: 50,
                left: 6,
                right: 6,
                child: Container(
                  decoration: BoxDecoration(
                    color: backwash ? Colors.greenAccent : Colors.yellowAccent,
                    borderRadius: BorderRadius.circular(2),
                    border: Border.all(color: Colors.grey, width: .5),
                  ),
                  child: ChangeNotifierProvider(
                    key: ValueKey(filter.onDelayLeft), // restart on new value
                    create: (_) => DecreaseDurationNotifier(filter.onDelayLeft),
                    child: Consumer<DecreaseDurationNotifier>(
                      builder: (_, n, __) => Text(
                        n.onDelayLeft,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.black,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // name + state under the manifold
            Positioned(
              top: kManifoldY + 6,
              left: 2,
              right: 2,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    filter.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 10, color: Colors.black54),
                  ),
                  Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 8,
                      fontWeight: FontWeight.bold,
                      color: Color.lerp(color, Colors.black, 0.25),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// ΔP badge: amber when above the limit (= backwash needed).
class _DpBadge extends StatelessWidget {
  final String value;
  const _DpBadge({required this.value});

  @override
  Widget build(BuildContext context) {
    final dp = double.tryParse(value);
    if (dp == null) return const SizedBox.shrink();
    final high = dp >= kFilterDpLimit;

    return Tooltip(
      message: high
          ? 'ΔP $value bar – filters dirty, backwash needed'
          : 'ΔP $value bar – filters clean',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        decoration: BoxDecoration(
          color: high ? const Color(0xFFFDE68A) : const Color(0xFFE0F2FE),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: high ? const Color(0xFFD97706) : const Color(0xFF7DD3FC),
            width: 0.6,
          ),
        ),
        child: Text(
          high ? 'ΔP $value high' : 'ΔP $value',
          style: TextStyle(
            fontSize: 8,
            fontWeight: FontWeight.bold,
            color: high ? const Color(0xFF92400E) : const Color(0xFF075985),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// FILTER PRESSURE SENSOR (PressureSensor model) – sits ON the line
// ============================================================
class PressureSensorInline extends StatelessWidget {
  final PressureSensor sensor;
  const PressureSensorInline({super.key, required this.sensor});

  @override
  Widget build(BuildContext context) {
    return Selector<MqttPayloadProvider, String?>(
      selector: (_, p) => p.getSensorUpdatedValve(sensor.sNo.toString()),
      builder: (_, status, __) {
        final parts = status?.split(',') ?? [];
        if (parts.length > 1) sensor.value = parts[1];

        return SizedBox(
          width: 70,
          height: 100,
          child: Column(
            children: [
              Tooltip(
                message: sensor.name,
                child: SensorIcon(
                  type: 'Pressure Sensor',
                  value: sensor.value.toString(),
                ),
              ),
              const SizedBox(height: 2),
              Container(
                height: 17,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: Colors.yellow,
                  borderRadius: BorderRadius.circular(2),
                  border: Border.all(color: Colors.grey, width: 0.5),
                ),
                child: Center(
                  widthFactor: 1,
                  child: Text(
                    '${sensor.value} bar',
                    style: const TextStyle(
                        fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                sensor.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 10, color: Colors.black54),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ============================================================
// vessel drawing (dirt rises while backwashing)
// ============================================================
class _FilterVessel extends StatefulWidget {
  final Color color;
  final bool backwash;
  const _FilterVessel({required this.color, required this.backwash});

  @override
  State<_FilterVessel> createState() => _FilterVesselState();
}

class _FilterVesselState extends State<_FilterVessel>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void initState() {
    super.initState();
    if (widget.backwash) _anim.repeat();
  }

  @override
  void didUpdateWidget(covariant _FilterVessel old) {
    super.didUpdateWidget(old);
    if (widget.backwash && !_anim.isAnimating) {
      _anim.repeat();
    } else if (!widget.backwash && _anim.isAnimating) {
      _anim.stop();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Color?>(
    tween: ColorTween(end: widget.color),
    duration: const Duration(milliseconds: 400),
    builder: (_, c, __) => CustomPaint(
      painter: _VesselPainter(c ?? widget.color,
          dirt: widget.backwash ? _anim : null),
    ),
  );
}

class _VesselPainter extends CustomPainter {
  final Color color;
  final Animation<double>? dirt;
  _VesselPainter(this.color, {this.dirt}) : super(repaint: dirt);

  static const _metal = Color(0xFF9CA3AF);
  static const _metalMid = Color(0xFF6B7280);
  static const _metalDark = Color(0xFF374151);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final dark = Color.lerp(color, Colors.black, 0.4)!;
    final light = Color.lerp(color, Colors.white, 0.55)!;

    Paint metal(Rect r) => Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFFE5E7EB), _metal, _metalMid],
      ).createShader(r);

    // legs
    final leg = Paint()
      ..color = _metalMid
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(cx - 8, 76), Offset(cx - 11, 88), leg);
    canvas.drawLine(Offset(cx + 8, 76), Offset(cx + 11, 88), leg);

    // nozzles
    final inN = Rect.fromLTRB(cx - 3, kFilterInY - 2, cx + 3, 38);
    final outN = Rect.fromLTRB(cx - 3, 78, cx + 3, kFilterOutY + 2);
    canvas.drawRect(inN, metal(inN));
    canvas.drawRect(outN, metal(outN));

    // vessel
    final body = RRect.fromLTRBR(
        cx - 12, 36, cx + 12, 80, const Radius.elliptical(12, 7));
    canvas.drawRRect(
      body,
      Paint()
        ..shader = LinearGradient(
          colors: [light, color, dark],
          stops: const [0, .5, 1],
        ).createShader(body.outerRect),
    );

    canvas.save();
    canvas.clipRRect(body);

    // media (sand / screen)
    final media = Rect.fromLTRB(cx - 12, 58, cx + 12, 74);
    canvas.drawRect(
        media, Paint()..color = const Color(0xFFE7D7B1).withValues(alpha: 0.9));
    final grain = Paint()..color = const Color(0xFFB8A27A);
    for (int i = 0; i < 14; i++) {
      canvas.drawCircle(
        Offset(cx - 10 + (i * 7 % 20).toDouble(), 60 + (i * 5 % 13).toDouble()),
        0.9,
        grain,
      );
    }

    // dirt rising while backwashing
    if (dirt != null) {
      final t = dirt!.value;
      for (int i = 0; i < 8; i++) {
        final p = (t + i / 8) % 1.0;
        canvas.drawCircle(
          Offset(cx - 8 + (i * 5 % 16).toDouble() + math.sin(p * 6 + i) * 1.5,
              74 - p * 34),
          1.3,
          Paint()..color = kDirtyBrown.withValues(alpha: 1 - p * 0.7),
        );
      }
    }
    canvas.restore();

    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = dark,
    );
    canvas.drawLine(
      Offset(cx - 12, 46),
      Offset(cx + 12, 46),
      Paint()
        ..color = _metalDark.withValues(alpha: 0.5)
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant _VesselPainter old) =>
      old.color != color || old.dirt != dirt;
}