import 'package:flutter/widgets.dart';

import '../shares/liquid_glass_icon.dart';
import 'liquid_glass_route_suppression.dart';
import 'native_glass_view.dart';

/// Resolves the icons of a native view.
///
/// SF Symbols and icons that were resolved before are available immediately, so
/// the view is complete in its first frame. The others are filled in with
/// [NativeGlassView.syncNativeProps] once they have loaded.
mixin NativeGlassIcons<T extends StatefulWidget> on State<T>, LiquidGlassRouteSuppression<T>, NativeGlassView<T> {
  /// Every icon the view currently shows.
  Iterable<NativeLiquidGlassIcon?> get icons;

  /// The payload to send for [icon]; null while it is still loading.
  NativeLiquidGlassIconPayload? iconPayload(NativeLiquidGlassIcon? icon) => resolvedIconPayload(icon);

  /// Whether every icon can be drawn right now.
  bool get iconsReady => icons.every((icon) => resolvedIconPayload(icon) != null);

  @override
  void initState() {
    super.initState();
    _loadIcons();
  }

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    _loadIcons();
  }

  @override
  void reassemble() {
    super.reassemble();
    // Hot reload can change assets.
    clearNativeLiquidGlassIconCaches();
    _loadIcons();
  }

  Future<void> _loadIcons() async {
    if (iconsReady) return;
    await Future.wait(icons.map(resolveIconPayload));
    if (!mounted) return;
    // Rebuild for widgets that wait for [iconsReady] or measure their icons.
    setState(() {});
    syncNativeProps();
  }
}
