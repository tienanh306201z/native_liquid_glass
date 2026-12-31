import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';

/// A native `UISegmentedControl`, whose selection turns to glass while dragging.
///
/// This is a controlled widget: if [onValueChanged] does not lead to a rebuild
/// with the new [selectedIndex], the selection goes back.
///
/// Renders nothing below iOS 26 and on other platforms; branch on
/// [NativeLiquidGlassUtils.supportsLiquidGlass] to supply your own control.
class LiquidGlassSegmentedControl extends StatefulWidget {
  /// Labels for each segment.
  final List<String> labels;

  /// Currently selected segment index.
  final int selectedIndex;

  /// Called when the selected segment changes.
  final ValueChanged<int> onValueChanged;

  /// Whether the control is interactive.
  final bool enabled;

  /// Optional color of the selected segment.
  final Color? color;

  /// Height of the control. Defaults to 32.
  final double height;

  const LiquidGlassSegmentedControl({
    super.key,
    required this.labels,
    required this.selectedIndex,
    required this.onValueChanged,
    this.enabled = true,
    this.color,
    this.height = 32,
  }) : assert(labels.length > 0, 'At least one label is required.'),
       assert(selectedIndex >= 0 && selectedIndex < labels.length, 'selectedIndex must be within [0, labels.length).');

  @override
  State<LiquidGlassSegmentedControl> createState() => _LiquidGlassSegmentedControlState();
}

class _LiquidGlassSegmentedControlState extends State<LiquidGlassSegmentedControl>
    with LiquidGlassRouteSuppression, NativeGlassView {
  @override
  String get viewType => 'liquid-glass-segmented-control-view';

  @override
  NativeGlassProps get nativeProps => {
    'updateSegments': {'labels': widget.labels},
    'setSelectedIndex': {'selectedIndex': widget.selectedIndex},
    'setEnabled': {'enabled': widget.enabled},
    'setColor': {'color': widget.color?.toARGB32()},
  };

  @override
  void onNativeCall(MethodCall call) {
    if (call.method != 'valueChanged') return;
    final index = call.arguments as int;
    recordNativeState('setSelectedIndex', {'selectedIndex': index});
    widget.onValueChanged(index);
    revertIfRejected();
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
