import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'shares/liquid_glass_icon.dart';
import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';
import 'utils/text_style_utils.dart';

/// Look of the button that opens a [LiquidGlassMenu].
enum LiquidGlassMenuStyle {
  /// A plain system button.
  plain,

  /// A glass button.
  glass,

  /// A glass button filled with the menu's color.
  prominentGlass,
}

/// A single menu item for [LiquidGlassMenu].
class LiquidGlassMenuItem {
  /// Unique identifier for this item.
  final String id;

  /// Display title.
  final String title;

  /// Optional second line below the title.
  final String? subtitle;

  /// Optional icon. Only SF Symbols are supported.
  final NativeLiquidGlassIcon? icon;

  /// Whether to show a checkmark, for menus that select an option.
  final bool isChecked;

  /// Whether this is a destructive action (shown in red).
  final bool isDestructive;

  /// Whether this item is disabled.
  final bool isDisabled;

  /// Nested submenu items.
  final List<LiquidGlassMenuItem>? children;

  /// Whether to show [children] directly in the menu, as a section between
  /// separators, instead of in a submenu.
  final bool isInline;

  const LiquidGlassMenuItem({
    required this.id,
    required this.title,
    this.subtitle,
    this.icon,
    this.isChecked = false,
    this.isDestructive = false,
    this.isDisabled = false,
    this.children,
    this.isInline = false,
  });

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'subtitle': subtitle,
      'sfSymbol': icon?.sfSymbolName,
      'isChecked': isChecked,
      'isDestructive': isDestructive,
      'isDisabled': isDisabled,
      'children': children?.map((c) => c.toMap()).toList(),
      'isInline': isInline,
    };
  }
}

/// A native iOS context menu using `UIButton` + `UIMenu`.
///
/// Renders an inline trigger button that shows a native `UIMenu` on tap or
/// long-press. The menu itself is always glass; the trigger is a plain system
/// button unless [style] says otherwise.
///
/// On non-iOS platforms this renders an empty [SizedBox]. There is no
/// Flutter fallback — use [PopupMenuButton] directly if you need one.
///
/// ## Known limitation — one trigger per screen
///
/// Multiple [LiquidGlassMenu] instances on the same screen (e.g. one per
/// row of a `ListView`) interfere with each other: the native menu
/// interaction competes with Flutter's gesture arena, so which trigger
/// responds becomes unreliable. Dart-side state cannot work around this
/// because the conflict sits below the widget tree. Use this widget for a
/// single trigger on a navigation bar or toolbar; for per-row menus in a
/// list, use [PopupMenuButton] or `CupertinoContextMenu`. See
/// https://github.com/tienanh306201z/native_liquid_glass/issues/11
class LiquidGlassMenu extends StatefulWidget {
  /// Menu items.
  final List<LiquidGlassMenuItem> items;

  /// Called when a menu item is selected. Receives the item's [id].
  final ValueChanged<String> onItemSelected;

  /// Button label text. If null, uses [icon] or a default icon.
  final String? label;

  /// Icon for the menu trigger button. Only SF Symbols are supported.
  final NativeLiquidGlassIcon? icon;

  /// Optional tint color.
  final Color? color;

  /// Optional icon size for the trigger button icon.
  final double? iconSize;

  /// Optional text style for the trigger button label.
  ///
  /// Supported properties: [TextStyle.fontSize], [TextStyle.fontWeight],
  /// [TextStyle.fontFamily], and [TextStyle.letterSpacing].
  final TextStyle? labelTextStyle;

  /// Look of the trigger button.
  final LiquidGlassMenuStyle style;

  /// What VoiceOver calls the trigger. Defaults to [label]; set it for icon-only
  /// triggers.
  final String? semanticLabel;

  /// Menu title shown above items on iOS.
  final String? menuTitle;

  /// Height of the trigger button. Defaults to 44.
  final double height;

  /// Named constructor for icon-only menu triggers.
  const LiquidGlassMenu.icon({
    super.key,
    required this.items,
    required this.onItemSelected,
    required NativeLiquidGlassIcon this.icon,
    this.color,
    this.iconSize,
    this.style = LiquidGlassMenuStyle.plain,
    this.semanticLabel,
    this.menuTitle,
    this.height = 44,
  }) : label = null,
       labelTextStyle = null;

  const LiquidGlassMenu({
    super.key,
    required this.items,
    required this.onItemSelected,
    this.label,
    this.icon,
    this.color,
    this.iconSize,
    this.labelTextStyle,
    this.style = LiquidGlassMenuStyle.plain,
    this.semanticLabel,
    this.menuTitle,
    this.height = 44,
  });

  @override
  State<LiquidGlassMenu> createState() => _LiquidGlassMenuState();
}

class _LiquidGlassMenuState extends State<LiquidGlassMenu> with LiquidGlassRouteSuppression, NativeGlassView {
  /// Width reported by the native button, for triggers with a label.
  double? _nativeWidth;

  @override
  String get viewType => 'liquid-glass-menu-view';

  @override
  NativeGlassProps get nativeProps => {
    'updateMenu': {
      'items': [for (final item in widget.items) item.toMap()],
      'label': widget.label,
      'sfSymbol': widget.icon?.sfSymbolName,
      'color': widget.color?.toARGB32(),
      'iconSize': widget.iconSize,
      'labelStyle': textStylePayload(widget.labelTextStyle),
      'style': widget.style.name,
      'semanticLabel': widget.semanticLabel,
      'menuTitle': widget.menuTitle,
    },
  };

  @override
  void onNativeViewCreated(MethodChannel channel) => _measure();

  @override
  void didUpdateWidget(covariant LiquidGlassMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.label != oldWidget.label ||
        widget.labelTextStyle != oldWidget.labelTextStyle ||
        widget.icon != oldWidget.icon ||
        widget.iconSize != oldWidget.iconSize ||
        widget.style != oldWidget.style) {
      _measure();
    }
  }

  Future<void> _measure() async {
    if (widget.label == null) return;
    final size = await nativeChannel.call<Map<Object?, Object?>>('getIntrinsicSize');
    final width = (size?['width'] as num?)?.toDouble();
    if (!mounted || width == null || width <= 0 || width == _nativeWidth) return;
    setState(() => _nativeWidth = width);
  }

  @override
  void onNativeCall(MethodCall call) {
    if (call.method == 'itemSelected') widget.onItemSelected(call.arguments as String);
  }

  @override
  Widget build(BuildContext context) {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return const SizedBox();
    return SizedBox(
      width: widget.label == null ? widget.height : _nativeWidth ?? _estimateWidth(),
      height: widget.height,
      child: buildNativeView(gestureRecognizers: NativeGlassGestures.tap),
    );
  }

  /// Used until the native button reports its real width.
  double _estimateWidth() {
    final textWidth = widget.label!.length * (widget.labelTextStyle?.fontSize ?? 16) * 0.55;
    final iconWidth = widget.icon != null ? (widget.iconSize ?? 20) + 8 : 0;
    return textWidth + iconWidth + 32;
  }
}
