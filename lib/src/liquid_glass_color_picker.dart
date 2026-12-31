import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';

/// A native `UIColorWell`: a color swatch that opens the system color picker.
///
/// Renders nothing below iOS 26 and on other platforms; branch on
/// [NativeLiquidGlassUtils.supportsLiquidGlass] to supply your own control.
class LiquidGlassColorPicker extends StatefulWidget {
  /// The initially selected color.
  final Color selectedColor;

  /// Called when a color is selected.
  final ValueChanged<Color> onColorChanged;

  /// Optional title shown in the system color picker.
  final String? title;

  /// Whether alpha/opacity selection is supported.
  final bool supportsAlpha;

  /// Size of the color swatch. Defaults to 44.
  final double size;

  const LiquidGlassColorPicker({
    super.key,
    required this.selectedColor,
    required this.onColorChanged,
    this.title,
    this.supportsAlpha = true,
    this.size = 44,
  });

  @override
  State<LiquidGlassColorPicker> createState() => _LiquidGlassColorPickerState();
}

class _LiquidGlassColorPickerState extends State<LiquidGlassColorPicker>
    with LiquidGlassRouteSuppression, NativeGlassView {
  @override
  String get viewType => 'liquid-glass-color-picker-view';

  @override
  NativeGlassProps get nativeProps => {
    'setColor': {'color': widget.selectedColor.toARGB32()},
    'setOptions': {'title': widget.title, 'supportsAlpha': widget.supportsAlpha},
  };

  @override
  void onNativeCall(MethodCall call) {
    if (call.method != 'colorChanged') return;
    final argb = call.arguments as int;
    recordNativeState('setColor', {'color': argb});
    widget.onColorChanged(Color(argb));
  }

  @override
  Widget build(BuildContext context) {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return const SizedBox();
    return SizedBox.square(
      dimension: widget.size,
      child: buildNativeView(gestureRecognizers: NativeGlassGestures.tap),
    );
  }
}
