// The tab bar mirrors the app's Material theme brightness (`Theme.of`), which
// has no widgets-layer equivalent. Flutter 3.47 deprecated this import in
// favour of `package:material_ui`, but that package requires Flutter >= 3.47
// and this plugin still supports >= 3.41. Keep the single import until the
// minimum Flutter version is raised.
// TODO: migrate to package:material_ui once the minimum Flutter is >= 3.47.
// ignore: deprecated_member_use
import 'package:flutter/material.dart' show Theme;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'shares/liquid_glass_icon.dart';
import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_icons.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';
import 'utils/text_style_utils.dart';

/// Extra height added above the native platform view frame so the iOS liquid
/// glass visual effects (blur / glow) are not clipped when Flutter composites
/// the view with overlays such as bottom sheets or dialogs.
const double _kGlassEffectOverflow = 20.0;

/// Item positioning behavior for iOS native `UITabBar`.
enum LiquidGlassTabBarItemPositioning {
  /// iOS chooses the most appropriate positioning automatically.
  automatic,

  /// Items expand to fill available horizontal space.
  fill,

  /// Items are centered as a group.
  centered,
}

/// A single tab item configuration used by [LiquidGlassTabBar].
class LiquidGlassTabItem {
  /// Visible tab label.
  final String label;

  /// Icon for the tab item.
  ///
  /// On iOS, SF Symbols are rendered natively. [IconData] and asset icons are
  /// rasterized to PNG and sent to the native platform view.
  final NativeLiquidGlassIcon icon;

  /// Optional icon for the selected state.
  ///
  /// When null, [icon] is reused for both states.
  final NativeLiquidGlassIcon? selectedIcon;

  /// Optional iOS badge value shown on the native tab bar item.
  ///
  /// When non-null and non-empty, a badge with text is displayed on the tab.
  /// For a dot badge without text, leave this null and set [iosShowBadge] to true.
  final String? iosBadgeValue;

  /// Whether to show a dot badge indicator on the tab.
  ///
  /// When true without [iosBadgeValue], shows a small dot badge (notification
  /// indicator). When [iosBadgeValue] is set, this defaults to true automatically.
  final bool iosShowBadge;

  /// Badge background color. Defaults to red when null.
  /// On iOS the badge appearance is bar-global, so if multiple items set this
  /// the first declared item's color is applied to all badges.
  final Color? iosBadgeColor;

  /// Badge text color when [iosBadgeValue] is set. Defaults to white when null.
  /// As with [iosBadgeColor], this is bar-global on iOS (first declared item
  /// with a value wins).
  final Color? iosBadgeTextColor;

  /// Optional icon size override for this tab item on iOS.
  ///
  /// When provided, this value takes precedence over
  /// [LiquidGlassTabBar.iconSize] for this item.
  final double? iconSize;

  /// Optional selected-state color override for this tab item on iOS.
  ///
  /// When provided, this value takes precedence over
  /// [LiquidGlassTabBar.selectedItemColor] for this item.
  final Color? selectedItemColor;

  const LiquidGlassTabItem({
    required this.label,
    required this.icon,
    this.selectedIcon,
    this.iosBadgeValue,
    this.iosShowBadge = false,
    this.iosBadgeColor,
    this.iosBadgeTextColor,
    this.iconSize,
    this.selectedItemColor,
  }) : assert(iconSize == null || iconSize > 0, 'iconSize must be > 0 when provided.');

  Map<String, Object?> get _badge => {'badgeValue': iosBadgeValue, 'showBadge': iosShowBadge || iosBadgeValue != null};
}

/// A strip of glass above the tab bar, like the mini player in Music.
///
/// See [LiquidGlassTabBar.accessory].
class LiquidGlassTabAccessory {
  /// First line of text.
  final String title;

  /// Optional second line of text.
  final String? subtitle;

  /// Optional icon in front of the text.
  final NativeLiquidGlassIcon? icon;

  /// Buttons at the trailing end.
  final List<LiquidGlassTabAccessoryAction> actions;

  /// Called when the accessory is tapped outside of its [actions].
  final VoidCallback? onTap;

  const LiquidGlassTabAccessory({required this.title, this.subtitle, this.icon, this.actions = const [], this.onTap});
}

/// A button in a [LiquidGlassTabAccessory].
class LiquidGlassTabAccessoryAction {
  /// Icon of the button.
  final NativeLiquidGlassIcon icon;

