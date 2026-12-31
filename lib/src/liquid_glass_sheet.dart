import 'package:flutter/widgets.dart';

import 'utils/liquid_glass_presenter.dart';
import 'utils/native_liquid_glass_utils.dart';

/// Detent sizes for [LiquidGlassSheet].
enum LiquidGlassSheetDetent {
  /// Half height.
  medium,

  /// Full height.
  large,

  /// As tall as the title and message need.
  fit,
}

/// Shows a native sheet with a title and a message.
///
/// The content is drawn by UIKit. Flutter widgets cannot be placed inside a
/// native sheet; use `showModalBottomSheet` when you need those.
///
/// Does nothing below iOS 26 and on other platforms.
abstract final class LiquidGlassSheet {
  /// Shows a sheet that can rest at any of [detents].
  ///
  /// With [isModal] true the user cannot swipe it away, and only
  /// [LiquidGlassSheetHandle.dismiss] closes it.
  static LiquidGlassSheetHandle show({
    required BuildContext context,
    String? title,
    String? message,
    @Deprecated('Never had an effect: a native sheet cannot host Flutter widgets. Use showModalBottomSheet instead.')
    WidgetBuilder? builder,
    List<LiquidGlassSheetDetent> detents = const [LiquidGlassSheetDetent.medium, LiquidGlassSheetDetent.large],
    bool prefersGrabberVisible = true,
    bool isModal = false,
  }) {
    final handle = LiquidGlassSheetHandle._();
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return handle..markUnavailable();

    LiquidGlassPresenter.present(handle, 'showSheet', {
      'title': title,
      'message': message,
      'detents': [for (final detent in detents) detent.name],
      'prefersGrabberVisible': prefersGrabberVisible,
      'isModal': isModal,
    });
    return handle;
  }
}

/// Handle to a sheet shown with [LiquidGlassSheet.show].
class LiquidGlassSheetHandle extends LiquidGlassPresentation {
  LiquidGlassSheetHandle._();
}
