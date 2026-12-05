
import 'package:flutter/material.dart';

import '../../../../models/customer/condition_library_model.dart';
import '../../../../view_models/customer/condition_library_view_model.dart';
import 'component_selection.dart';

class ComponentSelectionMenu extends StatelessWidget {
  final int index;
  final ConditionLibraryViewModel vm;

  const ComponentSelectionMenu({
    super.key,
    required this.index,
    required this.vm,
  });

  Future<void> _showTankValveDialog(BuildContext context) async {
    final valves = vm.clData.defaultData.tankValves;
    final condition = vm.clData.cnLibrary.condition[index];

    final currentSerials = condition.componentSNo
        .split('_')
        .where((s) => s.isNotEmpty && s != '0')
        .toSet();

    final selectedValves = valves
        .where((valve) => currentSerials.contains(valve.serialNumber))
        .toList();

    final result = await showDialog<List<TankValve>>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              constraints: const BoxConstraints(
                maxWidth: 200,
              ),
              title: const Text(
                'Select Tank Valves',
                style: TextStyle(fontSize: 16),
              ),
              content: SizedBox(
                width: 300,
                child: valves.isEmpty
                    ? const Text('No tank valves available')
                    : ListView(
                  shrinkWrap: true,
                  children: valves.map((valve) {
                    final selected = selectedValves.any(
                          (v) => v.serialNumber == valve.serialNumber,
                    );

                    return CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        valve.name,
                        style: const TextStyle(fontSize: 13),
                      ),
                      value: selected,
                      onChanged: (checked) {
                        setState(() {
                          if (checked == true) {
                            if (!selected) {
                              selectedValves.add(valve);
                            }
                          } else {
                            selectedValves.removeWhere(
                                  (v) =>
                              v.serialNumber == valve.serialNumber,
                            );
                          }
                        });
                      },
                    );
                  }).toList(),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                TextButton(
                  onPressed: () {
                    Navigator.pop(
                      dialogContext,
                      List<TankValve>.from(selectedValves),
                    );
                  },
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != null) {
      if (result.isEmpty) {
        vm.clearTankValveSelection(index);
      } else {
        vm.tankValveOnChange(index, result);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final condition = vm.clData.cnLibrary.condition[index];

    if (condition.type == 'Tank Valve') {
      return Container(
        width: double.infinity,
        height: 38,
        decoration: BoxDecoration(
          color: Theme.of(context).primaryColor.withAlpha(12),
          borderRadius: BorderRadius.circular(3),
          border: Border.all(
            width: 0.5,
            color: Colors.grey.shade400,
          ),
        ),
        child: InkWell(
          onTap: () => _showTankValveDialog(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    condition.component == '--' ||
                        condition.component.isEmpty
                        ? 'Select Tank Valves'
                        : condition.component,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
        ),
      );
    }

    if (condition.type == 'Combined') {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Expanded(
            child: Container(
              height: 27,
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor.withAlpha(12),
                borderRadius: BorderRadius.circular(3),
                border: Border.all(
                  width: 0.5,
                  color: Colors.grey.shade400,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.only(left: 5, top: 3),
                child: PopupMenuButton<String>(
                  tooltip: 'Select exactly 2 conditions',
                  onSelected: (cName) {
                    final selectedCondition =
                    vm.clData.cnLibrary.condition.firstWhere(
                          (c) => c.name == cName,
                    );

                    vm.combinedTO(
                      index,
                      cName,
                      selectedCondition.sNo,
                    );
                  },
                  itemBuilder: (context) {
                    return vm.getAvailableCondition(index).map((source) {
                      return CheckedPopupMenuItem<String>(
                        value: source,
                        height: 30,
                        checked: vm.connectedTo[index].contains(source),
                        child: Text(source),
                      );
                    }).toList();
                  },
                  child: Text(condition.component),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Remove combined condition',
            iconSize: 20,
            padding: const EdgeInsets.all(3),
            constraints: const BoxConstraints(),
            onPressed: () => vm.clearCombined(index),
            icon: const Icon(
              Icons.remove_circle_outline,
              color: Colors.red,
            ),
          ),
        ],
      );
    }

    final tooltip =
    condition.type == 'Sensor' ? 'Select your sensor' : 'Select your program';

    return Container(
      width: double.infinity,
      height: 27,
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withAlpha(12),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(
          width: 0.5,
          color: Colors.grey.shade400,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 5, top: 3),
        child: PopupMenuButton<ComponentSelection>(
          tooltip: tooltip,
          onSelected: (selected) {
            vm.componentOnChange(
              selected.name,
              index,
              selected.sNo,
            );
          },
          itemBuilder: (context) {
            if (condition.type == 'Sensor') {
              return vm.clData.defaultData.sensors
                  .map<PopupMenuEntry<ComponentSelection>>((sensor) {
                return PopupMenuItem<ComponentSelection>(
                  value: ComponentSelection(
                    name: sensor.name,
                    sNo: sensor.sNo.toStringAsFixed(3),
                  ),
                  height: 35,
                  child: Text(sensor.name),
                );
              }).toList();
            }

            if (condition.type == 'Program') {
              return vm.clData.defaultData.program
                  .map<PopupMenuEntry<ComponentSelection>>((program) {
                return PopupMenuItem<ComponentSelection>(
                  value: ComponentSelection(
                    name: program.name,
                    sNo: program.sNo.toString(),
                  ),
                  height: 35,
                  child: Text(program.name),
                );
              }).toList();
            }

            return <PopupMenuEntry<ComponentSelection>>[];
          },
          child: Text(condition.component),
        ),
      ),
    );
  }
}


/*
import 'package:flutter/material.dart';

import '../../../../view_models/customer/condition_library_view_model.dart';
import 'component_selection.dart';

class ComponentSelectionMenu extends StatelessWidget {
  final int index;
  final ConditionLibraryViewModel vm;
  const ComponentSelectionMenu({super.key, required this.index, required this.vm});

  @override
  Widget build(BuildContext context) {
    final condition = vm.clData.cnLibrary.condition[index];

    if(condition.type == 'Combined'){
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Expanded(
            child: Container(
              height: 27,
              decoration: BoxDecoration(
                color: Theme.of(context).primaryColor.withAlpha(12),
                borderRadius: BorderRadius.circular(3),
                border: Border.all(width: 0.5, color: Colors.grey.shade400),
              ),
              child: Padding(
                padding: const EdgeInsets.only(left: 5, top: 3),
                child: PopupMenuButton<String>(
                  tooltip: 'Select exactly 2 conditions',
                  onSelected: (String cName) {
                    final selectedCondition = vm.clData.cnLibrary.condition
                        .firstWhere((c) => c.name == cName);
                    int sNo = selectedCondition.sNo;
                    vm.combinedTO(index, cName, sNo);
                  },
                  itemBuilder: (BuildContext context) {
                    return vm.getAvailableCondition(index).map((String source) {
                      return CheckedPopupMenuItem<String>(
                        value: source,
                        height: 30,
                        checked: vm.connectedTo[index].contains(source),
                        child: Text(source),
                      );
                    }).toList();
                  },
                  child: Text(condition.component),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'remove combined condition',
              iconSize: 20,
              padding: const EdgeInsets.all(3),
              constraints: const BoxConstraints(),
              onPressed: () {
                vm.clearCombined(index);
              }, icon: const Icon(Icons.remove_circle_outline, color: Colors.red))
        ],
      );
    }

    return Container(
      width: double.infinity,
      height: 27,
      decoration: BoxDecoration(
        color: Theme.of(context).primaryColor.withAlpha(12),
        borderRadius: BorderRadius.circular(3),
        border: Border.all(width: 0.5, color: Colors.grey.shade400),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: 5, top: 3),
        child: PopupMenuButton<ComponentSelection>(
          tooltip: condition.type == 'Sensor'? 'Select your sensor': 'Select your program',
          onSelected: (ComponentSelection selected) {
            vm.componentOnChange(selected.name, index, selected.sNo);
          },
          itemBuilder: (BuildContext context) {
            if (condition.type == 'Sensor') {
              return vm.clData.defaultData.sensors.map<PopupMenuEntry<ComponentSelection>>((sensor) {
                return PopupMenuItem<ComponentSelection>(
                  value: ComponentSelection(
                    name: sensor.name,
                    sNo: sensor.sNo.toString(),
                  ),
                  height: 35,
                  child: Text(sensor.name),
                );
              }).toList();
            } else {
              return vm.clData.defaultData.program.map<PopupMenuEntry<ComponentSelection>>((program) {
                return PopupMenuItem<ComponentSelection>(
                  value: ComponentSelection(
                    name: program.name,
                    sNo: program.sNo.toString(),
                  ),
                  height: 35,
                  child: Text(program.name),
                );
              }).toList();
            }
          },
          child: Text(condition.component),
        ),
      ),
    );
  }
}*/