  /// What VoiceOver calls the button.
  final String semanticLabel;

  /// Called when the button is tapped.
  final VoidCallback onPressed;

  const LiquidGlassTabAccessoryAction({required this.icon, required this.semanticLabel, required this.onPressed});
}

/// The system tab bar, hosted in a native `UITabBarController`.
///
/// Renders nothing below iOS 26 and on other platforms; branch on
/// [NativeLiquidGlassUtils.supportsLiquidGlass] to supply your own bar.
class LiquidGlassTabBar extends StatefulWidget {
  /// Tab items to render.
  final List<LiquidGlassTabItem> items;

  /// Optional action button shown as a separate native pill on iOS.
  ///
  /// When provided, this button is rendered to the trailing side of the
  /// native tab bar and does not affect [currentIndex] selection.
  final LiquidGlassTabItem? iosActionButton;

  /// Current selected tab index.
  final int currentIndex;

  /// Callback for user-driven tab selection.
  ///
  /// Fires only when the user taps a tab (including re-tapping the selected
  /// one). It does **not** fire for the initial [currentIndex] when the
  /// native view is created, nor when [currentIndex] is changed
  /// programmatically — those selections originate in Flutter and are not
  /// echoed back.
  final ValueChanged<int> onTabSelected;

  /// Callback fired when [iosActionButton] is tapped.
  final VoidCallback? onActionButtonPressed;

  /// Optional strip of glass above the bar.
  ///
  /// It adds [accessoryHeight] to the height of this widget.
  final LiquidGlassTabAccessory? accessory;

  /// Extra height reserved for [accessory].
  static const double accessoryHeight = 60;

  /// Optional fixed width. If null, uses parent max width.
  final double? width;

  /// Bar height.
  final double height;

  /// Whether tab labels should be displayed under icons.
  final bool showLabels;

  /// Optional icon size for native tab items.
  ///
  /// Applies to SF Symbols and image-based icons on iOS.
  final double? iconSize;

  /// Optional label typography for native tab titles.
  ///
  /// Supported properties on iOS are [TextStyle.fontSize],
  /// [TextStyle.fontWeight], [TextStyle.fontFamily], and
  /// [TextStyle.letterSpacing].
  final TextStyle? labelTextStyle;

  /// Color used for selected tab item.
  ///
  /// When null, iOS uses system default tint.
  final Color? selectedItemColor;

  /// iOS native tab bar item positioning mode.
  final LiquidGlassTabBarItemPositioning iosItemPositioning;

  /// Optional iOS native item spacing.
  final double? iosItemSpacing;

  /// Optional iOS native item width.
  final double? iosItemWidth;

  const LiquidGlassTabBar({
    super.key,
    required this.items,
    this.iosActionButton,
    required this.currentIndex,
    required this.onTabSelected,
    this.onActionButtonPressed,
    this.accessory,
    this.width,
    this.height = 72,
    this.showLabels = true,
    this.iconSize,
    this.labelTextStyle,
    this.selectedItemColor,
    this.iosItemPositioning = LiquidGlassTabBarItemPositioning.automatic,
    this.iosItemSpacing,
    this.iosItemWidth,
  }) : assert(items.length >= 2, 'LiquidGlassTabBar requires at least 2 tab items.'),
       assert(currentIndex >= 0, 'currentIndex must be >= 0.'),
       assert(currentIndex < items.length, 'currentIndex must be within the range of items.'),
       assert(height >= 56, 'height should be >= 56 for comfortable tap targets.'),
       assert(iconSize == null || iconSize > 0, 'iconSize must be > 0 when provided.'),
       assert(iosItemSpacing == null || iosItemSpacing >= 0, 'iosItemSpacing must be >= 0 when provided.'),
       assert(iosItemWidth == null || iosItemWidth > 0, 'iosItemWidth must be > 0 when provided.');

  @override
  State<LiquidGlassTabBar> createState() => _LiquidGlassTabBarState();
}

