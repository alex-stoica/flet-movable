import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

enum Dock { nearest, left, right, top, bottom }

class MovableSurface extends StatefulWidget {
  const MovableSurface({
    super.key,
    required this.child,
    required this.position,
    required this.itemSize,
    required this.onEnd,
    this.autoSize = false,
    this.axis,
    this.snapGrid,
    this.dock,
    this.dockDistance,
    this.padding = 8,
    this.haptic = true,
    this.enabled = true,
    this.onStart,
    this.onCancel,
    this.onClamp,
    this.longPressDuration = const Duration(milliseconds: 500),
    this.dragBorder = const Border.fromBorderSide(
      BorderSide(color: Color(0xFF65D9C2), width: 2),
    ),
    this.dragBorderRadius = const BorderRadius.all(Radius.circular(22)),
  });

  final Widget child;
  final Offset position;
  final Size itemSize;
  final bool autoSize;
  final Axis? axis;
  final double? snapGrid;
  final Dock? dock;
  final double? dockDistance;
  final double padding;
  final bool haptic;
  final bool enabled;
  final Duration longPressDuration;
  final Border? dragBorder;
  final BorderRadius dragBorderRadius;
  final ValueChanged<Offset> onEnd;
  final ValueChanged<Offset>? onStart;
  final ValueChanged<Offset>? onClamp;
  final void Function(Offset position, String reason)? onCancel;

  @override
  State<MovableSurface> createState() => _MovableSurfaceState();
}

class _ItemLayout extends SingleChildLayoutDelegate {
  _ItemLayout(this.fixedSize, this.place, Listenable motion)
    : super(relayout: motion);

  final Size? fixedSize;
  final Offset Function(Size) place;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final size = fixedSize;
    if (size == null) return constraints.loosen();
    return BoxConstraints.tight(constraints.loosen().constrain(size));
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) => place(childSize);

  @override
  bool shouldRelayout(_ItemLayout oldDelegate) => true;
}

class _MovableSurfaceState extends State<MovableSurface> {
  late Offset _position = widget.position;
  final _motion = ValueNotifier(Offset.zero);
  Dock? _edge;
  bool _restoreEdge = true;
  int? _pointerId;
  Offset? _pointerOrigin;
  Size _area = Size.zero;
  Size? _item;
  Size? _viewport;
  Rect _bounds = Rect.zero;
  int _layoutEpoch = 0;

  Offset _bounded(Offset p) => Offset(
    p.dx.clamp(_bounds.left, _bounds.right),
    p.dy.clamp(_bounds.top, _bounds.bottom),
  );

  Offset _pinned(Offset p, Dock? edge) => switch (edge) {
    Dock.left => Offset(_bounds.left, p.dy),
    Dock.right => Offset(_bounds.right, p.dy),
    Dock.top => Offset(p.dx, _bounds.top),
    Dock.bottom => Offset(p.dx, _bounds.bottom),
    _ => p,
  };

  Dock? _target(Offset p) {
    if (widget.dock == null) return null;
    Dock? best;
    var limit = widget.dockDistance ?? double.infinity;
    for (final edge in [Dock.left, Dock.right, Dock.top, Dock.bottom]) {
      if (widget.dock != Dock.nearest && edge != widget.dock) continue;
      final horizontal = edge == Dock.left || edge == Dock.right;
      if (horizontal
          ? widget.axis == Axis.vertical || _bounds.width == 0
          : widget.axis == Axis.horizontal || _bounds.height == 0)
        continue;
      final distance = (p - _pinned(p, edge)).distance;
      if (distance <= limit && (best == null || distance < limit)) {
        best = edge;
        limit = distance;
      }
    }
    return best;
  }

  Offset _snapped(Offset p) {
    final grid = widget.snapGrid;
    if (grid == null) return p;
    double snap(double value, double start) {
      final units = (value - start) / grid;
      if (!units.isFinite) return value;
      final snapped = start + units.roundToDouble() * grid;
      return snapped.isFinite ? snapped : value;
    }

    return _bounded(
      Offset(
        widget.axis == Axis.vertical ? p.dx : snap(p.dx, _bounds.left),
        widget.axis == Axis.horizontal ? p.dy : snap(p.dy, _bounds.top),
      ),
    );
  }

