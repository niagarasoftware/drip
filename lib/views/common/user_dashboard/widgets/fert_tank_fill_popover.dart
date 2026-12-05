import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:popover/popover.dart';

import '../../../../models/customer/fert_tank_fill_model.dart';


/// ------------------------------------------------------------------
/// Popover: pick fert tanks, see litres per tank, send to the device.
/// Opened by tapping the main fert source pump in FertTankSystemWidget.
/// ------------------------------------------------------------------

/// Opens the popover anchored to [context] (the pump tile).
void showFertTankFillPopover({
  required BuildContext context,
  required TankFillSource source,
  required double pumpSNo,
  /// Called when Fill is pressed: pump sNo + per tank inlet valve and litres.
  required Future<void> Function(TankFillRequest request) onStart,
  double reserveLitres = 0,
}) {
  // Room above / below the pump, so the popover never runs off-screen.
  final mq = MediaQuery.of(context);
  double above = 400, below = 400;
  final box = context.findRenderObject();
  if (box is RenderBox && box.hasSize) {
    final top = box.localToGlobal(Offset.zero).dy;
    above = top - mq.padding.top;
    below = mq.size.height - mq.padding.bottom - (top + box.size.height);
  }
  final goDown = below >= above;
  const arrowH = 10.0, margin = 16.0;
  final maxH = math
      .min(560.0, (goDown ? below : above) - arrowH - margin)
      .clamp(180.0, 560.0)
      .toDouble();

  showPopover(
    context: context,
    direction: goDown ? PopoverDirection.bottom : PopoverDirection.top,
    width: 380,
    constraints: BoxConstraints(maxHeight: maxH),
    arrowHeight: arrowH,
    arrowWidth: 18,
    backgroundColor: Colors.white,
    bodyBuilder: (_) => FertTankFillPopover(
      source: source,
      pumpSNo: pumpSNo,
      reserveLitres: reserveLitres,
      maxHeight: maxH,
      onStart: onStart,
    ),
  );
}

class FertTankFillPopover extends StatefulWidget {
  final TankFillSource source;
  final double pumpSNo;
  final double reserveLitres;
  final double maxHeight; // content scrolls inside this, buttons stay fixed
  final Future<void> Function(TankFillRequest request) onStart;

  const FertTankFillPopover({
    super.key,
    required this.source,
    required this.pumpSNo,
    required this.onStart,
    this.reserveLitres = 0,
    this.maxHeight = 520,
  });

  @override
  State<FertTankFillPopover> createState() => _FertTankFillPopoverState();
}

class _FertTankFillPopoverState extends State<FertTankFillPopover> {
  /// selected tank sNo's, in pick order (= fill order)
  final List<double> _selected = [];

  /// litres typed by the user per tank (missing = fill to full)
  final Map<String, double> _requested = {};
  final Map<String, TextEditingController> _ctrl = {};

  bool _sending = false;

  /// picked nutrient id (only used when the main source has nutrients)
  String? _nutrientId;

  @override
  void initState() {
    super.initState();
    // one nutrient -> pick it straight away
    final n = widget.source.nutrients;
    if (n.length == 1) _nutrientId = n.first.id;
  }

  TankFillPlan get _plan => TankFillCalculator.plan(
    source: widget.source,
    selected: _selected,
    requested: _requested,
    reserve: widget.reserveLitres,
    nutrientId: _nutrientId,
  );

  void _pickNutrient(String id) {
    if (id == _nutrientId) return;
    setState(() {
      _nutrientId = id;
      // tanks of the old nutrient are no longer valid
      _selected.clear();
      _requested.clear();
      for (final c in _ctrl.values) {
        c.dispose();
      }
      _ctrl.clear();
    });
  }

