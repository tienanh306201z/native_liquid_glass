import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';

/// Controller for [LiquidGlassToggle].
class LiquidGlassToggleController extends ChangeNotifier {
  MethodChannel? _channel;

  /// Set the toggle value programmatically.
  Future<void> setValue(bool value, {bool animated = false}) async {
    await _channel.call<void>('setValue', {'value': value, 'animated': animated});
  }

  /// Enable or disable the toggle.
  Future<void> setEnabled(bool enabled) async {
    await _channel.call<void>('setEnabled', {'enabled': enabled});
  }
}

/// A native `UISwitch`, whose thumb turns to glass during interaction.
///
/// This is a controlled widget: if [onChanged] does not lead to a rebuild with
/// the new [value], the switch goes back to [value].
///
/// Renders nothing below iOS 26 and on other platforms; branch on
/// [NativeLiquidGlassUtils.supportsLiquidGlass] to supply your own control.
class LiquidGlassToggle extends StatefulWidget {
  /// Current toggle value.
  final bool value;

  /// Called when the toggle value changes.
  final ValueChanged<bool> onChanged;

  /// Whether the toggle is interactive.
  final bool enabled;

  /// Optional tint color for the on state.
  final Color? color;

  /// Optional height constraint. Defaults to 44.
  final double height;

  /// What VoiceOver calls this control. Without it, VoiceOver can only read the
  /// value: the native control has no visible label of its own.
  final String? semanticLabel;

  /// Optional controller for imperative updates.
  final LiquidGlassToggleController? controller;

  const LiquidGlassToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.color,
    this.height = 44,
    this.semanticLabel,
    this.controller,
  });

  @override
  State<LiquidGlassToggle> createState() => _LiquidGlassToggleState();
}

class _LiquidGlassToggleState extends State<LiquidGlassToggle> with LiquidGlassRouteSuppression, NativeGlassView {
  @override
  String get viewType => 'liquid-glass-toggle-view';

  @override
  NativeGlassProps get nativeProps => {
    'setValue': {'value': widget.value},
    'setEnabled': {'enabled': widget.enabled},
    'setColor': {'color': widget.color?.toARGB32()},
    'setSemanticLabel': {'semanticLabel': widget.semanticLabel},
  };

  @override
  void didUpdateWidget(covariant LiquidGlassToggle oldWidget) {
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
    final value = call.arguments as bool;
    recordNativeState('setValue', {'value': value});
    widget.onChanged(value);
    revertIfRejected();
  }

  @override
  Widget build(BuildContext context) {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return const SizedBox();
    return SizedBox(
      width: widget.height * 51.0 / 31.0,
      height: widget.height,
      child: buildNativeView(gestureRecognizers: NativeGlassGestures.tap),
    );
  }
}
