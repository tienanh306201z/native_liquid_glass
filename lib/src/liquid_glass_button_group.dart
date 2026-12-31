import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'liquid_glass_button.dart' show LiquidGlassImagePlacement, LiquidGlassButtonStyle;
import 'shares/liquid_glass_icon.dart';
import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_icons.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';
import 'utils/text_style_utils.dart';

/// Data model for a button inside [LiquidGlassButtonGroup].
///
/// Each button is described by its data—not as a widget—because the group
/// renders all buttons inside a single native platform view to support
/// unified glass effect blending.
class LiquidGlassButtonData {
  /// Button text label. If null, the button is icon-only.
  final String? label;

  /// Icon displayed in the button.
  ///
  /// On iOS, SF Symbols are rendered natively. [IconData] and asset icons are
  /// rasterized to PNG and sent to the native platform view.
  final NativeLiquidGlassIcon? icon;

  /// What VoiceOver calls the button. Defaults to [label]; set it for icon-only
  /// buttons.
  final String? semanticLabel;

  /// Callback when the button is pressed.
  final VoidCallback? onPressed;

  /// Whether the button is interactive.
  final bool enabled;

  /// Icon size used by native and fallback rendering.
  final double iconSize;

  /// Optional icon color override.
  final Color? iconColor;

  /// Optional foreground (label text) color.
  final Color? foregroundColor;

  /// Optional text style for the button label.
  ///
  /// Supported properties: [TextStyle.fontSize], [TextStyle.fontWeight],
  /// [TextStyle.fontFamily], and [TextStyle.letterSpacing].
  final TextStyle? labelTextStyle;

  /// Optional glass tint color for this button.
  final Color? tint;

  /// Explicit label text color.
  ///
  /// When provided, overrides [foregroundColor] for the text.
  final Color? labelColor;

  /// Optional badge value displayed on the button.
  ///
  /// When non-null and non-empty, a badge with text is shown.
  /// For a dot badge without text, leave this null and set [showBadge] to true.
  final String? badgeValue;

  /// Whether to show a badge indicator on the button.
  ///
  /// When true without [badgeValue], shows a small dot badge.
  final bool showBadge;

  /// Badge background color. Defaults to red when null.
  final Color? badgeColor;

  /// Badge text color when [badgeValue] is set. Defaults to white when null.
  final Color? badgeTextColor;

  /// Badge size. For text badges, controls font size. For dot badges, controls diameter.
  final double? badgeSize;

  /// Image placement relative to the label text.
  final LiquidGlassImagePlacement imagePlacement;

  /// Spacing between icon and label.
  final double imagePadding;

  /// Optional custom corner radius. When null, uses capsule shape.
  final double? borderRadius;

  /// Optional custom content padding.
  final EdgeInsets? padding;

  /// Optional fixed width.
  final double? width;

  /// Optional fixed height.
  final double? height;

  /// Visual style for this button. Defaults to [LiquidGlassButtonStyle.glass].
  final LiquidGlassButtonStyle style;

  /// Whether native glass effect should be interactive.
  final bool interactive;

  /// Whether the button responds to touch events.
  final bool interaction;

  /// Maximum number of lines for the label text.
  final int? maxLines;

  /// Optional ID for glass effect union.
  final String? glassEffectUnionId;

  /// Optional ID for glass effect morphing transitions.
  final String? glassEffectId;

  const LiquidGlassButtonData({
    this.label,
    this.icon,
    this.semanticLabel,
    this.onPressed,
    this.enabled = true,
    this.iconSize = 18,
    this.iconColor,
    this.foregroundColor,
    this.labelTextStyle,
    this.tint,
    this.labelColor,
    this.badgeValue,
    this.showBadge = false,
    this.badgeColor,
    this.badgeTextColor,
    this.badgeSize,
    this.imagePlacement = LiquidGlassImagePlacement.leading,
    this.imagePadding = 8,
    this.borderRadius,
    this.padding,
    this.width,
    this.height,
    this.style = LiquidGlassButtonStyle.glass,
    this.interactive = true,
    this.interaction = true,
    this.maxLines,
    this.glassEffectUnionId,
    this.glassEffectId,
  });
}

