import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'shares/liquid_glass_border.dart';
import 'shares/liquid_glass_icon.dart';
import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_icons.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';
import 'utils/text_style_utils.dart';

/// Image placement options for buttons with both image and label.
enum LiquidGlassImagePlacement {
  /// Image placed before the text (default).
  leading,

  /// Image placed after the text.
  trailing,

  /// Image placed above the text.
  top,

  /// Image placed below the text.
  bottom,
}

/// Visual style for [LiquidGlassButton].
///
/// Mirrors the system's button styles.
enum LiquidGlassButtonStyle {
  /// Automatic style chosen by the system.
  automatic,

  /// Minimal, label-only appearance with no background shape.
  plain,

  /// Gray tinted background.
  gray,

  /// Tinted background using the button's tint color.
  tinted,

  /// Bordered style with a subtle stroke border.
  bordered,

  /// Prominent bordered style with a filled tint background.
  borderedProminent,

  /// Filled background using the button's tint color.
  filled,

  /// Liquid Glass background.
  glass,

  /// More transparent Liquid Glass, for buttons over photos and video.
  clearGlass,

  /// Liquid Glass background filled with the button's tint color.
  prominentGlass,
}

/// A native Liquid Glass button.
///
/// Renders nothing below iOS 26 and on other platforms; branch on
/// [NativeLiquidGlassUtils.supportsLiquidGlass] to supply your own button.
///
/// Several buttons next to each other belong in a [LiquidGlassButtonGroup],
/// which draws all of them in one native view.
///
/// Use the default constructor for text buttons with an optional icon, and
/// [LiquidGlassButton.icon] for icon-only buttons.
class LiquidGlassButton extends StatefulWidget {
  /// Button title text. Null in icon-only mode.
  final String? label;

  /// Called when the button is pressed.
  ///
  /// If null, the button is disabled.
  final VoidCallback? onPressed;

  /// Optional icon displayed in the button.
  ///
  /// On iOS, the icon is sent to the native platform view. SF Symbols are
  /// rendered natively; [IconData] and asset icons are rasterized to PNG.
  /// On non-iOS platforms it falls back to a Flutter widget.
  final NativeLiquidGlassIcon? icon;

  /// Optional fixed width. Only used in text button mode.
  ///
  /// When null, width wraps content size.
  final double? width;

  /// Optional fixed button height. Only used in text button mode.
  ///
  /// When null, height wraps content size.
  final double? height;

  /// Square size for icon-only mode. Only used with [LiquidGlassButton.icon].
  ///
  /// When null, the button wraps its content — sized from [iconSize] plus
  /// a minimum 44pt touch target, then refined to the native intrinsic
  /// size once the platform view reports it. Matches Flutter button
  /// semantics: no constraint → size to content.
  final double? size;

  /// Icon size used by native and fallback rendering.
  final double iconSize;

  /// Optional foreground color used for native title/icon and fallback label.
  final Color? foregroundColor;

  /// Optional icon color override.
  ///
  /// When provided, icon rendering uses this color instead of
  /// [foregroundColor].
  final Color? iconColor;

  /// Optional tint color for native iOS glass effect.
  final Color? tint;

  /// Spacing between icon and label.
  final double imagePadding;

  /// Whether native iOS glass effect should be interactive.
  final bool interactive;

  /// Optional ID for glass effect union.
  ///
  /// When multiple buttons share the same [glassEffectUnionId], they will
  /// be combined into a single unified Liquid Glass effect.
  /// Only applies on iOS 26+.
  final String? glassEffectUnionId;

  /// Optional ID for glass effect morphing transitions.
  ///
  /// When a button with a [glassEffectId] appears or disappears, it will
  /// morph into/out of other buttons with the same ID.
  /// Only applies on iOS 26+.
  final String? glassEffectId;

  /// Optional text style for the button label.
  ///
  /// Supported properties: [TextStyle.fontSize], [TextStyle.fontWeight],
  /// [TextStyle.fontFamily], and [TextStyle.letterSpacing].
  /// Only used in text-button mode (not icon-only).
  final TextStyle? labelTextStyle;

  /// Image placement relative to the label text.
  final LiquidGlassImagePlacement imagePlacement;

  /// Optional badge value displayed on the button.
  ///
  /// When non-null and non-empty, a badge with text is displayed at the
  /// top-right corner. Accepts any text (e.g. "3", "99+", "NEW").
  /// For a dot badge without text, leave this null and set [showBadge] to true.
  final String? badgeValue;

  /// Whether to show a badge indicator on the button.
  ///
  /// When true without [badgeValue], shows a small dot badge (notification
  /// indicator). When [badgeValue] is set, this defaults to true automatically.
  final bool showBadge;

  /// Badge background color.
  ///
  /// Defaults to red when null.
  final Color? badgeColor;

  /// Badge text color when [badgeValue] is set.
  ///
  /// Defaults to white when null.
  final Color? badgeTextColor;

  /// Badge size.
  ///
  /// For text badges, this controls the font size (default 12).
  /// For dot badges, this controls the dot diameter (default 10).
  final double? badgeSize;

