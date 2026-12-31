import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import 'liquid_glass_container.dart';
import 'shares/liquid_glass_config.dart';
import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';

/// Draws the glass of every [LiquidGlassContainer] below it in **one** native
/// view.
///
/// Every native view on a screen costs memory, a main-thread sync and an extra
/// Flutter surface for whatever is painted after it. Without a layer, ten glass
/// cards are ten native views; inside one, they are one. The system also renders
/// glass that shares a container in a single pass, and lets shapes closer than
/// [spacing] flow into each other, which separate views cannot do.
///
/// ```dart
/// SingleChildScrollView(
///   child: LiquidGlassLayer(
///     child: Column(
///       children: [
///         for (final item in items) LiquidGlassContainer(child: ItemCard(item)),
///       ],
///     ),
///   ),
/// )
/// ```
///
/// Put the layer **inside** a scroll view, as above, so that both move together.
/// A container that scrolls *within* a layer would trail its content by a frame,
/// so containers with a [Scrollable] between them and the layer opt out and host
/// their own view.
///
/// The glass is painted behind [child], so anything opaque that [child] paints
/// under a container hides its glass.
class LiquidGlassLayer extends StatefulWidget {
  /// The subtree whose containers share this layer.
  final Widget child;

  /// Distance at which neighbouring shapes start to merge. Defaults to 0, which
  /// keeps them separate.
  final double spacing;

  const LiquidGlassLayer({super.key, required this.child, this.spacing = 0})
    : assert(spacing >= 0, 'spacing must be >= 0.');

  @override
  State<LiquidGlassLayer> createState() => _LiquidGlassLayerState();
}

class _LiquidGlassLayerState extends State<LiquidGlassLayer> with LiquidGlassRouteSuppression, NativeGlassView {
  /// Containers in this layer, with what the native side knows about each.
  final Map<_RenderLayerSlot, _SentShape> _slots = {};
  final List<int> _removedIds = [];
  int _nextId = 0;
  bool _flushScheduled = false;

  @override
  String get viewType => 'liquid-glass-layer-view';

  @override
  NativeGlassProps get nativeProps => {
    'setSpacing': {'spacing': widget.spacing},
  };

  void _add(_RenderLayerSlot slot) {
    _slots[slot] = _SentShape(_nextId++);
    _scheduleFlush();
  }

  void _remove(_RenderLayerSlot slot) {
    final sent = _slots.remove(slot);
    if (sent == null) return;
    _removedIds.add(sent.id);
    _scheduleFlush();
  }

  void _setPressed(RenderObject? slot, bool pressed) {
    final sent = _slots[slot];
    if (sent != null) sendToNative('setPressed', {'id': sent.id, 'pressed': pressed});
  }

  /// Slots call this while painting; their final positions are only known once
  /// the frame is done.
  void _scheduleFlush() {
    if (_flushScheduled) return;
    _flushScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _flushScheduled = false;
      if (mounted) _flush();
    });
    // Removal during unmount can happen without another frame being due.
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void onNativeViewCreated(_) {
    for (final sent in _slots.values) {
      sent.reset();
    }
    _removedIds.clear();
    _flush();
  }

  /// Sends what changed, for all containers, in one message.
  void _flush() {
    if (nativeChannel == null) return;
    if (_removedIds.isNotEmpty) {
      sendToNative('removeShapes', {'ids': List.of(_removedIds)});
      _removedIds.clear();
    }
    final origin = context.findRenderObject();
    if (origin == null || !origin.attached) return;

    final updates = <Map<String, Object?>>[];
    _slots.forEach((slot, sent) {
      if (!slot.attached || !slot.hasSize) return;
      final rect = MatrixUtils.transformRect(slot.getTransformTo(origin), Offset.zero & slot.size);
      final config = slot.config;
      final configChanged = !identical(config, sent.config);
      if (rect == sent.rect && !configChanged) return;

      final update = <String, Object?>{'id': sent.id};
      if (rect != sent.rect) {
        update.addAll({'x': rect.left, 'y': rect.top, 'width': rect.width, 'height': rect.height});
      }
      if (configChanged) {
        final params = config.toCreationParams();
        if (!nativeValueEquals(params, sent.params)) {
          update['config'] = {...params, 'animated': slot.animateChanges};
        }
        sent
          ..config = config
          ..params = params;
      }
      sent.rect = rect;
      if (update.length > 1) updates.add(update);
    });
    if (updates.isNotEmpty) sendToNative('updateShapes', {'shapes': updates});
  }

  @override
  Widget build(BuildContext context) {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return widget.child;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        Positioned.fill(child: IgnorePointer(child: buildNativeView())),
        LiquidGlassLayerScope._(this, scrollable: Scrollable.maybeOf(context), child: widget.child),
      ],
    );
  }
}

/// What the native side has for one container.
class _SentShape {
  _SentShape(this.id);

  final int id;
  Rect? rect;
  LiquidGlassConfig? config;
  Map<String, Object?>? params;

  void reset() {
    rect = null;
    config = null;
    params = null;
  }
}

/// Lets a [LiquidGlassContainer] find its layer. Internal to the package.
class LiquidGlassLayerScope extends InheritedWidget {
  const LiquidGlassLayerScope._(this._state, {required this.scrollable, required super.child});

  final _LiquidGlassLayerState _state;

  /// The scrollable around the layer itself, if any.
  final ScrollableState? scrollable;

  /// The layer a container at [context] should draw in, or null when there is
  /// none or when the container scrolls inside it.
  static LiquidGlassLayerScope? maybeOf(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<LiquidGlassLayerScope>();
    if (scope == null || !identical(Scrollable.maybeOf(context), scope.scrollable)) return null;
    return scope;
  }

  /// Forwards a press on the container whose slot is [slot].
  void setPressed(RenderObject? slot, bool pressed) => _state._setPressed(slot, pressed);

  @override
  bool updateShouldNotify(LiquidGlassLayerScope oldWidget) =>
      _state != oldWidget._state || scrollable != oldWidget.scrollable;
}

/// Reports the position of a container to its layer. Internal to the package.
class LiquidGlassLayerSlot extends SingleChildRenderObjectWidget {
  const LiquidGlassLayerSlot({
    super.key,
    required this.layer,
    required this.config,
    required this.animateChanges,
    required super.child,
  });

  final LiquidGlassLayerScope layer;
  final LiquidGlassConfig config;
  final bool animateChanges;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLayerSlot(layer._state, config, animateChanges);

  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) {
    (renderObject as _RenderLayerSlot)
      ..layerState = layer._state
      ..animateChanges = animateChanges
      ..config = config;
  }
}

class _RenderLayerSlot extends RenderProxyBox {
  _RenderLayerSlot(this._layerState, this._config, this.animateChanges);

  bool animateChanges;

  _LiquidGlassLayerState _layerState;
  set layerState(_LiquidGlassLayerState value) {
    if (value == _layerState) return;
    if (attached) {
      _layerState._remove(this);
      value._add(this);
    }
    _layerState = value;
  }

  LiquidGlassConfig _config;
  LiquidGlassConfig get config => _config;
  set config(LiquidGlassConfig value) {
    if (identical(value, _config)) return;
    _config = value;
    _layerState._scheduleFlush();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _layerState._add(this);
  }

  @override
  void detach() {
    _layerState._remove(this);
    super.detach();
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    // Anything that moves this box, including an ancestor's transform, repaints
    // it, so this is where a new position becomes visible.
    _layerState._scheduleFlush();
  }
}
