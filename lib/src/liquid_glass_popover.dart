import 'package:flutter/widgets.dart';

import 'utils/liquid_glass_presenter.dart';
import 'utils/native_liquid_glass_utils.dart';

export 'utils/liquid_glass_presenter.dart' show LiquidGlassPresentation;

/// Shows a small native popover with a title and a message, for tips and short
/// explanations.
///
/// The content is drawn by UIKit. Flutter widgets cannot be placed inside a
/// native popover; use an [OverlayEntry] with a [LiquidGlassContainer] when you
/// need those.
///
/// Does nothing below iOS 26 and on other platforms.
abstract final class LiquidGlassPopover {
  /// Shows a popover pointing at [anchorRect], in global coordinates.
  ///
  /// The height follows the text unless [preferredHeight] is set. With
  /// [barrierDismissible] false, only [LiquidGlassPopoverHandle.dismiss] closes
  /// it.
  static LiquidGlassPopoverHandle show({
    required BuildContext context,
    required Rect anchorRect,
    String? title,
    String? message,
    @Deprecated('Never had an effect: a native popover cannot host Flutter widgets. Use title and message.')
    WidgetBuilder? builder,
    double preferredWidth = 320,
    double? preferredHeight,
    bool barrierDismissible = true,
  }) {
    assert(title != null || message != null, 'Provide a title or a message.');
    final handle = LiquidGlassPopoverHandle._();
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return handle..markUnavailable();

    LiquidGlassPresenter.present(handle, 'showPopover', {
      'title': title,
      'message': message,
      'anchorX': anchorRect.left,
      'anchorY': anchorRect.top,
      'anchorWidth': anchorRect.width,
      'anchorHeight': anchorRect.height,
      'preferredWidth': preferredWidth,
      'preferredHeight': preferredHeight,
      'barrierDismissible': barrierDismissible,
    });
    return handle;
  }
}

/// Handle to a popover shown with [LiquidGlassPopover.show].
class LiquidGlassPopoverHandle extends LiquidGlassPresentation {
  LiquidGlassPopoverHandle._();
}
