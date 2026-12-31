import 'package:flutter/widgets.dart';

import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';

/// A native `UIProgressView`.
///
/// Below iOS 26 and on other platforms, a bar drawn by Flutter is shown instead.
class LiquidGlassProgressView extends StatefulWidget {
  /// Current progress value, from 0.0 to 1.0.
  final double progress;

  /// Optional tint color for the filled portion of the track.
  final Color? progressTintColor;

  /// Optional tint color for the unfilled portion of the track.
  final Color? trackTintColor;

  /// Height of the widget area. Defaults to 8.
  final double height;

  const LiquidGlassProgressView({
    super.key,
    required this.progress,
    this.progressTintColor,
    this.trackTintColor,
    this.height = 8,
  }) : assert(progress >= 0.0 && progress <= 1.0, 'progress must be between 0.0 and 1.0.');

  @override
  State<LiquidGlassProgressView> createState() => _LiquidGlassProgressViewState();
}

class _LiquidGlassProgressViewState extends State<LiquidGlassProgressView>
    with LiquidGlassRouteSuppression, NativeGlassView {
  @override
  String get viewType => 'liquid-glass-progress-view';

  @override
  NativeGlassProps get nativeProps => {
    'setProgress': {'progress': widget.progress},
    'setColors': {
      'progressTintColor': widget.progressTintColor?.toARGB32(),
      'trackTintColor': widget.trackTintColor?.toARGB32(),
    },
  };

  @override
  Widget build(BuildContext context) {
    if (NativeLiquidGlassUtils.supportsLiquidGlass) {
      return SizedBox(height: widget.height, child: buildNativeView());
    }

    return SizedBox(
      height: widget.height,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(widget.height / 2),
        child: ColoredBox(
          color: widget.trackTintColor ?? const Color(0x33787880),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FractionallySizedBox(
              widthFactor: widget.progress.clamp(0.0, 1.0),
              heightFactor: 1,
              child: ColoredBox(color: widget.progressTintColor ?? const Color(0xFF007AFF)),
            ),
          ),
        ),
      ),
    );
  }
}
