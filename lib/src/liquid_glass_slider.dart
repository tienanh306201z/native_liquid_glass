import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';

/// Controller for [LiquidGlassSlider].
class LiquidGlassSliderController extends ChangeNotifier {
  MethodChannel? _channel;

  /// Set the slider value programmatically.
  Future<void> setValue(double value, {bool animated = false}) async {
    await _channel.call<void>('setValue', {'value': value, 'animated': animated});
  }

  /// Update the slider range.
  Future<void> setRange({required double min, required double max}) async {
    await _channel.call<void>('setRange', {'min': min, 'max': max});
  }

  /// Enable or disable the slider.
  Future<void> setEnabled(bool enabled) async {
    await _channel.call<void>('setEnabled', {'enabled': enabled});
  }
}

/// A native `UISlider`, whose thumb turns to glass while dragging.
///
/// Renders nothing below iOS 26 and on other platforms; branch on
/// [NativeLiquidGlassUtils.supportsLiquidGlass] to supply your own control.
class LiquidGlassSlider extends StatefulWidget {
  /// Current slider value.
  final double value;

  /// Called when the slider value changes.
  final ValueChanged<double> onChanged;

  /// Called with the final value when the user lets go of the slider.
  ///
  /// Use it for work that is too expensive to do on every [onChanged].
  final ValueChanged<double>? onChangeEnd;

  /// Minimum value.
  final double min;

  /// Maximum value.
  final double max;

  /// Optional discrete step value.
  final double? step;

  /// Whether the slider is interactive.
  final bool enabled;

  /// Optional tint color for the filled track.
  final Color? color;

  /// Optional thumb tint color.
  final Color? thumbColor;

  /// Optional track tint color.
  final Color? trackColor;

  /// Optional background track tint color.
  final Color? trackBackgroundColor;

  /// Whether to draw the thumb. Without it the slider looks like the system's
  /// media scrubbers.
  final bool showThumb;

  /// Where the filled part of the track starts. Defaults to [min].
  ///
  /// Set it to 0 on a -1...1 slider, for example, to fill from the middle.
  final double? neutralValue;

  /// Height of the slider area. Defaults to 44.
  final double height;

  /// What VoiceOver calls this control. Without it, VoiceOver can only read the
  /// value: the native control has no visible label of its own.
  final String? semanticLabel;

  /// Optional controller for imperative updates.
  final LiquidGlassSliderController? controller;

  const LiquidGlassSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onChangeEnd,
    this.min = 0.0,
    this.max = 1.0,
    this.step,
    this.enabled = true,
    this.color,
    this.thumbColor,
    this.trackColor,
    this.trackBackgroundColor,
    this.showThumb = true,
    this.neutralValue,
    this.height = 44,
    this.semanticLabel,
    this.controller,
  }) : assert(min < max, 'min must be less than max.'),
       assert(value >= min && value <= max, 'value must be within [min, max].'),
       assert(step == null || step > 0, 'step must be > 0 when provided.'),
       assert(
         neutralValue == null || (neutralValue >= min && neutralValue <= max),
         'neutralValue must be within [min, max].',
       );

  @override
  State<LiquidGlassSlider> createState() => _LiquidGlassSliderState();
}

class _LiquidGlassSliderState extends State<LiquidGlassSlider> with LiquidGlassRouteSuppression, NativeGlassView {
  @override
  String get viewType => 'liquid-glass-slider-view';

  @override
  NativeGlassProps get nativeProps => {
    'setRange': {'min': widget.min, 'max': widget.max},
    'setStep': {'step': widget.step},
    'setValue': {'value': widget.value},
    'setEnabled': {'enabled': widget.enabled},
    'setStyle': {
      'color': widget.color?.toARGB32(),
      'thumbColor': widget.thumbColor?.toARGB32(),
      'trackColor': widget.trackColor?.toARGB32(),
      'trackBackgroundColor': widget.trackBackgroundColor?.toARGB32(),
      'showThumb': widget.showThumb,
      'neutralValue': widget.neutralValue,
    },
    'setSemanticLabel': {'semanticLabel': widget.semanticLabel},
  };

  @override
  void didUpdateWidget(covariant LiquidGlassSlider oldWidget) {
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
    // `UISlider` stores a `Float`, so rounding can land just outside the range.
    final value = (call.arguments as num).toDouble().clamp(widget.min, widget.max);
    switch (call.method) {
      case 'valueChanged':
        recordNativeState('setValue', {'value': value});
        widget.onChanged(value);
      case 'interactionEnded':
        widget.onChangeEnd?.call(value);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return const SizedBox();
    return SizedBox(
      height: widget.height,
      child: buildNativeView(gestureRecognizers: NativeGlassGestures.tapAndHorizontalDrag),
    );
  }
}