class _LiquidGlassTabBarState extends State<LiquidGlassTabBar>
    with LiquidGlassRouteSuppression, NativeGlassView, NativeGlassIcons {
  @override
  String get viewType => 'liquid-glass-tab-bar-view';

  List<LiquidGlassTabItem> get _allItems => [...widget.items, ?widget.iosActionButton];

  @override
  Iterable<NativeLiquidGlassIcon?> get icons => [
    for (final item in _allItems) ...[item.icon, item.selectedIcon],
    widget.accessory?.icon,
    ...?widget.accessory?.actions.map((action) => action.icon),
  ];

  /// Everything baked into the native bar when it is built. A change here
  /// replaces the native view; [nativeProps] are updated in place.
  @override
  Map<String, Object?> get creationOnlyParams => {
    'glassOverflow': _kGlassEffectOverflow,
    'showLabels': widget.showLabels,
    'itemPositioning': widget.iosItemPositioning.name,
    'itemSpacing': widget.iosItemSpacing,
    'itemWidth': widget.iosItemWidth,
    'iconSize': widget.iconSize,
    'labelStyle': textStylePayload(widget.labelTextStyle),
    'selectedItemColor': widget.selectedItemColor?.toARGB32(),
    'tabs': [for (final item in widget.items) _itemParams(item)],
    if (widget.iosActionButton case final action?) 'actionButton': _itemParams(action),
  };

  @override
  NativeGlassProps get nativeProps => {
    'setSelectedIndex': {'index': widget.currentIndex},
    'updateBadges': {
      'badges': [for (final item in _allItems) item._badge],
    },
    'setBrightness': {'brightness': _brightness?.name},
    'setAccessory': {'accessory': _accessoryParams},
  };

  Map<String, Object?> _itemParams(LiquidGlassTabItem item) {
    final icon = iconPayload(item.icon);
    final selectedIcon = iconPayload(item.selectedIcon);
    return {
      'label': item.label,
      'sfSymbolName': item.icon.sfSymbolName,
      'iconDataPng': icon?.iconDataPng,
      'assetIconPng': icon?.assetIconPng,
      'selectedSfSymbolName': item.selectedIcon?.sfSymbolName,
      'selectedIconDataPng': selectedIcon?.iconDataPng,
      'selectedAssetIconPng': selectedIcon?.assetIconPng,
      'iconSize': item.iconSize,
      'badgeColor': item.iosBadgeColor?.toARGB32(),
      'badgeTextColor': item.iosBadgeTextColor?.toARGB32(),
      'selectedItemColor': item.selectedItemColor?.toARGB32(),
    };
  }

  Map<String, Object?>? get _accessoryParams {
    final accessory = widget.accessory;
    if (accessory == null) return null;
    return {
      'title': accessory.title,
      'subtitle': accessory.subtitle,
      ...?accessory.icon?.toNativeMap(iconPayload(accessory.icon)),
      'actions': [
        for (final (index, action) in accessory.actions.indexed)
          {'id': '$index', 'label': action.semanticLabel, ...action.icon.toNativeMap(iconPayload(action.icon))},
      ],
    };
  }

  Brightness? _brightness;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The bar follows the app's theme, not the device's appearance.
    _brightness = Theme.of(context).brightness;
    syncNativeProps();
  }

  @override
  void onNativeCall(MethodCall call) {
    switch (call.method) {
      case 'onTabSelected':
        final index = call.arguments as int;
        recordNativeState('setSelectedIndex', {'index': index});
        widget.onTabSelected(index);
        revertIfRejected();
      case 'onActionButtonPressed':
        widget.onActionButtonPressed?.call();
      case 'onAccessoryPressed':
        final accessory = widget.accessory;
        final action = int.tryParse(call.arguments as String? ?? '');
        if (action == null) {
          accessory?.onTap?.call();
        } else if (accessory != null && action < accessory.actions.length) {
          accessory.actions[action].onPressed();
        }
    }
  }

  /// The creation-only params of the current native view, and a key that changes
  /// whenever they do.
  Map<String, Object?>? _structure;
  Key _viewKey = UniqueKey();

  @override
  Widget build(BuildContext context) {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return const SizedBox();
    final height =
        widget.height + _kGlassEffectOverflow + (widget.accessory == null ? 0 : LiquidGlassTabBar.accessoryHeight);
    // Building the bar twice, first without its icons, would flash.
    if (_structure == null && !iconsReady) return SizedBox(width: widget.width, height: height);

    final structure = creationOnlyParams;
    if (iconsReady && !nativeValueEquals(structure, _structure)) {
      _structure = structure;
      _viewKey = UniqueKey();
    }
    return SizedBox(
      width: widget.width,
      height: height,
      child: buildNativeView(key: _viewKey, gestureRecognizers: NativeGlassGestures.tap),
    );
  }
}
