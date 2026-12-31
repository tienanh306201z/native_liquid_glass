import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'shares/liquid_glass_border.dart';
import 'shares/liquid_glass_icon.dart';
import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_icons.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';
import 'utils/text_style_utils.dart';

/// A toolbar item.
class LiquidGlassToolbarItem {
  /// Unique identifier.
  final String id;

  /// Icon for this item.
  final NativeLiquidGlassIcon? icon;

  /// Text label.
  final String? label;

  /// Whether this item is enabled.
  final bool enabled;

  /// Optional icon size for this item on iOS.
  final double? iconSize;

  /// Optional per-item tint color.
  ///
  /// When provided, colors this item's icon or text directly via
  /// `foregroundStyle` on iOS 26+. When null, the item inherits the
  /// ambient foreground color from the host.
  final Color? tintColor;

  const LiquidGlassToolbarItem({
    required this.id,
    this.icon,
    this.label,
    this.enabled = true,
    this.iconSize,
    this.tintColor,
  });

  Map<String, Object?> toMap([NativeLiquidGlassIconPayload? payload]) {
    return <String, Object?>{
      'id': id,
      'sfSymbol': icon?.sfSymbolName,
      if (payload?.iconDataPng != null) 'iconDataPng': payload!.iconDataPng,
      if (payload?.assetIconPng != null) 'assetIconPng': payload!.assetIconPng,
      'label': label,
      'enabled': enabled,
      if (iconSize != null) 'iconSize': iconSize,
      if (tintColor != null) 'tintColor': tintColor!.toARGB32(),
    };
  }
}

/// A special item that splits the toolbar into separate glass capsules,
/// with either a flexible or a fixed gap between them.
///
/// Both kinds of spacer **split** the items list: every run of items
/// between spacers becomes its own independent Liquid Glass pill, just
/// like Apple's iOS 26 split-toolbar pattern in Mail / Safari.
///
/// * `flexible: true` (default) — the gap between capsules expands to
///   distribute leftover horizontal space. Best inside a fill-parent
///   toolbar (the auto-promote rule on [LiquidGlassToolbar.width]
///   handles this when `width` is null).
/// * `flexible: false, width: X` — the gap between capsules is exactly
///   `X` points. Useful for a tight, predictable separation between
///   pills regardless of available width.
class LiquidGlassToolbarSpacer extends LiquidGlassToolbarItem {
  /// If true, the gap between the surrounding capsules expands to fill
  /// leftover horizontal space (`Spacer()`). If false, the gap is fixed
  /// at [width] points.
  final bool flexible;

  /// Width for fixed spacers. Defaults to 16 on iOS.
  final double? width;

  const LiquidGlassToolbarSpacer({this.flexible = true, this.width})
    : super(id: flexible ? '__flexible_space__' : '__fixed_space__');

  @override
  Map<String, Object?> toMap([NativeLiquidGlassIconPayload? payload]) {
    return <String, Object?>{
      'id': id,
      'spacer': true,
      'flexible': flexible,
      if (!flexible && width != null) 'width': width,
    };
  }
}

/// SF Symbol weight for toolbar icons.
enum LiquidGlassToolbarIconWeight { ultraLight, thin, light, regular, medium, semibold, bold, heavy, black }

/// A bar of glass capsules with buttons in them.
///
/// Renders nothing below iOS 26 and on other platforms; branch on
/// [NativeLiquidGlassUtils.supportsLiquidGlass] to supply your own bar.
class LiquidGlassToolbar extends StatefulWidget {
  /// Toolbar items.
  final List<LiquidGlassToolbarItem> items;

  /// Called when an item is tapped. Receives the item's [id].
  final ValueChanged<String>? onItemTapped;

  /// Height of the toolbar's glass bar. Defaults to 44.
  final double height;

  /// Optional explicit width for the toolbar.
  ///
  /// * `null` (the default):
  ///   * If [items] contains a flexible `LiquidGlassToolbarSpacer` →
  ///     the toolbar **fills its parent's width** so the spacer can
  ///     actually distribute the capsule groups (the iOS 26 split-
  ///     toolbar pattern). Without this auto-detection a flex spacer
  ///     would silently collapse to 0 and leave the capsules stuck
  ///     together at one edge — almost never what callers want.
  ///   * Otherwise → the toolbar **wraps its content**: width is
  ///     estimated from the items' natural sizes (icon point size,
  ///     text measurement via `TextPainter`, fixed spacer widths, plus
  ///     the per-capsule horizontal `padding`). The widget centers
  ///     itself horizontally in the parent's allocated slot.
  /// * A finite value — the toolbar takes exactly that width; any
  ///   flexible spacers expand into the leftover room.
  /// * `double.infinity` — the toolbar fills its parent's width
  ///   (forces fill-parent even without a flex spacer).
  final double? width;

