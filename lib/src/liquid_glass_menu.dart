import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';

import 'shares/liquid_glass_icon.dart';
import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_liquid_glass_utils.dart';
import 'utils/text_style_utils.dart';

/// Tap gesture claim for the native menu's `UiKitView`.
///
/// Declaring the recognizer up-front prevents Flutter's default lazy
/// forwarding from swallowing or delaying the trigger gesture.
///
/// A `LongPressGestureRecognizer` used to be declared here too, but the
/// native side sets `showsMenuAsPrimaryAction = true`, so UIKit already
/// runs its own interaction to open the menu on press-and-hold. Claiming
/// long-press on the Flutter side as well put two owners on one gesture:
/// when UIKit presents the menu it takes over touch delivery in its own
/// window, so the Flutter recognizer could stop receiving touch-up or
/// cancel and leave an unresolved entry in the gesture arena — which is
/// the suspected cause of multiple triggers interfering with each other.
/// Matches every other platform view in this package, which all declare
/// tap only.
final Set<Factory<OneSequenceGestureRecognizer>> _menuGestureRecognizers = <Factory<OneSequenceGestureRecognizer>>{
  Factory<TapGestureRecognizer>(() => TapGestureRecognizer()),
};

/// A single menu item for [LiquidGlassMenu].
class LiquidGlassMenuItem {
  /// Unique identifier for this item.
  final String id;

  /// Display title.
  final String title;

  /// Optional icon.
  final NativeLiquidGlassIcon? icon;

  /// Whether this is a destructive action (shown in red).
  final bool isDestructive;

  /// Whether this item is disabled.
  final bool isDisabled;

  /// Nested submenu items.
  final List<LiquidGlassMenuItem>? children;

  const LiquidGlassMenuItem({
    required this.id,
    required this.title,
    this.icon,
    this.isDestructive = false,
    this.isDisabled = false,
    this.children,
  });

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'sfSymbol': icon?.sfSymbolName,
      'isDestructive': isDestructive,
      'isDisabled': isDisabled,
      'children': children?.map((c) => c.toMap()).toList(),
    };
  }
}

/// A native iOS context menu using `UIButton` + `UIMenu`.
///
/// Renders an inline trigger button that shows a native `UIMenu` on tap or
/// long-press. The trigger itself is a plain system `UIButton` — it applies
/// no glass material; the Liquid Glass appearance you see on iOS 26+ belongs
/// to the system menu popup, which UIKit renders in its own window.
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

  /// Button label text. If null, uses [sfSymbol] or a default icon.
  final String? label;

  /// Icon for the menu trigger button.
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
    this.menuTitle,
    this.height = 44,
  });

  @override
  State<LiquidGlassMenu> createState() => _LiquidGlassMenuState();
}

class _LiquidGlassMenuState extends State<LiquidGlassMenu> with LiquidGlassRouteSuppression {
  MethodChannel? _nativeChannel;
  @override
  MethodChannel? get suppressionChannel => _nativeChannel;
  int? _lastItemsHash;
  int? _lastColor;
  double? _nativeWidth;
  Map<String, Object?>? _cachedCreationParams;
  int? _creationParamsCacheKey;

  @override
  void didUpdateWidget(covariant LiquidGlassMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncPropsToNativeIfNeeded();
  }

  Future<void> _syncPropsToNativeIfNeeded() async {
    final ch = _nativeChannel;
    if (ch == null) return;

    final itemsHash = Object.hashAll(widget.items.map(_itemSignature));
    final color = widget.color?.toARGB32();
    if (_lastItemsHash != itemsHash || _lastColor != color) {
      await ch.invokeMethod('updateMenu', _buildCreationParams());
      _lastItemsHash = itemsHash;
      _lastColor = color;
    }
  }

  Future<void> _handleNativeMethodCall(MethodCall call) async {
    if (!mounted) return;
    if (call.method == 'itemSelected') {
      final id = call.arguments as String?;
      if (id == null) return;
      widget.onItemSelected(id);
    }
  }

  void _onPlatformViewCreated(int viewId) {
    _nativeChannel?.setMethodCallHandler(null);
    final channel = MethodChannel('liquid-glass-menu-view/$viewId');
    channel.setMethodCallHandler(_handleNativeMethodCall);
    _nativeChannel = channel;
    _lastItemsHash = Object.hashAll(widget.items.map(_itemSignature));
    _lastColor = widget.color?.toARGB32();
    _requestIntrinsicSize();
    syncGlassRouteVisibility();
  }

  Future<void> _requestIntrinsicSize() async {
    final ch = _nativeChannel;
    if (ch == null) return;
    try {
      final result = await ch.invokeMethod<Map>('getIntrinsicSize');
      if (result != null && mounted) {
        final w = (result['width'] as num?)?.toDouble();
        if (w != null && w > 0 && w != _nativeWidth) {
          setState(() => _nativeWidth = w + 16);
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _nativeChannel?.setMethodCallHandler(null);
    super.dispose();
  }

  int _itemSignature(LiquidGlassMenuItem item) {
    final children = item.children;
    return Object.hash(
      item.id,
      item.title,
      item.icon?.sfSymbolName,
      item.isDestructive,
      item.isDisabled,
      children == null ? 0 : Object.hashAll(children.map(_itemSignature)),
    );
  }

  int _computeCreationParamsHash() {
    return Object.hashAll([
      Object.hashAll(widget.items.map(_itemSignature)),
      widget.label,
      widget.icon?.sfSymbolName,
      widget.color?.toARGB32(),
      widget.iconSize,
      textStyleSignature(widget.labelTextStyle),
      widget.menuTitle,
    ]);
  }

  Map<String, Object?> _creationParamsCached() {
    final key = _computeCreationParamsHash();
    final cached = _cachedCreationParams;
    if (_creationParamsCacheKey == key && cached != null) {
      return cached;
    }
    final params = _buildCreationParams();
    _creationParamsCacheKey = key;
    _cachedCreationParams = params;
    return params;
  }

  Map<String, Object?> _buildCreationParams() {
    return <String, Object?>{
      'items': widget.items.map((i) => i.toMap()).toList(),
      'label': widget.label,
      'sfSymbol': widget.icon?.sfSymbolName,
      'color': widget.color?.toARGB32(),
      'iconSize': widget.iconSize,
      'labelStyle': textStylePayload(widget.labelTextStyle),
      'menuTitle': widget.menuTitle,
    };
  }

  @override
  Widget build(BuildContext context) {
    if (NativeLiquidGlassUtils.supportsLiquidGlass) {
      final isIconOnly = widget.label == null;
      final width = isIconOnly ? widget.height : (_nativeWidth ?? _estimateWidth());
      return SizedBox(
        width: width,
        height: widget.height,
        child: UiKitView(
          viewType: 'liquid-glass-menu-view',
          creationParams: _creationParamsCached(),
          creationParamsCodec: const StandardMessageCodec(),
          onPlatformViewCreated: _onPlatformViewCreated,
          gestureRecognizers: _menuGestureRecognizers,
        ),
      );
    }

    return const SizedBox();
  }

  double _estimateWidth() {
    final label = widget.label ?? '';
    final fontSize = widget.labelTextStyle?.fontSize ?? 16.0;
    final textWidth = label.length * fontSize * 0.55;
    final iconWidth = widget.icon != null ? (widget.iconSize ?? 20) + 8 : 0;
    return textWidth + iconWidth + 32;
  }
}
