import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flet_movable/src/movable_surface.dart';

const key = ValueKey('card');
final item = find.byKey(key);

Widget host({
  Offset position = const Offset(20, 30),
  Size area = const Size(400, 300),
  Size? content,
  Axis? axis,
  double? grid,
  Dock? dock,
  double? distance,
  ValueChanged<Offset>? onEnd,
  ValueChanged<Offset>? onClamp,
  void Function(Offset, String)? onCancel,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox.fromSize(
      size: area,
      child: MovableSurface(
        position: position,
        itemSize: const Size(100, 50),
        autoSize: content != null,
        axis: axis,
        snapGrid: grid,
        dock: dock,
        dockDistance: distance,
        haptic: false,
        onEnd: onEnd ?? (_) {},
        onClamp: onClamp,
        onCancel: onCancel,
        child: SizedBox.fromSize(key: key, size: content),
      ),
    ),
  ),
);

Future<TestGesture> move(WidgetTester tester, Offset delta) async {
  final gesture = await tester.startGesture(tester.getCenter(item));
  await tester.pump(const Duration(milliseconds: 600));
  await gesture.moveBy(delta);
  await tester.pump();
  return gesture;
}

Future<void> drop(WidgetTester tester, Offset delta) async {
  await (await move(tester, delta)).up();
  await tester.pump();
}

