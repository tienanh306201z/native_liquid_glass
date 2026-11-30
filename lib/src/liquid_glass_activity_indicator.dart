import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_liquid_glass_utils.dart';

/// Style of the native iOS activity indicator.
enum LiquidGlassActivityIndicatorStyle {
  /// Medium-sized spinner (default).
  medium,

  /// Large spinner.
  large,
}

/// A native iOS activity indicator (UIActivityIndicatorView) with Liquid Glass
/// effects on iOS 26+.
///
/// On iOS, this renders a native `UIActivityIndicatorView` through `UiKitView`.
/// On non-iOS platforms, falls back to Flutter's [CircularProgressIndicator].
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
  State<LiquidGlassActivityIndicator> createState() =>
      _LiquidGlassActivityIndicatorState();
}

class _LiquidGlassActivityIndicatorState
    extends State<LiquidGlassActivityIndicator> with LiquidGlassRouteSuppression {
  MethodChannel? _nativeChannel;
  @override MethodChannel? get suppressionChannel => _nativeChannel;
  bool? _lastAnimating;
  int? _lastColor;

  @override
  void didUpdateWidget(covariant LiquidGlassActivityIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPropsToNativeIfNeeded();
  }

  Future<void> _syncPropsToNativeIfNeeded() async {
    final ch = _nativeChannel;
    if (ch == null) return;

    try {
      if (_lastAnimating != widget.animating) {
        await ch.invokeMethod('setAnimating', {'animating': widget.animating});
        _lastAnimating = widget.animating;
      }
      final color = widget.color?.toARGB32();
      if (_lastColor != color) {
        await ch.invokeMethod('setColor', {'color': color});
        _lastColor = color;
      }
    } catch (_) {
      // Native view may be torn down mid-sync (MissingPluginException /
      // PlatformException); swallow so it doesn't surface as an unhandled
      // async error.
    }
  }

  void _onPlatformViewCreated(int viewId) {
    _nativeChannel?.setMethodCallHandler(null);
    final channel = MethodChannel('liquid-glass-activity-indicator-view/$viewId');
    _nativeChannel = channel;
    _lastAnimating = widget.animating;
    _lastColor = widget.color?.toARGB32();
    syncGlassRouteVisibility();
  }

  @override
  void dispose() {
    _nativeChannel?.setMethodCallHandler(null);
    super.dispose();
  }

  Map<String, Object?> _buildCreationParams() {
    return <String, Object?>{
      'animating': widget.animating,
      'hidesWhenStopped': widget.hidesWhenStopped,
      'style': widget.style.name,
      'color': widget.color?.toARGB32(),
    };
  }

  @override
  Widget build(BuildContext context) {
    if (NativeLiquidGlassUtils.supportsLiquidGlass) {
      return SizedBox(
        width: widget.size,
        height: widget.size,
        child: UiKitView(
          viewType: 'liquid-glass-activity-indicator-view',
          creationParams: _buildCreationParams(),
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: _onPlatformViewCreated,
        ),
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
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(seconds: 1))..repeat();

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
        painter: _ActivityTicksPainter(
          position: _controller,
          color: widget.color ?? const Color(0xFF999999),
        ),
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
