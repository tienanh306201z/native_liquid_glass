import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';

/// Mode of the date picker.
enum LiquidGlassDatePickerMode {
  /// Date only (year, month, day).
  date,

  /// Time only (hour, minute).
  time,

  /// Date and time.
  dateAndTime,
}

/// Preferred display style of the date picker.
enum LiquidGlassDatePickerStyle {
  /// Compact inline display.
  compact,

  /// Full inline calendar/time wheels.
  inline,

  /// Spinning wheel columns.
  wheels,
}

/// Controller for [LiquidGlassDatePicker].
class LiquidGlassDatePickerController extends ChangeNotifier {
  MethodChannel? _channel;

  /// Set the date programmatically.
  Future<void> setDate(DateTime date, {bool animated = false}) async {
    await _channel.call<void>('setDate', {'date': date.millisecondsSinceEpoch, 'animated': animated});
  }

  /// Set minimum date.
  Future<void> setMinimumDate(DateTime date) async {
    await _channel.call<void>('setMinimumDate', {'date': date.millisecondsSinceEpoch});
  }

  /// Set maximum date.
  Future<void> setMaximumDate(DateTime date) async {
    await _channel.call<void>('setMaximumDate', {'date': date.millisecondsSinceEpoch});
  }
}

/// A native `UIDatePicker` for dates, times or both, in compact, inline or
/// wheels style.
///
/// [initialDate] is only used when the picker is created; use a [controller] to
/// change the date afterwards.
///
/// Renders nothing below iOS 26 and on other platforms; branch on
/// [NativeLiquidGlassUtils.supportsLiquidGlass] to supply your own control.
class LiquidGlassDatePicker extends StatefulWidget {
  /// The initial date.
  final DateTime initialDate;

  /// Picker mode.
  final LiquidGlassDatePickerMode mode;

  /// Preferred display style.
  final LiquidGlassDatePickerStyle style;

  /// Called when the selected date changes.
  final ValueChanged<DateTime> onDateChanged;

  /// Minimum selectable date.
  final DateTime? minimumDate;

  /// Maximum selectable date.
  final DateTime? maximumDate;

  /// Minute interval for time selection (1, 2, 3, 4, 5, 6, 10, 12, 15, 20, 30).
  final int minuteInterval;

  /// Optional tint color.
  final Color? color;

  /// Height of the picker. Defaults vary by style.
  final double height;

  /// Optional controller for imperative updates.
  final LiquidGlassDatePickerController? controller;

  const LiquidGlassDatePicker({
    super.key,
    required this.initialDate,
    required this.onDateChanged,
    this.mode = LiquidGlassDatePickerMode.dateAndTime,
    this.style = LiquidGlassDatePickerStyle.compact,
    this.minimumDate,
    this.maximumDate,
    this.minuteInterval = 1,
    this.color,
    this.height = 200,
    this.controller,
  });

  @override
  State<LiquidGlassDatePicker> createState() => _LiquidGlassDatePickerState();
}

class _LiquidGlassDatePickerState extends State<LiquidGlassDatePicker>
    with LiquidGlassRouteSuppression, NativeGlassView {
  @override
  String get viewType => 'liquid-glass-date-picker-view';

  @override
  Map<String, Object?> get creationOnlyParams => {'initialDate': widget.initialDate.millisecondsSinceEpoch};

  @override
  NativeGlassProps get nativeProps => {
    'updateConfig': {'mode': widget.mode.index, 'style': widget.style.index, 'minuteInterval': widget.minuteInterval},
    'setLimits': {
      'minimumDate': widget.minimumDate?.millisecondsSinceEpoch,
      'maximumDate': widget.maximumDate?.millisecondsSinceEpoch,
    },
    'setColor': {'color': widget.color?.toARGB32()},
  };

  @override
  void didUpdateWidget(covariant LiquidGlassDatePicker oldWidget) {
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
    if (call.method != 'dateChanged') return;
    widget.onDateChanged(DateTime.fromMillisecondsSinceEpoch(call.arguments as int));
  }

  @override
  Widget build(BuildContext context) {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return const SizedBox();
    return SizedBox(
      height: widget.height,
      child: buildNativeView(gestureRecognizers: NativeGlassGestures.tapAndDrag),
    );
  }
}
