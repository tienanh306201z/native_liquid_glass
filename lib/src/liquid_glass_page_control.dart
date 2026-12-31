import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';

/// How [LiquidGlassPageControl] draws the capsule behind its dots.
enum LiquidGlassPageControlBackground {
  /// Shown only while the user interacts with the control.
  automatic,

  /// Always shown.
  prominent,

  /// Never shown.
  minimal,
}

/// A native `UIPageControl`: the row of dots below a pager.
///
/// Tapping a side goes one page in that direction; pressing and dragging scrubs
/// through the pages.
///
/// ```dart
/// LiquidGlassPageControl(
///   pageCount: 5,
///   currentPage: _page,
///   onPageChanged: (page) => _controller.animateToPage(page, duration: ..., curve: ...),
/// )
/// ```
///
/// Renders nothing below iOS 26 and on other platforms; branch on
/// [NativeLiquidGlassUtils.supportsLiquidGlass] to supply your own control.
class LiquidGlassPageControl extends StatefulWidget {
  /// Number of dots.
  final int pageCount;

  /// Index of the highlighted dot.
  final int currentPage;

  /// Called when the user picks another page.
  final ValueChanged<int>? onPageChanged;

  /// Color of the current page's dot.
  final Color? activeColor;

  /// Color of the other dots.
  final Color? inactiveColor;

  /// SF Symbol drawn instead of the dots.
  final String? indicatorSymbol;

  /// The capsule behind the dots.
  final LiquidGlassPageControlBackground background;

  /// Whether to hide the control when there is only one page.
  final bool hidesForSinglePage;

  /// Optional fixed width. When null, the control fills its parent.
  final double? width;

  /// Height of the control. Defaults to 44.
  final double height;

  const LiquidGlassPageControl({
    super.key,
    required this.pageCount,
    required this.currentPage,
    this.onPageChanged,
    this.activeColor,
    this.inactiveColor,
    this.indicatorSymbol,
    this.background = LiquidGlassPageControlBackground.automatic,
    this.hidesForSinglePage = false,
    this.width,
    this.height = 44,
  }) : assert(pageCount >= 0, 'pageCount must be >= 0.'),
       assert(
         currentPage >= 0 && (currentPage < pageCount || pageCount == 0),
         'currentPage must be within [0, pageCount).',
       );

  @override
  State<LiquidGlassPageControl> createState() => _LiquidGlassPageControlState();
}

class _LiquidGlassPageControlState extends State<LiquidGlassPageControl>
    with LiquidGlassRouteSuppression, NativeGlassView {
  @override
  String get viewType => 'liquid-glass-page-control-view';

  @override
  NativeGlassProps get nativeProps => {
    'setPages': _pages(widget.currentPage),
    'setStyle': {
      'activeColor': widget.activeColor?.toARGB32(),
      'inactiveColor': widget.inactiveColor?.toARGB32(),
      'indicatorSymbol': widget.indicatorSymbol,
      'backgroundStyle': widget.background.name,
      'hidesForSinglePage': widget.hidesForSinglePage,
      'enabled': widget.onPageChanged != null,
    },
  };

  Map<String, Object?> _pages(int current) => {'pageCount': widget.pageCount, 'currentPage': current};

  // No revert here: a pager that animates to the new page reports it back only
  // once it gets there.
  @override
  void onNativeCall(MethodCall call) {
    if (call.method != 'pageChanged') return;
    final page = call.arguments as int;
    recordNativeState('setPages', _pages(page));
    widget.onPageChanged?.call(page);
  }

  @override
  Widget build(BuildContext context) {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return const SizedBox();
    return SizedBox(
      width: widget.width,
      height: widget.height,
      child: buildNativeView(gestureRecognizers: NativeGlassGestures.tapAndHorizontalDrag),
    );
  }
}
