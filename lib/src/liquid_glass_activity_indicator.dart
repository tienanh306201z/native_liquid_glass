import 'package:flutter/widgets.dart';

import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';

/// Style of the native iOS activity indicator.
enum LiquidGlassActivityIndicatorStyle {
  /// Medium-sized spinner (default).
  medium,

  /// Large spinner.
  large,
}

/// A native `UIActivityIndicatorView`.
///
/// Below iOS 26 and on other platforms, a spinner drawn by Flutter is shown
/// instead.
class LiquidGlassActivityIndicator extends StatefulWidget {
  /// Whether the indicator is animating.
  final bool animating;

  /// Whether the view is hidden when stopped. Defaults to true.
  final bool hidesWhenStopped;

  /// Style of the indicator.
  final LiquidGlassActivityIndicatorStyle style;

  /// Optional color override.
  final Color? color;

  /// Size of the widget area. Defaults to 44.
  final double size;

  const LiquidGlassActivityIndicator({
    super.key,
    this.animating = true,
    this.hidesWhenStopped = true,
    this.style = LiquidGlassActivityIndicatorStyle.medium,
    this.color,
    this.size = 44,
  }) : assert(size > 0, 'size must be > 0.');

  @override
  State<LiquidGlassActivityIndicator> createState() => _LiquidGlassActivityIndicatorState();
}

class _LiquidGlassActivityIndicatorState extends State<LiquidGlassActivityIndicator>
    with LiquidGlassRouteSuppression, NativeGlassView {
  @override
  String get viewType => 'liquid-glass-activity-indicator-view';

  @override
  Map<String, Object?> get creationOnlyParams => {
    'hidesWhenStopped': widget.hidesWhenStopped,
    'style': widget.style.name,
  };

  @override
  NativeGlassProps get nativeProps => {
    'setAnimating': {'animating': widget.animating},
    'setColor': {'color': widget.color?.toARGB32()},
  };

  @override
  Widget build(BuildContext context) {
    if (NativeLiquidGlassUtils.supportsLiquidGlass) {
      return SizedBox.square(
        dimension: widget.size,
        child: buildNativeView(key: ValueKey((widget.style, widget.hidesWhenStopped))),
      );
    }

    if (!widget.animating && widget.hidesWhenStopped) {
      return SizedBox(width: widget.size, height: widget.size);
    }

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Padding(
        padding: const EdgeInsets.all(8),
        child: Center(child: _FallbackActivityIndicator(color: widget.color)),
      ),
    );
  }
}

/// Widgets-layer replica of the iOS activity indicator (the look
/// `CircularProgressIndicator.adaptive` gave on iOS), used below iOS 26 so the
/// package does not import `package:flutter/material.dart` or `cupertino.dart`.
class _FallbackActivityIndicator extends StatefulWidget {
  const _FallbackActivityIndicator({this.color});

  final Color? color;

  @override
  State<_FallbackActivityIndicator> createState() => _FallbackActivityIndicatorState();
}

class _FallbackActivityIndicatorState extends State<_FallbackActivityIndicator> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(seconds: 1))
    ..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: 20,
      child: CustomPaint(
        painter: _ActivityTicksPainter(position: _controller, color: widget.color ?? const Color(0xFF999999)),
      ),
    );
  }
}

class _ActivityTicksPainter extends CustomPainter {
  _ActivityTicksPainter({required this.position, required this.color}) : super(repaint: position);

  static const int _tickCount = 8;

  final Animation<double> position;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    final tick = RRect.fromLTRBXY(-radius / 10, -radius, radius / 10, -radius / 2, radius / 10, radius / 10);
    final active = (position.value * _tickCount).floor();
    final paint = Paint();

    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    for (var i = 0; i < _tickCount; i++) {
      // The leading tick is opaque; trailing ticks fade out behind it.
      final age = (active - i) % _tickCount;
      paint.color = color.withValues(alpha: 1 - age * 0.11);
      canvas.drawRRect(tick, paint);
      canvas.rotate(2 * 3.141592653589793 / _tickCount);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ActivityTicksPainter old) => old.position != position || old.color != color;
}
