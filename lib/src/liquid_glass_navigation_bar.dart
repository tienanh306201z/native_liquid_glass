import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'shares/liquid_glass_icon.dart';
import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_icons.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';
import 'utils/text_style_utils.dart';

/// A navigation bar item for leading/trailing actions.
class LiquidGlassNavBarItem {
  /// Unique identifier for tap callbacks.
  final String id;

  /// Icon for this item.
  final NativeLiquidGlassIcon? icon;

  /// Text shown when there is no [icon]. With an icon, VoiceOver reads it.
  final String? label;

  /// Optional icon size override for this item on iOS.
  final double? iconSize;

  /// Whether the item can be tapped.
  final bool enabled;

  /// Whether to draw the item on its own tinted glass, like the "Done" button of
  /// system screens.
  final bool isProminent;

  /// Text of the item's badge.
  final String? badgeValue;

  /// Whether to show a dot badge when there is no [badgeValue].
  final bool showBadge;

  const LiquidGlassNavBarItem({
    required this.id,
    this.icon,
    this.label,
    this.iconSize,
    this.enabled = true,
    this.isProminent = false,
    this.badgeValue,
    this.showBadge = false,
  });

  Map<String, Object?> toMap([NativeLiquidGlassIconPayload? payload]) {
    return <String, Object?>{
      'id': id,
      'sfSymbol': icon?.sfSymbolName,
      'iconDataPng': ?payload?.iconDataPng,
      'assetIconPng': ?payload?.assetIconPng,
      'label': label,
      'iconSize': ?iconSize,
      'enabled': enabled,
      'isProminent': isProminent,
      'badgeValue': badgeValue,
      'showBadge': showBadge,
    };
  }
}

/// A native `UINavigationBar`.
///
/// Renders nothing below iOS 26 and on other platforms; branch on
/// [NativeLiquidGlassUtils.supportsLiquidGlass] to supply your own bar.
class LiquidGlassNavigationBar extends StatefulWidget {
  /// Title text.
  final String title;

  /// Optional second line below the title.
  final String? subtitle;

  /// Whether to use a large title style.
  final bool largeTitle;

  /// Leading bar button items.
  final List<LiquidGlassNavBarItem> leadingItems;

  /// Trailing bar button items.
  final List<LiquidGlassNavBarItem> trailingItems;

  /// Called when a bar button item is tapped. Receives the item's [id].
  final ValueChanged<String>? onItemTapped;

  /// Background color. If null, uses system default (glass on iOS 26+).
  final Color? backgroundColor;

  /// Tint color for bar items.
  final Color? tintColor;

  /// Optional text style for the navigation bar title.
  ///
  /// Supported properties: [TextStyle.fontSize], [TextStyle.fontWeight],
  /// [TextStyle.fontFamily], [TextStyle.letterSpacing], and [TextStyle.color].
  final TextStyle? titleTextStyle;

  /// Height of the bar. Defaults to 44 (standard) or 96 (large title).
  final double? height;

  /// Brightness the native bar renders with.
  ///
  /// When null (the default) the bar follows the **device** appearance, like
  /// any other UIKit bar. If your app drives its own theme (for example a
  /// `ThemeMode` toggle) pass `Theme.of(context).brightness` so the title,
  /// bar-button glyphs and glass background resolve against the same
  /// brightness as the page behind them; changes are applied to the live
  /// view without recreating it.
  final Brightness? brightness;

  const LiquidGlassNavigationBar({
    super.key,
    required this.title,
    this.subtitle,
    this.largeTitle = false,
    this.leadingItems = const [],
    this.trailingItems = const [],
    this.onItemTapped,
    this.backgroundColor,
    this.tintColor,
    this.titleTextStyle,
    this.height,
    this.brightness,
  });

  @override
  State<LiquidGlassNavigationBar> createState() => _LiquidGlassNavigationBarState();
}

class _LiquidGlassNavigationBarState extends State<LiquidGlassNavigationBar>
    with LiquidGlassRouteSuppression, NativeGlassView, NativeGlassIcons {
  @override
  String get viewType => 'liquid-glass-navigation-bar-view';

  @override
  Iterable<NativeLiquidGlassIcon?> get icons =>
      [...widget.leadingItems, ...widget.trailingItems].map((item) => item.icon);

  @override
  Map<String, Object?> get creationOnlyParams => {'largeTitle': widget.largeTitle};

  @override
  NativeGlassProps get nativeProps => {
    'setTitle': {'title': widget.title, 'subtitle': widget.subtitle},
    'setStyle': {
      'tintColor': widget.tintColor?.toARGB32(),
      'backgroundColor': widget.backgroundColor?.toARGB32(),
      'titleStyle': textStylePayload(widget.titleTextStyle),
    },
    'setItems': {
      'leadingItems': [for (final item in widget.leadingItems) item.toMap(iconPayload(item.icon))],
      'trailingItems': [for (final item in widget.trailingItems) item.toMap(iconPayload(item.icon))],
    },
    'setBrightness': {'brightness': widget.brightness?.name},
  };

  @override
  void onNativeCall(MethodCall call) {
    if (call.method == 'itemTapped') widget.onItemTapped?.call(call.arguments as String);
  }

  @override
  Widget build(BuildContext context) {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return const SizedBox();
    return SizedBox(
      height: widget.height ?? (widget.largeTitle ? 96 : 44),
      child: buildNativeView(key: ValueKey(widget.largeTitle), gestureRecognizers: NativeGlassGestures.tap),
    );
  }
}
