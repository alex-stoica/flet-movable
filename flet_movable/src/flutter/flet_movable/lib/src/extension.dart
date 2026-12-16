import 'dart:convert';
import 'package:flet/flet.dart';
import 'package:material_ui/material_ui.dart';
import 'movable_surface.dart';

class Extension extends FletExtension {
  @override
  Widget? createWidget(Key? key, Control control) {
    if (control.type != 'movable') return null;
    final micros = control.getDouble('long_press_duration', 0.5)! * 1000000;
    if (!micros.isFinite || micros < 0 || micros >= 9223372036854775808.0) {
      throw ArgumentError.value(micros, 'long_press_duration');
    }
    return LayoutControl(
      key: key,
      control: control,
      child: Builder(
        builder: (context) => MovableSurface(
          position: Offset(
            control.getDouble('x', 16)!,
            control.getDouble('y', 16)!,
          ),
          itemSize: Size(
            control.getDouble('item_width', 232)!,
            control.getDouble('item_height', 72)!,
          ),
          padding: control.getDouble('edge_padding', 8)!,
          autoSize: control.getBool('auto_size', false)!,
          axis: control.getAxis('axis'),
          snapGrid: control.getDouble('snap_grid'),
          dock: Dock.values.asNameMap()[control.getString('dock')],
          dockDistance: control.getDouble('dock_distance'),
          haptic: control.getBool('haptic', true)!,
          enabled: !control.disabled,
          longPressDuration: Duration(microseconds: micros.round()),
          dragBorder: control.getBorder('drag_border', Theme.of(context)),
          dragBorderRadius:
              control.getBorderRadius('drag_border_radius') ??
              BorderRadius.zero,
          onClamp: (position) =>
              control.updateProperties({'x': position.dx, 'y': position.dy}),
          onStart: (position) => control.triggerEvent(
            'move_start',
            jsonEncode({'x': position.dx, 'y': position.dy}),
          ),
          onCancel: (position, reason) {
            control.updateProperties({'x': position.dx, 'y': position.dy});
            control.triggerEvent(
              'move_cancel',
              jsonEncode({
                'x': position.dx,
                'y': position.dy,
                'reason': reason,
              }),
            );
          },
          onEnd: (position) {
            control.updateProperties({'x': position.dx, 'y': position.dy});
            control.triggerEvent(
              'move_end',
              jsonEncode({'x': position.dx, 'y': position.dy}),
            );
          },
          child: control.buildWidget('content') ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}