/// Buttons drawn together in **one** native view, with glass that blends where
/// they come close to each other.
///
/// Prefer this over a [Row] of [LiquidGlassButton]s: one native view instead of
/// one per button.
///
/// Renders nothing below iOS 26 and on other platforms; branch on
/// [NativeLiquidGlassUtils.supportsLiquidGlass] to supply your own buttons.
class LiquidGlassButtonGroup extends StatefulWidget {
  /// Button data models.
  final List<LiquidGlassButtonData> buttons;

  /// Layout direction.
  final Axis axis;

  /// Spacing between buttons.
  final double spacing;

  /// Spacing used for glass effect blending (should be > [spacing]).
  final double spacingForGlass;

  const LiquidGlassButtonGroup({
    super.key,
    required this.buttons,
    this.axis = Axis.horizontal,
    this.spacing = 8.0,
    this.spacingForGlass = 40.0,
  }) : assert(buttons.length > 0, 'At least one button is required.');

  @override
  State<LiquidGlassButtonGroup> createState() => _LiquidGlassButtonGroupState();
}

class _LiquidGlassButtonGroupState extends State<LiquidGlassButtonGroup>
    with LiquidGlassRouteSuppression, NativeGlassView, NativeGlassIcons {
  double? _nativeHeight;

  @override
  String get viewType => 'liquid-glass-button-group-view';

  @override
  Iterable<NativeLiquidGlassIcon?> get icons => widget.buttons.map((button) => button.icon);

  @override
  NativeGlassProps get nativeProps => {
    'updateButtons': {
      'buttons': [for (final button in widget.buttons) _buttonParams(button)],
      'axis': widget.axis.name,
      'spacing': widget.spacing,
      'spacingForGlass': widget.spacingForGlass,
    },
  };

  Map<String, Object?> _buttonParams(LiquidGlassButtonData button) {
    final padding = button.padding;
    return {
      'title': button.label,
      'semanticLabel': button.semanticLabel,
      ...?button.icon?.toNativeMap(iconPayload(button.icon)),
      'enabled': button.enabled,
      'iconOnly': button.label == null,
      'iconSize': button.iconSize,
      'iconColor': button.iconColor?.toARGB32(),
      'foregroundColor': button.foregroundColor?.toARGB32(),
      'labelColor': button.labelColor?.toARGB32(),
      'labelStyle': textStylePayload(button.labelTextStyle),
      'tint': button.tint?.toARGB32(),
      'badgeValue': button.badgeValue,
      'showBadge': button.showBadge || button.badgeValue != null,
      'badgeColor': button.badgeColor?.toARGB32(),
      'badgeTextColor': button.badgeTextColor?.toARGB32(),
      'badgeSize': button.badgeSize,
      'imagePlacement': button.imagePlacement.name,
      'imagePadding': button.imagePadding,
      'borderRadius': button.borderRadius,
      if (padding != null) ...{
        'paddingTop': padding.top,
        'paddingBottom': padding.bottom,
        'paddingLeft': padding.left,
        'paddingRight': padding.right,
      },
      'width': button.width,
      'height': button.height,
      'buttonStyle': button.style.name,
      'interactive': button.interactive,
      'interaction': button.interaction,
      'maxLines': button.maxLines,
      'glassEffectUnionId': button.glassEffectUnionId,
      'glassEffectId': button.glassEffectId,
    };
  }

  @override
  void onNativeViewCreated(MethodChannel channel) => _measure('getIntrinsicSize');

  /// `updateButtons` replies with the group's new size.
  @override
  void sendToNative(String method, Map<String, Object?> args) => _measure(method, args);

  Future<void> _measure(String method, [Map<String, Object?>? args]) async {
    final size = await nativeChannel.call<Map<Object?, Object?>>(method, args);
    final height = (size?['height'] as num?)?.toDouble();
    if (!mounted || height == null || height <= 0 || height == _nativeHeight) return;
    setState(() => _nativeHeight = height);
  }

  @override
  void onNativeCall(MethodCall call) {
    if (call.method != 'onButtonPressed') return;
    final index = call.arguments as int;
    if (index < widget.buttons.length) widget.buttons[index].onPressed?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return const SizedBox();
    return SizedBox(
      height: _nativeHeight ?? 56,
      child: buildNativeView(gestureRecognizers: NativeGlassGestures.tap),
    );
  }
}