  /// What VoiceOver calls the button. Defaults to [label]; always set it for
  /// icon-only buttons, which otherwise read out the name of their SF Symbol.
  final String? tooltip;

  /// Visual style for the button.
  ///
  /// Defaults to [LiquidGlassButtonStyle.prominentGlass] for text buttons and
  /// [LiquidGlassButtonStyle.glass] for icon-only buttons.
  final LiquidGlassButtonStyle style;

  /// Optional custom corner radius.
  ///
  /// When null, the button uses a fully rounded capsule shape.
  final double? borderRadius;

  /// Optional custom content padding.
  ///
  /// When null, the native default padding is used.
  final EdgeInsets? padding;

  /// Whether the button responds to user interaction without changing appearance.
  ///
  /// When false, touch events are blocked but the button keeps its normal
  /// visual state (no dimming). To also dim/disable visually, set
  /// [onPressed] to null or use [enabled].
  ///
  /// Defaults to true.
  final bool interaction;

  /// Explicit label text color.
  ///
  /// When provided, overrides any color derived from [foregroundColor] or the
  /// system tint on the text.
  final Color? labelColor;

  /// Maximum number of lines for the label text.
  ///
  /// Defaults to 1. Set to null for unlimited lines.
  final int? maxLines;

  /// Optional stroked border drawn on top of the button's glass
  /// material, following the button's shape (capsule or rounded rect
  /// per [borderRadius]).
  final LiquidGlassBorder? border;

  /// Whether this button is in icon-only mode.
  final bool _iconOnly;

  /// Creates a native Liquid Glass text button with an optional icon.
  const LiquidGlassButton({
    super.key,
    required String this.label,
    required this.onPressed,
    this.icon,
    this.width,
    this.height,
    this.iconSize = 18,
    this.foregroundColor,
    this.iconColor,
    this.tint,
    this.imagePadding = 8,
    this.interactive = true,
    this.glassEffectUnionId,
    this.glassEffectId,
    this.imagePlacement = LiquidGlassImagePlacement.leading,
    this.badgeValue,
    this.showBadge = false,
    this.badgeColor,
    this.badgeTextColor,
    this.badgeSize,
    this.labelTextStyle,
    this.style = LiquidGlassButtonStyle.prominentGlass,
    this.borderRadius,
    this.padding,
    this.interaction = true,
    this.labelColor,
    this.maxLines = 1,
    this.border,
  }) : _iconOnly = false,
       size = null,
       tooltip = null,
       assert(width == null || width > 0, 'width must be > 0 when provided.'),
       assert(height == null || height > 0, 'height must be > 0 when provided.'),
       assert(iconSize > 0, 'iconSize must be > 0.'),
       assert(imagePadding >= 0, 'imagePadding must be >= 0.');

  /// Creates a native Liquid Glass icon-only button.
  ///
  /// When [size] is null (the default), the button wraps its content —
  /// sized from [iconSize] with a minimum 44pt touch target, then
  /// refined to the native intrinsic size reported by the platform view.
  const LiquidGlassButton.icon({
    super.key,
    required this.onPressed,
    required NativeLiquidGlassIcon this.icon,
    this.size,
    this.iconSize = 20,
    this.tooltip,
    this.iconColor,
    this.tint,
    this.interactive = true,
    this.glassEffectUnionId,
    this.glassEffectId,
    this.style = LiquidGlassButtonStyle.glass,
    this.borderRadius,
    this.padding,
    this.interaction = true,
    this.badgeValue,
    this.showBadge = false,
    this.badgeColor,
    this.badgeTextColor,
    this.badgeSize,
    this.border,
  }) : _iconOnly = true,
       label = null,
       foregroundColor = null,
       labelColor = null,
       width = null,
       height = null,
       imagePadding = 0,
       imagePlacement = LiquidGlassImagePlacement.leading,
       labelTextStyle = null,
       maxLines = null,
       assert(size == null || size > 0, 'size must be > 0.'),
       assert(iconSize > 0, 'iconSize must be > 0.');

  @override
  State<LiquidGlassButton> createState() => _LiquidGlassButtonState();
}

