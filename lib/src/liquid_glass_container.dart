import 'package:flutter/widgets.dart';

import 'liquid_glass_layer.dart';
import 'shares/liquid_glass_config.dart';
import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';

/// Puts native Liquid Glass behind [child].
///
/// Taps on widgets inside [child] reach them as usual; [onTap] fires for taps
/// nothing in [child] handles. When [LiquidGlassConfig.interactive] is true and
/// [onTap] is set, the glass springs under the finger.
///
/// Each container hosts one native view. If a screen has several, wrap them in a
/// [LiquidGlassLayer] so that they share a single one.
///
/// Below iOS 26 and on other platforms, [child] is shown without glass.
class LiquidGlassContainer extends StatefulWidget {
  /// The widget to apply the glass effect to.
  final Widget child;

  /// Glass effect configuration.
  final LiquidGlassConfig config;

  /// Optional fixed width.
  final double? width;

  /// Optional fixed height.
  final double? height;

  /// When true, config changes (shape, effect, tint, etc.) animate on the
  /// native side with a spring transition instead of snapping instantly.
  final bool animateChanges;

  /// Called when the container itself is tapped (not a child widget).
  ///
  /// Child widgets participate in Flutter's normal gesture arena and take
  /// priority. [onTap] only fires when no child handles the tap.
  final VoidCallback? onTap;

  const LiquidGlassContainer({
    super.key,
    required this.child,
    this.config = const LiquidGlassConfig(),
    this.width,
    this.height,
    this.animateChanges = false,
    this.onTap,
  });

  @override
  State<LiquidGlassContainer> createState() => _LiquidGlassContainerState();
}

class _LiquidGlassContainerState extends State<LiquidGlassContainer> {
  final GlobalKey<_StandaloneGlassState> _standaloneKey = GlobalKey();
  final GlobalKey _slotKey = GlobalKey();

  LiquidGlassLayerScope? _layer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _layer = NativeLiquidGlassUtils.supportsLiquidGlass ? LiquidGlassLayerScope.maybeOf(context) : null;
  }

  @override
  Widget build(BuildContext context) {
    // The child sits in a Stack in every case so that it gets the same (loose)
    // constraints with and without glass.
    final Widget content;
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) {
      content = Stack(children: [widget.child]);
    } else if (_layer case final layer?) {
      content = LiquidGlassLayerSlot(
        key: _slotKey,
        layer: layer,
        config: widget.config,
        animateChanges: widget.animateChanges,
        child: Stack(children: [widget.child]),
      );
    } else {
      content = Stack(
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: _StandaloneGlass(
                key: _standaloneKey,
                config: widget.config,
                animateChanges: widget.animateChanges,
              ),
            ),
          ),
          widget.child,
        ],
      );
    }

    final box = SizedBox(width: widget.width, height: widget.height, child: content);
    if (widget.onTap == null) return box;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: widget.onTap,
      child: box,
    );
  }

  /// Only the two edges of a press cross the channel; Core Animation runs the
  /// spring.
  void _setPressed(bool pressed) {
    if (!widget.config.interactive) return;
    if (_layer case final layer?) {
      layer.setPressed(_slotKey.currentContext?.findRenderObject(), pressed);
    } else {
      _standaloneKey.currentState?.sendToNative('setPressed', {'pressed': pressed});
    }
  }
}

/// The native view of a container that is not part of a [LiquidGlassLayer].
class _StandaloneGlass extends StatefulWidget {
  const _StandaloneGlass({super.key, required this.config, required this.animateChanges});

  final LiquidGlassConfig config;
  final bool animateChanges;

  @override
  State<_StandaloneGlass> createState() => _StandaloneGlassState();
}

class _StandaloneGlassState extends State<_StandaloneGlass> with LiquidGlassRouteSuppression, NativeGlassView {
  @override
  String get viewType => 'liquid-glass-container-view';

  @override
  NativeGlassProps get nativeProps => {'updateConfig': _params};

  // Serializing a custom path is the one part of this that is not trivial, and
  // configs are usually const, so keep the result per config instance.
  late LiquidGlassConfig _paramsConfig = widget.config;
  late Map<String, Object?> _cachedParams = _serialize();

  Map<String, Object?> get _params {
    if (!identical(_paramsConfig, widget.config) || _cachedParams['animated'] != widget.animateChanges) {
      _paramsConfig = widget.config;
      _cachedParams = _serialize();
    }
    return _cachedParams;
  }

  Map<String, Object?> _serialize() => {...widget.config.toCreationParams(), 'animated': widget.animateChanges};

  @override
  Widget build(BuildContext context) => buildNativeView();
}
