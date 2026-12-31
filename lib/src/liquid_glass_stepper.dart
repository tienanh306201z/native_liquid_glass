import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';

/// Controller for [LiquidGlassStepper].
class LiquidGlassStepperController extends ChangeNotifier {
  MethodChannel? _channel;

  /// Set the stepper value programmatically.
  Future<void> setValue(double value) async {
    await _channel.call<void>('setValue', {'value': value});
  }

  /// Enable or disable the stepper.
  Future<void> setEnabled(bool enabled) async {
    await _channel.call<void>('setEnabled', {'enabled': enabled});
  }
}

/// A native `UIStepper`.
///
/// This is a controlled widget: if [onChanged] does not lead to a rebuild with
/// the new [value], the stepper goes back to [value].
///
/// Below iOS 26 and on other platforms, a Flutter row with - and + buttons is
/// shown instead.
class LiquidGlassStepper extends StatefulWidget {
  /// Current stepper value.
  final double value;

  /// Called when the stepper value changes.
  final ValueChanged<double> onChanged;

  /// Minimum value. Defaults to 0.
  final double min;

  /// Maximum value. Defaults to 100.
  final double max;

  /// Increment/decrement step size. Defaults to 1.
  final double step;

  /// Whether the stepper wraps around at min/max boundaries.
  final bool wraps;

  /// Whether the stepper is interactive.
  final bool enabled;

  /// Optional tint color applied to the stepper control.
  final Color? color;

  /// Height of the stepper area. Defaults to 44.
  final double height;

  /// Width of the stepper area. Defaults to 94 (native UIStepper intrinsic width).
  ///
  /// Must be set explicitly when placing [LiquidGlassStepper] inside a [Row]
  /// without an [Expanded] wrapper, otherwise [UiKitView] receives unbounded
  /// width constraints and the layout will fail.
  final double width;

  /// Optional controller for imperative updates.
  final LiquidGlassStepperController? controller;

  const LiquidGlassStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 100,
    this.step = 1,
    this.wraps = false,
    this.enabled = true,
    this.color,
    this.height = 44,
    this.width = 94,
    this.controller,
  }) : assert(min < max, 'min must be less than max.'),
       assert(value >= min && value <= max, 'value must be within [min, max].'),
       assert(step > 0, 'step must be > 0.');

  @override
  State<LiquidGlassStepper> createState() => _LiquidGlassStepperState();
}

class _LiquidGlassStepperState extends State<LiquidGlassStepper> with LiquidGlassRouteSuppression, NativeGlassView {
  @override
  String get viewType => 'liquid-glass-stepper-view';

  @override
  NativeGlassProps get nativeProps => {
    'setRange': {'min': widget.min, 'max': widget.max, 'step': widget.step},
    'setValue': {'value': widget.value},
    'setWraps': {'wraps': widget.wraps},
    'setEnabled': {'enabled': widget.enabled},
    'setColor': {'color': widget.color?.toARGB32()},
  };

  @override
  void didUpdateWidget(covariant LiquidGlassStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (identical(oldWidget.controller?._channel, nativeChannel)) oldWidget.controller?._channel = null;
      widget.controller?._channel = nativeChannel;
    }
  }

  @override
  void onNativeViewCreated(MethodChannel channel) => widget.controller?._channel = channel;

  @override
  void dispose() {
    if (identical(widget.controller?._channel, nativeChannel)) widget.controller?._channel = null;
    super.dispose();
  }

  @override
  void onNativeCall(MethodCall call) {
    if (call.method != 'valueChanged') return;
    final value = (call.arguments as num).toDouble();
    recordNativeState('setValue', {'value': value});
    widget.onChanged(value);
    revertIfRejected();
  }

  @override
  Widget build(BuildContext context) {
    if (NativeLiquidGlassUtils.supportsLiquidGlass) {
      return SizedBox(
        width: widget.width,
        height: widget.height,
        child: buildNativeView(gestureRecognizers: NativeGlassGestures.tap),
      );
    }

    // Below iOS 26 and on other platforms.
    return SizedBox(
      height: widget.height,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _FallbackStepButton(
            glyph: '\u2212',
            color: widget.color,
            onPressed: widget.enabled && widget.value > widget.min
                ? () => widget.onChanged((widget.value - widget.step).clamp(widget.min, widget.max))
                : null,
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Text(widget.value.toStringAsFixed(widget.step < 1 ? 1 : 0)),
          ),
          _FallbackStepButton(
            glyph: '+',
            color: widget.color,
            onPressed: widget.enabled && widget.value < widget.max
                ? () => widget.onChanged((widget.value + widget.step).clamp(widget.min, widget.max))
                : null,
          ),
        ],
      ),
    );
  }
}

/// Widgets-layer stand-in for a Material `IconButton`, used by the non-native
/// fallback so the package does not depend on `package:flutter/material.dart`.
/// Keeps the 48x48 minimum hit target and dims when disabled.
class _FallbackStepButton extends StatelessWidget {
  const _FallbackStepButton({required this.glyph, required this.onPressed, this.color});

  final String glyph;
  final VoidCallback? onPressed;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    final base = color ?? IconTheme.of(context).color ?? const Color(0xFF000000);
    return Semantics(
      button: true,
      enabled: enabled,
      label: glyph == '+' ? 'Increment' : 'Decrement',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: SizedBox.square(
          dimension: 48,
          child: Center(
            child: Text(
              glyph,
              style: TextStyle(fontSize: 24, height: 1, color: enabled ? base : base.withValues(alpha: 0.38)),
            ),
          ),
        ),
      ),
    );
  }
}