class _LiquidGlassButtonState extends State<LiquidGlassButton>
    with LiquidGlassRouteSuppression, NativeGlassView, NativeGlassIcons {
  /// Size reported by the native button, for the dimensions the caller left open.
  Size? _nativeSize;

  /// Label measurement, repeated only when something that affects it changes.
  Object? _estimateKey;
  Size _estimate = Size.zero;

  @override
  String get viewType => 'liquid-glass-button-view';

  @override
  Iterable<NativeLiquidGlassIcon?> get icons => [widget.icon];

  @override
  NativeGlassProps get nativeProps {
    final isIconOnly = widget._iconOnly;
    // Fixed dimensions only: the native side measures the others, and feeding a
    // measurement back would start another round trip.
    final width = isIconOnly ? widget.size : _finite(widget.width);
    final height = isIconOnly ? widget.size : widget.height;
    final padding = widget.padding;
    return {
      'updateConfig': {
        'title': widget.label,
        'semanticLabel': widget.tooltip,
        ...?widget.icon?.toNativeMap(iconPayload(widget.icon)),
        'width': width ?? (isIconOnly ? _iconOnlyEstimate : null),
        'height': height ?? (isIconOnly ? _iconOnlyEstimate : _textEstimate.height),
        'enabled': widget.onPressed != null,
        'iconOnly': isIconOnly,
        'iconSize': widget.iconSize,
        'foregroundColor': widget.foregroundColor?.toARGB32(),
        'iconColor': widget.iconColor?.toARGB32(),
        'labelColor': widget.labelColor?.toARGB32(),
        'tint': widget.tint?.toARGB32(),
        'imagePadding': widget.imagePadding,
        'imagePlacement': widget.imagePlacement.name,
        'interactive': widget.interactive,
        'interaction': widget.interaction,
        'glassEffectUnionId': widget.glassEffectUnionId,
        'glassEffectId': widget.glassEffectId,
        'buttonStyle': widget.style.name,
        'borderRadius': widget.borderRadius,
        if (padding != null) ...{
          'paddingTop': padding.top,
          'paddingBottom': padding.bottom,
          'paddingLeft': padding.left,
          'paddingRight': padding.right,
        },
        'badgeValue': widget.badgeValue,
        'showBadge': widget.showBadge || widget.badgeValue != null,
        'badgeColor': widget.badgeColor?.toARGB32(),
        'badgeTextColor': widget.badgeTextColor?.toARGB32(),
        'badgeSize': widget.badgeSize,
        'labelStyle': textStylePayload(widget.labelTextStyle),
        'maxLines': widget.maxLines,
        ...?widget.border?.toMap(),
      },
    };
  }

  bool get _wrapsWidth => widget._iconOnly ? widget.size == null : widget.width == null;

  @override
  void onNativeViewCreated(MethodChannel channel) {
    if (_wrapsWidth) _measure('getIntrinsicSize');
  }

  /// `updateConfig` replies with the button's new size, which saves a second
  /// round trip.
  @override
  void sendToNative(String method, Map<String, Object?> args) {
    if (method == 'updateConfig' && _wrapsWidth) {
      _measure(method, args);
    } else {
      super.sendToNative(method, args);
    }
  }

  Future<void> _measure(String method, [Map<String, Object?>? args]) async {
    final size = await nativeChannel.call<Map<Object?, Object?>>(method, args);
    if (!mounted || size == null) return;
    final measured = Size((size['width'] as num).toDouble(), (size['height'] as num).toDouble());
    if (measured.isEmpty || measured == _nativeSize) return;
    setState(() => _nativeSize = measured);
  }

  @override
  void onNativeCall(MethodCall call) {
    if (call.method == 'onPressed') widget.onPressed?.call();
  }

  static double? _finite(double? value) => value != null && value.isFinite ? value : null;

  /// Icon plus padding, but at least the 44 pt touch target Apple asks for.
  double get _iconOnlyEstimate => math.max(44, widget.iconSize + 24);

  /// Size of the label with the system button's insets, used until the native
  /// button reports its own.
  Size get _textEstimate {
    final style = widget.labelTextStyle;
    final hasIcon = widget.icon != null;
    final isVertical =
        widget.imagePlacement == LiquidGlassImagePlacement.top ||
        widget.imagePlacement == LiquidGlassImagePlacement.bottom;
    final key = (widget.label, textStyleSignature(style), hasIcon, isVertical, widget.iconSize, widget.imagePadding);
    if (key == _estimateKey) return _estimate;

    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      maxLines: 1,
      text: TextSpan(
        text: widget.label,
        style: TextStyle(
          fontSize: style?.fontSize ?? 17,
          fontWeight: style?.fontWeight ?? FontWeight.w600,
          fontFamily: style?.fontFamily,
          letterSpacing: style?.letterSpacing,
          height: 1,
        ),
      ),
    )..layout();
    var width = painter.width;
    var height = painter.height;
    painter.dispose();
    if (hasIcon && isVertical) {
      width = math.max(width, widget.iconSize);
      height += widget.iconSize + widget.imagePadding;
    } else if (hasIcon) {
      width += widget.iconSize + widget.imagePadding;
    }
    _estimateKey = key;
    return _estimate = Size(math.max(44, (width + 32).ceilToDouble()), math.max(32, (height + 20).ceilToDouble()));
  }

  @override
  Widget build(BuildContext context) {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return const SizedBox();

    final double width, height;
    if (widget._iconOnly) {
      width = height = widget.size ?? _nativeSize?.longestSide ?? _iconOnlyEstimate;
    } else {
      width = widget.width ?? _nativeSize?.width ?? _textEstimate.width;
      height = widget.height ?? _textEstimate.height;
    }
    final button = SizedBox(
      width: width,
      height: height,
      child: buildNativeView(gestureRecognizers: NativeGlassGestures.tap),
    );
    if (!_wrapsWidth) return button;
    // A parent that stretches its children (a stretched Column, for example)
    // would otherwise force the button to full width.
    return UnconstrainedBox(constrainedAxis: Axis.vertical, alignment: AlignmentDirectional.centerStart, child: button);
  }
}
