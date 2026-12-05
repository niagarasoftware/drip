import 'dart:math' as math;

import 'package:oro_drip_irrigation/models/customer/site_model.dart';

/// ------------------------------------------------------------------
/// Fert tank refill model (separate from site_model.dart).
///
///   main fert source (sourceType 6) --pump--> fert tanks (sourceType 7)
///
/// Reads from the site model (FertTankSystem / FertMainSource / FertTank)
/// and only adds the fill maths:
///   * TankFillTank       – one fert tank: capacity, level, free space
///   * TankFillSource     – main source stock + the tanks it fills
///   * TankFillCalculator – litres per selected tank -> TankFillPlan
/// ------------------------------------------------------------------

/// "26.001" / 26.001 / 26.0010 -> "26.001"
String sNoKey(num v) => v.toStringAsFixed(3);

/// "82", "82.0", "82%" -> 82.0  (null if missing / not a number)
double? parseLevelPercent(String? raw) {
  if (raw == null) return null;
  final d = double.tryParse(raw.replaceAll('%', '').trim());
  return d?.clamp(0, 100).toDouble();
}

double? _levelOf(WaterSourceModel s) =>
    s.level.isNotEmpty ? parseLevelPercent(s.level.first.value) : null;

// ==================================================================
// Tank / source
// ==================================================================

class TankFillTank {
  final double sNo;
  final String name;
  final double capacity; // litres
  final double? levelPercent; // 0..100, null = no level sensor
  final List<double> inletValves; // inletTankValve sNo's
  final List<FertNutrient> nutrients; // what this tank holds

  const TankFillTank({
    required this.sNo,
    required this.name,
    required this.capacity,
    required this.levelPercent,
    required this.inletValves,
    this.nutrients = const [],
  });

  /// From a fert tank source (sourceType 7) – works for drawn and
  /// not-drawn tanks alike.
  factory TankFillTank.fromSource(WaterSourceModel s) => TankFillTank(
    sNo: s.sNo,
    name: s.name,
    capacity: s.tankCapacity,
    levelPercent: _levelOf(s),
    inletValves: s.inletTankValveSno,
    nutrients: s.nutrients,
  );

  bool holds(String nutrientId) => nutrients.any((n) => n.id == nutrientId);

  /// Needs both a capacity and a live level.
  bool get canCalculate => capacity > 0 && levelPercent != null;

  double get currentLitres =>
      canCalculate ? capacity * levelPercent! / 100 : 0;

  /// How much this tank can still take.
  double get spaceLitres =>
      canCalculate ? math.max(0, capacity - currentLitres) : 0;

  bool get isFull => canCalculate && spaceLitres < 0.5;

  /// The device fills a tank by opening its inlet valve, so a tank
  /// without one can't be filled.
  bool get hasInletValve => inletValves.isNotEmpty;

  /// Can be picked in the popover.
  bool get canFill => canCalculate && !isFull && hasInletValve;
}

class TankFillSource {
  final double sNo;
  final String name;
  final double capacity; // litres
  final double? levelPercent; // 0..100, null = no level sensor
  final List<double> pumps; // outlet pumps (fill the tanks)
  final List<TankFillTank> tanks;
  final List<FertNutrient> nutrients; // nutrients this source supplies

  const TankFillSource({
    required this.sNo,
    required this.name,
    required this.capacity,
    required this.levelPercent,
    required this.pumps,
    required this.tanks,
    this.nutrients = const [],
  });

  bool get hasNutrients => nutrients.isNotEmpty;

  /// Tanks to show for the picked nutrient.
  ///   * source has no nutrient list -> all tanks (old behaviour)
  ///   * nothing picked yet          -> none
  ///   * picked                      -> only tanks holding that nutrient
  List<TankFillTank> tanksFor(String? nutrientId) {
    if (!hasNutrients) return tanks;
    if (nutrientId == null) return const [];
    return tanks.where((t) => t.holds(nutrientId)).toList();
  }

  /// Main source [m] and the tanks it can fill. Build on every tap so the
  /// levels are current.
  ///   * source has nutrients -> every fert tank (type 7) holding one of
  ///                             them, even tanks that are not drawn
  ///   * no nutrients         -> the pump-linked tanks (m.tankSNos)
  factory TankFillSource.fromSystem(FertMainSource m, FertTankSystem system) {
    final nutrients = m.source.nutrients;
    final ids = nutrients.map((n) => n.id).toSet();

    final List<WaterSourceModel> candidates;
    if (ids.isNotEmpty) {
      candidates = system.fertTankSources
          .where((s) => s.nutrients.any((n) => ids.contains(n.id)))
          .toList();
    } else {
      final mine = m.tankSNos.map(sNoKey).toSet();
      candidates = system.tanks
          .where((t) => mine.contains(sNoKey(t.sNo)))
          .map((t) => t.source)
          .toList();
    }

    return TankFillSource(
      sNo: m.source.sNo,
      name: m.source.name,
      capacity: m.source.tankCapacity,
      levelPercent: _levelOf(m.source),
      pumps: m.pumps.map((p) => p.sNo).toList(),
      nutrients: nutrients,
      tanks: candidates.map(TankFillTank.fromSource).toList(),
    );
  }

  bool get hasLevel => capacity > 0 && levelPercent != null;

  /// Litres in the main source now. Null = unknown, then the plan is
  /// limited by the tanks' free space only.
  double? get availableLitres =>
      hasLevel ? capacity * levelPercent! / 100 : null;
}

// ==================================================================
// Plan
// ==================================================================