void main() {
  testWidgets('grid snaps only on release relative to padding', (tester) async {
    final drops = <Offset>[];
    await tester.pumpWidget(host(grid: 16, onEnd: drops.add));
    final drag = await move(tester, const Offset(61, 54));
    expect(tester.getTopLeft(item), const Offset(81, 84));
    expect(drops, isEmpty);
    await drag.up();
    await tester.pump();
    expect(tester.getTopLeft(item), const Offset(88, 88));
    expect(drops, [const Offset(88, 88)]);
    await drop(tester, const Offset(500, 500));
    expect(drops.last, const Offset(292, 242));
  });

  for (final (axis, before, after, edge) in [
    (
      Axis.horizontal,
      const Offset(81, 30),
      const Offset(88, 30),
      const Offset(292, 30),
    ),
    (
      Axis.vertical,
      const Offset(20, 84),
      const Offset(20, 88),
      const Offset(20, 242),
    ),
  ]) {
    testWidgets('$axis stays locked through motion, snap and nearest docking', (
      tester,
    ) async {
      await tester.pumpWidget(host(axis: axis, grid: 16));
      final drag = await move(tester, const Offset(61, 54));
      expect(tester.getTopLeft(item), before);
      await drag.up();
      await tester.pump();
      expect(tester.getTopLeft(item), after);
      await tester.pumpWidget(host(axis: axis, grid: 16, dock: Dock.nearest));
      await drop(tester, const Offset(140, 110));
      expect(tester.getTopLeft(item), edge);
    });
  }

  for (final (dock, expected) in [
    (Dock.left, const Offset(8, 84)),
    (Dock.right, const Offset(292, 84)),
    (Dock.top, const Offset(81, 8)),
    (Dock.bottom, const Offset(81, 242)),
    (Dock.nearest, const Offset(8, 84)),
  ]) {
    testWidgets('drop onto $dock syncs the final position', (tester) async {
      final drops = <Offset>[];
      await tester.pumpWidget(host(dock: dock, onEnd: drops.add));
      await drop(tester, const Offset(61, 54));
      expect(tester.getTopLeft(item), expected);
      expect(drops, [expected]);
    });
  }

  testWidgets('edge distance is inclusive and measured before snapping', (
    tester,
  ) async {
    await tester.pumpWidget(host(dock: Dock.nearest, distance: 20, grid: 16));
    await drop(tester, const Offset(252, 53));
    expect(tester.getTopLeft(item), const Offset(292, 88));
    await drop(tester, const Offset(-21, 0));
    expect(tester.getTopLeft(item), const Offset(264, 88));
    await tester.pumpWidget(
      host(
        dock: Dock.nearest,
        distance: 20,
        grid: 16,
        area: const Size(500, 300),
      ),
    );
    expect(tester.getTopLeft(item), const Offset(264, 88));
  });

  testWidgets('restored edges follow resize without dragging', (tester) async {
    Widget surface(double width, Offset p) => host(
      dock: Dock.nearest,
      position: p,
      area: Size(width, 300),
    );
    const right = Offset(292, 120);
    await tester.pumpWidget(surface(400, right));
    await tester.pumpWidget(surface(500, right));
    expect(tester.getTopLeft(item), const Offset(392, 120));
    await tester.pumpWidget(surface(500, const Offset(391, 120)));
    await tester.pumpWidget(surface(600, const Offset(391, 120)));
    expect(tester.getTopLeft(item), const Offset(391, 120));
    await tester.pumpWidget(surface(600, const Offset(492, 120)));
    await tester.pumpWidget(surface(500, const Offset(492, 120)));
    expect(tester.getTopLeft(item), const Offset(392, 120));
  });

  testWidgets('docking survives echoed coordinates, parent and child resize', (
    tester,
  ) async {
    final changes = <Offset>[];
    Widget surface(double width, double child, Offset position) => host(
      content: Size(child, 40),
      dock: Dock.nearest,
      position: position,
      area: Size(width, 300),
      onClamp: changes.add,
    );
    await tester.pumpWidget(surface(400, 70, const Offset(20, 30)));
    expect(tester.getSize(item), const Size(70, 40));
    await drop(tester, const Offset(290, 90));
    const right = Offset(322, 120);
    expect(tester.getTopLeft(item), right);
    await tester.pumpWidget(surface(400, 70, right));
    await tester.pumpWidget(surface(500, 70, right));
    expect(tester.getTopLeft(item), const Offset(422, 120));
    await tester.pumpWidget(surface(500, 105, right));
    expect(tester.getTopLeft(item), const Offset(387, 120));
    expect(changes, [const Offset(422, 120), const Offset(387, 120)]);
    await tester.pumpWidget(surface(500, 105, const Offset(50, 60)));
    await tester.pumpWidget(surface(400, 105, const Offset(50, 60)));
    expect(tester.getTopLeft(item), const Offset(50, 60));
  });

  testWidgets('oversized content fits, collapsed axis does not steal docking', (
    tester,
  ) async {
    await tester.pumpWidget(
      host(content: const Size(850, 90), dock: Dock.nearest),
    );
    expect(tester.getSize(item), const Size(400, 90));
    await drop(tester, const Offset(80, 120));
    expect(tester.getTopLeft(item), const Offset(0, 202));
    await tester.pumpWidget(
      host(content: const Size(850, 800), dock: Dock.nearest),
    );
    expect(tester.getSize(item), const Size(400, 300));
    expect(tester.getTopLeft(item), Offset.zero);
  });

  testWidgets('dynamic content growth cancels and clamps an active drag', (
    tester,
  ) async {
    final cancelled = <(Offset, String)>[];
    final drops = <Offset>[];
    Widget surface(double width) => host(
      position: const Offset(280, 30),
      content: Size(width, 50),
      dock: Dock.nearest,
      grid: 32,
      onEnd: drops.add,
      onCancel: (p, reason) => cancelled.add((p, reason)),
    );
    await tester.pumpWidget(surface(100));
    final drag = await move(tester, const Offset(-120, 60));
    await tester.pumpWidget(surface(202));
    await drag.up();
    await tester.pump();
    expect(tester.getTopLeft(item), const Offset(190, 30));
    expect(cancelled, [(const Offset(190, 30), 'layout_changed')]);
    expect(drops, isEmpty);
  });

  testWidgets('cancelling preserves the previous dock without resnapping', (
    tester,
  ) async {
    await tester.pumpWidget(host(dock: Dock.nearest, grid: 16));
    await drop(tester, const Offset(267, 53));
    final drag = await move(tester, const Offset(-200, 80));
    await drag.cancel();
    await tester.pump();
    expect(tester.getTopLeft(item), const Offset(292, 88));
    await tester.pumpWidget(
      host(dock: Dock.nearest, grid: 16, area: const Size(500, 300)),
    );
    expect(tester.getTopLeft(item), const Offset(392, 88));
  });

  testWidgets('changing axis mid-drag cancels once without a drop', (
    tester,
  ) async {
    final events = <String>[];
    Widget surface(Axis? axis) => host(
      axis: axis,
      onEnd: (_) => events.add('end'),
      onCancel: (_, reason) => events.add(reason),
    );
    await tester.pumpWidget(surface(null));
    final drag = await move(tester, const Offset(60, 80));
    await tester.pumpWidget(surface(Axis.horizontal));
    await drag.up();
    await tester.pump();
    expect(events, ['configuration_changed']);
    expect(tester.getTopLeft(item), const Offset(20, 30));
  });
}