  @override
  void didUpdateWidget(MovableSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.dock != oldWidget.dock || widget.axis != oldWidget.axis) {
      _edge = null;
      _restoreEdge = true;
    }
    if (oldWidget.position != widget.position && widget.position != _position) {
      _layoutEpoch++;
      _pointerId = null;
      _edge = null;
      _restoreEdge = true;
      _position = widget.position;
      _cancel('position_changed', rebuild: false, deferNotification: true);
    } else if (!widget.enabled) {
      _cancel('disabled', rebuild: false);
    } else if (oldWidget.longPressDuration != widget.longPressDuration ||
        oldWidget.axis != widget.axis ||
        oldWidget.snapGrid != widget.snapGrid ||
        oldWidget.dock != widget.dock ||
        oldWidget.dockDistance != widget.dockDistance ||
        oldWidget.autoSize != widget.autoSize ||
        oldWidget.padding != widget.padding) {
      _cancel('configuration_changed', rebuild: false);
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  Offset _local(Offset global) =>
      (context.findRenderObject()! as RenderBox).globalToLocal(global);

  void _start(LongPressStartDetails details) {
    _pointerOrigin = _local(details.globalPosition);
    _motion.value = _position;
    if (widget.haptic) HapticFeedback.mediumImpact();
    setState(() {});
    widget.onStart?.call(_position);
  }

  void _cancel(
    String reason, {
    bool rebuild = true,
    bool deferNotification = false,
  }) {
    if (_pointerOrigin == null) return;
    _pointerOrigin = null;
    _pointerId = null;
    if (rebuild) setState(() {});
    if (deferNotification) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _pointerOrigin == null) {
          widget.onCancel?.call(_position, reason);
        }
      });
    } else {
      widget.onCancel?.call(_position, reason);
    }
  }

  Offset _candidate(Offset pointer) {
    final delta = _local(pointer) - _pointerOrigin!;
    return _bounded(
      _position +
          Offset(
            widget.axis == Axis.vertical ? 0 : delta.dx,
            widget.axis == Axis.horizontal ? 0 : delta.dy,
          ),
    );
  }

  void _move(LongPressMoveUpdateDetails details) {
    if (_pointerOrigin != null)
      _motion.value = _candidate(details.globalPosition);
  }

  void _end(LongPressEndDetails details) {
    if (_pointerOrigin == null) return;
    final drop = _candidate(details.globalPosition);
    _edge = _target(drop);
    _position = _pinned(_snapped(drop), _edge);
    _pointerOrigin = null;
    setState(() {});
    widget.onEnd(_position);
  }

  Offset _place(Size item) {
    if (_item != item) {
      _item = item;
      if (_pointerOrigin != null) {
        _cancel('layout_changed', rebuild: false, deferNotification: true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() {});
        });
      }
    }
    final maxX = math.max(0.0, _area.width - item.width);
    final maxY = math.max(0.0, _area.height - item.height);
    final padX = math.min(widget.padding, maxX / 2);
    final padY = math.min(widget.padding, maxY / 2);
    _bounds = Rect.fromLTRB(padX, padY, maxX - padX, maxY - padY);
    if (_pointerOrigin != null) return _motion.value;
    if (_restoreEdge && _bounds.width + _bounds.height > 0) {
      final edge = _target(_position);
      if (_pinned(_position, edge) == _position) _edge = edge;
      _restoreEdge = false;
    }
    final bounded = _pinned(_bounded(_position), _edge);
    if (bounded != _position) {
      _position = bounded;
      final epoch = _layoutEpoch;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            epoch == _layoutEpoch &&
            _pointerOrigin == null &&
            _position == bounded) {
          widget.onClamp?.call(bounded);
        }
      });
    }
    return bounded;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final area = constraints.biggest;
      if (!area.isFinite) {
        return const Text('Movable requires bounded width and height');
      }
      final viewport = MediaQuery.maybeSizeOf(context);
      if (_item != null && (_area != area || _viewport != viewport)) {
        _layoutEpoch++;
        _cancel('layout_changed', rebuild: false, deferNotification: true);
        _pointerId = null;
      }
      _area = area;
      _viewport = viewport;
      return CustomSingleChildLayout(
        delegate: _ItemLayout(
          widget.autoSize ? null : widget.itemSize,
          _place,
          _motion,
        ),
        child: Listener(
          onPointerDown: (event) => _pointerId ??= event.pointer,
          onPointerUp: (event) {
            if (_pointerId == event.pointer) _pointerId = null;
          },
          onPointerCancel: (event) {
            if (_pointerId == event.pointer) {
              _cancel('pointer_cancelled');
              _pointerId = null;
            }
          },
          child: RawGestureDetector(
            key: ValueKey((widget.longPressDuration, _layoutEpoch)),
            behavior: HitTestBehavior.opaque,
            gestures: widget.enabled
                ? {
                    LongPressGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          LongPressGestureRecognizer
                        >(
                          () => LongPressGestureRecognizer(
                            duration: widget.longPressDuration,
                          ),
                          (recognizer) => recognizer
                            ..onLongPressStart = _start
                            ..onLongPressMoveUpdate = _move
                            ..onLongPressEnd = _end
                            ..onLongPressCancel = () =>
                                _cancel('gesture_cancelled'),
                        ),
                  }
                : {},
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: widget.dragBorderRadius,
                border: _pointerOrigin == null ? null : widget.dragBorder,
              ),
              child: RepaintBoundary(child: widget.child),
            ),
          ),
        ),
      );
    },
  );
}