  /// Default SF Symbol weight for all toolbar items.
  ///
  /// Individual items can override icon weight via [LiquidGlassToolbarItem.iconSize].
  /// Defaults to [LiquidGlassToolbarIconWeight.regular].
  final LiquidGlassToolbarIconWeight iconWeight;

  /// Optional text style for text-only toolbar items.
  ///
  /// Supported properties: [TextStyle.fontSize], [TextStyle.fontWeight],
  /// [TextStyle.fontFamily], and [TextStyle.letterSpacing].
  final TextStyle? labelTextStyle;

  /// Horizontal gap between adjacent items, in points. Defaults to 8.
  ///
  /// Implemented as `itemSpacing / 2` of horizontal padding per item, so:
  /// * `0` — items touch each other (capsule wraps tightly).
  /// * `8` (default) — 8pt gap between items, 4pt inset from each end of
  ///   the capsule.
  /// * `16` — 16pt gap, 8pt inset.
  ///
  /// Must be `>= 0`.
  final double itemSpacing;

  /// Optional stroked border drawn on top of each glass capsule,
  /// following the capsule shape. Applies to every pill in a split
  /// toolbar identically.
  final LiquidGlassBorder? border;

  /// Padding applied **inside each glass capsule**, between the items and
  /// the capsule edge. Defaults to no padding.
  ///
  /// Because the padding lives inside the capsule's shape, it grows the
  /// capsule visually (the pill wraps wider / taller around the items)
  /// rather than pushing it away from the widget's outer edges — i.e.
  /// `padding` is CSS-style padding of the capsule container, not an
  /// outer margin. The toolbar widget still wraps tightly around the
  /// capsule(s) in wrap-content mode.
  ///
  /// Horizontal padding is the most common use (breathing room inside
  /// the pill). Vertical padding shrinks the item content area but the
  /// capsule itself still fills `height`, so items are centered within
  /// the remaining space.
  ///
  /// Pass an `EdgeInsetsDirectional` (or wrap in a `Directionality`) for
  /// RTL-aware insets.
  final EdgeInsetsGeometry padding;

  const LiquidGlassToolbar({
    super.key,
    required this.items,
    this.onItemTapped,
    this.height = 44,
    this.width,
    this.iconWeight = LiquidGlassToolbarIconWeight.regular,
    this.labelTextStyle,
    this.itemSpacing = 8,
    this.padding = EdgeInsets.zero,
    this.border,
  }) : assert(itemSpacing >= 0, 'itemSpacing must be >= 0.');

  @override
  State<LiquidGlassToolbar> createState() => _LiquidGlassToolbarState();
}

