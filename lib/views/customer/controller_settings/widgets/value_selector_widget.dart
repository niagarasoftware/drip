
import 'package:flutter/material.dart';

import 'package:oro_drip_irrigation/views/customer/controller_settings/widgets/sensor_value_button.dart';

import '../../../../models/customer/condition_library_model.dart';
import '../../../../utils/my_function.dart';
import '../../../../view_models/customer/condition_library_view_model.dart';
import 'condition_boolean_selector.dart';

class ValueSelectorWidget extends StatelessWidget {
  final int index;
  final ConditionLibraryViewModel vm;

  const ValueSelectorWidget({
    super.key,
    required this.index,
    required this.vm,
  });

  @override
  Widget build(BuildContext context) {
    final condition = vm.clData.cnLibrary.condition[index];

    final isSensor = condition.type == 'Sensor';
    final isTankValve = condition.type == 'Tank Valve';

    final cSNo = condition.componentSNo;

    final isBooleanSensor =
        cSNo.startsWith('23.') || cSNo.startsWith('40.');

    // Tank Valve has ON/OFF, not True/False.
    if (isTankValve) {
      return Container(
        height: 27,
        decoration: BoxDecoration(
          color: Theme.of(context).primaryColor.withAlpha(12),
          borderRadius: BorderRadius.circular(3),
          border: Border.all(
            width: 0.5,
            color: Colors.grey.shade400,
          ),
        ),
        child: PopupMenuButton<String>(
          padding: EdgeInsets.zero,
          onSelected: (value) {
            vm.valueOnChange(value, index);
          },
          itemBuilder: (context) => const [
            PopupMenuItem<String>(
              value: 'ON',
              height: 35,
              child: Text('ON'),
            ),
            PopupMenuItem<String>(
              value: 'OFF',
              height: 35,
              child: Text('OFF'),
            ),
          ],
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  condition.value == '--' ||
                      condition.value.isEmpty
                      ? 'ON/OFF'
                      : condition.value,
                ),
                const Icon(Icons.arrow_drop_down),
              ],
            ),
          ),
        ),
      );
    }

    if (isSensor && isBooleanSensor) {
      return ConditionBooleanSelector(
        index: index,
        vm: vm,
      );
    }

    if (isSensor) {
      return SensorValueButton(
        index: index,
        vm: vm,
        controller: vm.vtTEVControllers[index],
        onValueChanged: (newValue) {
          final sensor = vm.clData.defaultData.sensors.firstWhere(
                (sensor) => sensor.name == condition.component,
            orElse: () => Sensor(
              objectId: 0,
              sNo: 0.0,
              name: '',
              objectName: '',
            ),
          );

          if (sensor.objectName.isNotEmpty) {
            if (sensor.objectName == 'Level Sensor') {
              if (newValue.contains('%')) {
                vm.valueOnChange(newValue, index);
              } else {
                vm.valueOnChange('$newValue%', index);
              }
            } else {
              final unit = MyFunction().getUnitValue(
                context,
                sensor.objectName,
                newValue,
              ) ??
                  '';

              vm.valueOnChange('$newValue $unit', index);
            }
          }
        },
      );
    }

    // Keep existing Boolean selector for Program and Combined.
    return ConditionBooleanSelector(
      index: index,
      vm: vm,
    );
  }
}


/*
import 'package:flutter/cupertino.dart';
import 'package:oro_drip_irrigation/views/customer/controller_settings/widgets/sensor_value_button.dart';

import '../../../../models/customer/condition_library_model.dart';
import '../../../../utils/my_function.dart';
import '../../../../view_models/customer/condition_library_view_model.dart';
import 'condition_boolean_selector.dart';

class ValueSelectorWidget extends StatelessWidget {
  final int index;
  final ConditionLibraryViewModel vm;

  const ValueSelectorWidget({super.key, required this.index, required this.vm});

  @override
  Widget build(BuildContext context) {
    final isSensor = vm.clData.cnLibrary.condition[index].type == 'Sensor';
    final cSNo = vm.clData.cnLibrary.condition[index].componentSNo;

    return (isSensor && !(cSNo.toString().startsWith('23.') || cSNo.toString().startsWith('40.'))) ?
    SensorValueButton(index: index, vm: vm, controller: vm.vtTEVControllers[index], onValueChanged: (newValue) {

      final sensor = vm.clData.defaultData.sensors.firstWhere((sensor) =>
      sensor.name == vm.clData.cnLibrary.condition[index].component,
        orElse: () => Sensor(objectId: 0, sNo: 0.0, name: '', objectName: ''),
      );

      if (sensor.objectName.isNotEmpty) {
        if(sensor.objectName=='Level Sensor'){
          bool hasPercentage = newValue.contains('%');
          if (hasPercentage) {
            vm.valueOnChange(newValue, index);
          }else{
            vm.valueOnChange('$newValue%', index);
          }
        }else{
          String unit = MyFunction().getUnitValue(context, sensor.objectName, newValue) ?? '';
          vm.valueOnChange('$newValue $unit', index);
        }
      }

    }) :
    ConditionBooleanSelector(index: index, vm : vm);
  }
}*/