class TankFillLine {
  final TankFillTank tank;
  final double requested; // asked for (<= free space)
  final double planned; // will be sent (<= main source stock)

  const TankFillLine({
    required this.tank,
    required this.requested,
    required this.planned,
  });

  /// Main source ran out before this tank got everything.
  bool get limitedBySource => planned + 0.01 < requested;

  /// Tank level after the fill, in %.
  double get levelAfterPercent => tank.capacity <= 0
      ? 0
      : ((tank.currentLitres + planned) / tank.capacity * 100).clamp(0, 100);
}

class TankFillPlan {
  final TankFillSource source;
  final List<TankFillLine> lines;
  final double? available;
  final FertNutrient? nutrient; // picked nutrient (null = no nutrient list)

  const TankFillPlan({
    required this.source,
    required this.lines,
    required this.available,
    this.nutrient,
  });

  double get totalRequested => lines.fold(0, (a, l) => a + l.requested);
  double get totalPlanned => lines.fold(0, (a, l) => a + l.planned);
  bool get shortage => lines.any((l) => l.limitedBySource);

  double? get sourceAfter =>
      available == null ? null : math.max(0, available! - totalPlanned);

  bool get canStart => lines.isNotEmpty && totalPlanned > 0;
}

class TankFillCalculator {
  /// [selected]  tank sNo's in pick order. One pump fills them one after
  ///             another, so when the main source is short the
  ///             first-picked tanks are filled first.
  /// [requested] optional litres per tank (key = sNoKey(tank.sNo));
  ///             missing = fill to full. Capped at the tank's free space.
  /// [reserve]   litres to keep in the main source.
  /// [nutrientId] picked nutrient; tanks that don't hold it are ignored.
  static TankFillPlan plan({
    required TankFillSource source,
    required List<double> selected,
    Map<String, double> requested = const {},
    double reserve = 0,
    String? nutrientId,
  }) {
    final byKey = {
      for (final t in source.tanksFor(nutrientId)) sNoKey(t.sNo): t
    };
    final nutrient =
        source.nutrients.where((n) => n.id == nutrientId).firstOrNull;
    final available = source.availableLitres;
    double left = available == null
        ? double.infinity
        : math.max(0, available - reserve);

    final lines = <TankFillLine>[];
    for (final s in selected) {
      final tank = byKey[sNoKey(s)];
      if (tank == null || !tank.canFill) continue;

      final want = requested[sNoKey(s)] ?? tank.spaceLitres;
      final req = want.clamp(0, tank.spaceLitres).toDouble();
      final planned = math.min(req, left);
      left -= planned;

      lines.add(TankFillLine(tank: tank, requested: req, planned: planned));
    }
    return TankFillPlan(
      source: source,
      lines: lines,
      available: available,
      nutrient: nutrient,
    );
  }
}

// ==================================================================
// What the Fill button sends to the device
// ==================================================================

/// One tank to fill: open [inletValveSNo] and run [pumpSNo] until
/// [litres] have gone into the tank.
class TankFillCommand {
  final double pumpSNo; // main fert source pump
  final double tankSNo; // fert tank (sourceType 7)
  final String tankName;
  final double inletValveSNo; // tank inlet valve to open
  final double litres; // litres to fill
  final String? nutrientId;

  const TankFillCommand({
    required this.pumpSNo,
    required this.tankSNo,
    required this.tankName,
    required this.inletValveSNo,
    required this.litres,
    this.nutrientId,
  });

  /// Litres rounded to 1 decimal, as sent.
  String get litresText => litres.toStringAsFixed(1);

  Map<String, dynamic> toJson() => {
    'pump': sNoKey(pumpSNo),
    'tank': sNoKey(tankSNo),
    'inletValve': sNoKey(inletValveSNo),
    'litres': litresText,
    if (nutrientId != null) 'nutrient': nutrientId,
  };

  @override
  String toString() =>
      'pump ${sNoKey(pumpSNo)} -> $tankName (${sNoKey(tankSNo)}) via valve '
          '${sNoKey(inletValveSNo)}: $litresText L';
}

/// Everything the Fill button hands over.
class TankFillRequest {
  final double pumpSNo;
  final List<TankFillCommand> commands; // in fill order
  final TankFillPlan plan; // for UI / logging (totals, nutrient, ...)

  const TankFillRequest({
    required this.pumpSNo,
    required this.commands,
    required this.plan,
  });

  double get totalLitres => commands.fold(0, (a, c) => a + c.litres);

  /// Device payload. One entry per tank, in fill order:
  ///   inletTankValveSNo,pumpSNo,litres
  ///   e.g. "48.001,5.004,90.0"                    (one tank)
  ///        "48.001,5.004,90.0;48.003,5.004,120.0" (two tanks)
  String toPayloadString() => commands
      .map((c) => [
    sNoKey(c.inletValveSNo),
    sNoKey(c.pumpSNo),
    c.litresText,
  ].join(','))
      .join(';');
}

extension TankFillPlanRequest on TankFillPlan {
  /// Turns the plan into device commands for [pumpSNo].
  /// Tanks getting 0 L are left out; each tank uses its first inlet valve.
  TankFillRequest toRequest({required double pumpSNo}) => TankFillRequest(
    pumpSNo: pumpSNo,
    plan: this,
    commands: [
      for (final l in lines)
        if (l.planned > 0 && l.tank.hasInletValve)
          TankFillCommand(
            pumpSNo: pumpSNo,
            tankSNo: l.tank.sNo,
            tankName: l.tank.name,
            inletValveSNo: l.tank.inletValves.first,
            litres: l.planned,
            nutrientId: nutrient?.id,
          ),
    ],
  );
}