class _LiquidGlassToolbarState extends State<LiquidGlassToolbar>
    with LiquidGlassRouteSuppression, NativeGlassView, NativeGlassIcons {
  int? _estimateCacheKey;
  double? _cachedEstimate;

  @override
  String get viewType => 'liquid-glass-toolbar-view';

  @override
  Iterable<NativeLiquidGlassIcon?> get icons => widget.items.map((item) => item.icon);

  @override
  NativeGlassProps get nativeProps {
    final padding = widget.padding.resolve(Directionality.maybeOf(context) ?? TextDirection.ltr);
    return {
      'updateToolbar': {
        'items': [for (final item in widget.items) item.toMap(iconPayload(item.icon))],
        'iconWeight': widget.iconWeight.name,
        'labelStyle': textStylePayload(widget.labelTextStyle),
        'itemSpacing': widget.itemSpacing,
        'paddingTop': padding.top,
        'paddingBottom': padding.bottom,
        'paddingLeft': padding.left,
        'paddingRight': padding.right,
        ...?widget.border?.toMap(),
      },
    };
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // The padding depends on the ambient text direction.
    syncNativeProps();
  }

  @override
  void onNativeCall(MethodCall call) {
    if (call.method == 'itemTapped') widget.onItemTapped?.call(call.arguments as String);
  }

  /// Estimates the toolbar's intrinsic width in wrap-content mode.
  ///
  /// Sums per-item natural widths (icon size, `TextPainter`-measured
  /// label widths) plus `itemSpacing` per item (mirroring
  /// `.padding(.horizontal, itemSpacing / 2)` on each item button),
  /// plus `padding.horizontal` per capsule *group* (since the padding
  /// is applied inside each group's glass capsule), plus the width of
  /// each fixed spacer between groups. Flexible spacers contribute `0`
  /// here — there's no leftover room to distribute when the toolbar
  /// hugs its content (and `width: null` + flex spacer auto-promotes
  /// to fill-parent anyway, so the estimator isn't used in that case).
  double _estimateToolbarWidth(EdgeInsets resolvedPadding) {
    final cacheKey = Object.hashAll([
      textStyleSignature(widget.labelTextStyle),
      widget.itemSpacing,
      resolvedPadding.horizontal,
      for (final item in widget.items)
        if (item is LiquidGlassToolbarSpacer)
          Object.hash('spacer', item.flexible, item.width)
        else
          Object.hash(item.id, item.label, item.icon != null, item.iconSize),
    ]);
    final cached = _cachedEstimate;
    if (_estimateCacheKey == cacheKey && cached != null) {
      return cached;
    }

    double total = 0;

    final labelFontSize = widget.labelTextStyle?.fontSize ?? 17;
    final labelFontWeight = widget.labelTextStyle?.fontWeight ?? FontWeight.w400;

    bool groupOpen = false;
    int groupCount = 0;

    void closeGroup() {
      if (groupOpen) {
        groupCount++;
        groupOpen = false;
      }
    }

    for (final item in widget.items) {
      if (item is LiquidGlassToolbarSpacer) {
        // Both flexible and fixed spacers close the current capsule
        // group (each runs as its own glass pill).
        closeGroup();
        if (item.flexible) {
          // Flex spacers contribute 0 in wrap-content (caller can't
          // really get split-toolbar in wrap-content; the auto-promote
          // path takes over for that case).
          continue;
        }
        total += item.width ?? 16;
        continue;
      }

      // Button item: SwiftUI renders `itemContent`.padding(.horizontal,
      // itemSpacing / 2), so each item contributes `content + itemSpacing`.
      double contentWidth = 0;
      final iconSize = item.iconSize ?? (item.icon?.isSfSymbol ?? true ? 20 : 24);
      final hasIcon = item.icon != null;
      final hasLabel = (item.label?.isNotEmpty ?? false);
      if (hasIcon) contentWidth += iconSize;
      // With an icon the label is only read by VoiceOver.
      if (hasLabel && !hasIcon) {
        final painter = TextPainter(
          text: TextSpan(
            text: item.label,
            style: TextStyle(fontSize: labelFontSize, fontWeight: labelFontWeight),
          ),
          maxLines: 1,
          textDirection: TextDirection.ltr,
        )..layout();
        contentWidth += painter.width;
        painter.dispose();
      }
      total += contentWidth + widget.itemSpacing;
      groupOpen = true;
    }

    closeGroup();

    // Each capsule group adds its own horizontal padding inside its
    // glass shape.
    total += groupCount * resolvedPadding.horizontal;

    final result = total.ceilToDouble();
    _estimateCacheKey = cacheKey;
    _cachedEstimate = result;
    return result;
  }

  /// Whether the items list contains a flexible `LiquidGlassToolbarSpacer`.
  ///
  /// When true and `widget.width` is null we promote the toolbar to
  /// fill-parent mode so the flex spacer has room to distribute the
  /// capsule groups (the iOS 26 split-toolbar pattern). Wrap-content
  /// would silently collapse the spacer to 0 and leave the capsules
  /// stuck together at one edge, which is rarely what a caller using a
  /// flex spacer actually wants.
  bool get _hasFlexibleSpacer => widget.items.any((item) => item is LiquidGlassToolbarSpacer && item.flexible);

  @override
  Widget build(BuildContext context) {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return const SizedBox();
    final view = buildNativeView(gestureRecognizers: NativeGlassGestures.tap);
    if (widget.width != null || _hasFlexibleSpacer) {
      return SizedBox(width: widget.width ?? double.infinity, height: widget.height, child: view);
    }
    // Hug the items, centered like the system's floating toolbars, even inside a
    // parent that stretches its children.
    final padding = widget.padding.resolve(Directionality.maybeOf(context) ?? TextDirection.ltr);
    return UnconstrainedBox(
      constrainedAxis: Axis.vertical,
      child: SizedBox(width: _estimateToolbarWidth(padding), height: widget.height, child: view),
    );
  }
}