  @override
  void dispose() {
    for (final c in _ctrl.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _toggle(TankFillTank t) {
    final k = sNoKey(t.sNo);
    setState(() {
      if (_selected.any((s) => sNoKey(s) == k)) {
        _selected.removeWhere((s) => sNoKey(s) == k);
        _requested.remove(k);
        _ctrl.remove(k)?.dispose();
      } else {
        _selected.add(t.sNo);
        _ctrl[k] = TextEditingController(text: _fmt(t.spaceLitres));
      }
    });
  }

  void _onLitres(TankFillTank t, String text) {
    final k = sNoKey(t.sNo);
    final v = double.tryParse(text);
    setState(() {
      if (v == null) {
        _requested.remove(k);
      } else {
        _requested[k] = v.clamp(0, t.spaceLitres).toDouble();
      }
    });
  }

  Future<void> _start(TankFillPlan plan) async {
    final request = plan.toRequest(pumpSNo: widget.pumpSNo);
    if (request.commands.isEmpty) return;
    setState(() => _sending = true);
    try {
      await widget.onStart(request);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.maybeOf(context)
            ?.showSnackBar(SnackBar(content: Text('Failed to send: $e')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // ------------------------------------------------------------------
  @override
  Widget build(BuildContext context) {
    final src = widget.source;
    final plan = _plan;
    final linesByKey = {for (final l in plan.lines) sNoKey(l.tank.sNo): l};
    final tanks = src.tanksFor(_nutrientId);

    String? emptyText;
    if (src.hasNutrients && _nutrientId == null) {
      emptyText = 'Select a nutrient to see its tanks.';
    } else if (tanks.isEmpty) {
      emptyText = src.hasNutrients
          ? 'No fert tank holds ${plan.nutrient?.name ?? 'this nutrient'}.'
          : 'No fert tank is connected to this pump.';
    }

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: widget.maxHeight),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // ---- everything above the buttons scrolls together ----
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Fill fert tanks',
                        style: Theme.of(context).textTheme.titleMedium),
                    const SizedBox(height: 8),
                    _SourceHeader(source: src, after: plan.sourceAfter),
                    if (src.hasNutrients) ...[
                      const SizedBox(height: 10),
                      const Text('Nutrient',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final n in src.nutrients)
                            ChoiceChip(
                              label: Text(
                                '${n.name} (${src.tanksFor(n.id).length})',
                                style: const TextStyle(fontSize: 12),
                              ),
                              selected: _nutrientId == n.id,
                              onSelected: (_) => _pickNutrient(n.id),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ],
                    const Divider(height: 20),
                    if (emptyText != null)
                      Text(emptyText,
                          style:
                          const TextStyle(fontSize: 12, color: Colors.grey))
                    else
                      for (final t in tanks)
                        _TankRow(
                          tank: t,
                          order: _selected.indexWhere(
                                  (s) => sNoKey(s) == sNoKey(t.sNo)) +
                              1,
                          line: linesByKey[sNoKey(t.sNo)],
                          controller: _ctrl[sNoKey(t.sNo)],
                          onToggle: () => _toggle(t),
                          onLitres: (v) => _onLitres(t, v),
                        ),
                    const Divider(height: 20),
                    _Summary(plan: plan),
                  ],
                ),
              ),
            ),
            // ---- buttons always visible ----
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: _sending ? null : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed:
                  plan.canStart && !_sending ? () => _start(plan) : null,
                  icon: _sending
                      ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.water_drop, size: 16),
                  label: Text('Fill ${_fmt(plan.totalPlanned)} L'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ====================================================================
// pieces
// ====================================================================

String _fmt(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

class _SourceHeader extends StatelessWidget {
  final TankFillSource source;
  final double? after;
  const _SourceHeader({required this.source, required this.after});

  @override
  Widget build(BuildContext context) {
    final avail = source.availableLitres;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(source.name, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        if (avail == null)
          const Text('Level unknown – limited by tank space only',
              style: TextStyle(fontSize: 12, color: Colors.orange))
        else ...[
          _LevelBar(percent: source.levelPercent!),
          const SizedBox(height: 4),
          Text(
            'Available ${_fmt(avail)} / ${_fmt(source.capacity)} L'
                '${after != null ? '   •   after fill ${_fmt(after!)} L' : ''}',
            style: const TextStyle(fontSize: 12),
          ),
        ],
      ],
    );
  }
}

class _TankRow extends StatelessWidget {
  final TankFillTank tank;
  final int order; // 0 = not selected
  final TankFillLine? line;
  final TextEditingController? controller;
  final VoidCallback onToggle;
  final ValueChanged<String> onLitres;

  const _TankRow({
    required this.tank,
    required this.order,
    required this.line,
    required this.controller,
    required this.onToggle,
    required this.onLitres,
  });

  @override
  Widget build(BuildContext context) {
    final selected = order > 0;
    final enabled = tank.canFill;

    String status;
    if (!tank.canCalculate) {
      status = tank.capacity <= 0 ? 'No capacity set' : 'No live level';
    } else if (tank.isFull) {
      status = 'Full';
    } else if (!tank.hasInletValve) {
      status = 'No inlet valve';
    } else {
      status = 'Space ${_fmt(tank.spaceLitres)} L';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: enabled ? onToggle : null,
            child: Row(
              children: [
                Checkbox(
                  value: selected,
                  onChanged: enabled ? (_) => onToggle() : null,
                  visualDensity: VisualDensity.compact,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selected ? '$order. ${tank.name}' : tank.name,
                        style: const TextStyle(fontWeight: FontWeight.w500),
                      ),
                      if (tank.canCalculate) ...[
                        const SizedBox(height: 3),
                        _LevelBar(
                          percent: tank.levelPercent!,
                          afterPercent: line?.levelAfterPercent,
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '${_fmt(tank.currentLitres)} / ${_fmt(tank.capacity)} L'
                              '  •  $status',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ] else
                        Text(status,
                            style: const TextStyle(
                                fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                ),
                if (selected && controller != null)
                  SizedBox(
                    width: 84,
                    child: TextField(
                      controller: controller,
                      onChanged: onLitres,
                      keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      decoration: InputDecoration(
                        isDense: true,
                        suffixText: 'L',
                        helperText: 'max ${_fmt(tank.spaceLitres)}',
                        helperStyle: const TextStyle(fontSize: 9),
                        border: const OutlineInputBorder(),
                      ),
                      style: const TextStyle(fontSize: 13),
                    ),
                  ),
              ],
            ),
          ),
          if (line != null && line!.limitedBySource)
            Padding(
              padding: const EdgeInsets.only(left: 44, top: 2),
              child: Text(
                'Main source short: gets ${_fmt(line!.planned)} of '
                    '${_fmt(line!.requested)} L',
                style: const TextStyle(fontSize: 11, color: Colors.red),
              ),
            ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  final TankFillPlan plan;
  const _Summary({required this.plan});

  @override
  Widget build(BuildContext context) {
    Widget row(String l, String v, {Color? c, bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(children: [
        Expanded(child: Text(l, style: const TextStyle(fontSize: 12))),
        Text(v,
            style: TextStyle(
                fontSize: 12,
                color: c,
                fontWeight: bold ? FontWeight.w600 : null)),
      ]),
    );

    if (plan.lines.isEmpty) {
      return const Text('Select one or more tanks to fill.',
          style: TextStyle(fontSize: 12, color: Colors.grey));
    }

    return Column(children: [
      row('Requested', '${_fmt(plan.totalRequested)} L'),
      if (plan.available != null)
        row('Available in main source', '${_fmt(plan.available!)} L'),
      row('Will be filled', '${_fmt(plan.totalPlanned)} L', bold: true),
      if (plan.shortage)
        row('Short by', '${_fmt(plan.totalRequested - plan.totalPlanned)} L',
            c: Colors.red),
    ]);
  }
}

/// Level bar with an optional "after fill" overlay.
class _LevelBar extends StatelessWidget {
  final double percent;
  final double? afterPercent;
  const _LevelBar({required this.percent, this.afterPercent});

  @override
  Widget build(BuildContext context) {
    final now = (percent / 100).clamp(0.0, 1.0);
    final after = ((afterPercent ?? percent) / 100).clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: 8,
        child: Stack(children: [
          Container(color: Colors.grey.shade200),
          FractionallySizedBox(
              widthFactor: after,
              child: Container(color: Colors.lightGreen.shade300)),
          FractionallySizedBox(
              widthFactor: now, child: Container(color: Colors.green.shade700)),
        ]),
      ),
    );
  }
}