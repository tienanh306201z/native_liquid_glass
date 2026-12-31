import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'utils/liquid_glass_route_suppression.dart';
import 'utils/native_glass_view.dart';
import 'utils/native_liquid_glass_utils.dart';
import 'utils/text_style_utils.dart';

/// Controller for [LiquidGlassSearchBar].
class LiquidGlassSearchBarController extends ChangeNotifier {
  MethodChannel? _channel;
  bool _isExpanded = false;

  /// Whether the search bar is currently expanded.
  bool get isExpanded => _isExpanded;

  Future<void> _send(String method, [Object? args]) => _channel.call<void>(method, args);

  void _setExpanded(bool expanded) {
    if (_isExpanded == expanded) return;
    _isExpanded = expanded;
    notifyListeners();
  }

  /// Expand the search bar.
  Future<void> expand() => _send('expand');

  /// Collapse the search bar.
  Future<void> collapse() => _send('collapse');

  /// Clear the search text.
  Future<void> clear() => _send('clear');

  /// Set the search text programmatically.
  Future<void> setText(String text) => _send('setText', {'text': text});

  /// Request focus on the search field.
  Future<void> focus() => _send('focus');

  /// Remove focus from the search field.
  Future<void> unfocus() => _send('unfocus');
}

/// A glass search field that can collapse into a single icon.
///
/// Renders nothing below iOS 26 and on other platforms; branch on
/// [NativeLiquidGlassUtils.supportsLiquidGlass] to supply your own field.
class LiquidGlassSearchBar extends StatefulWidget {
  /// Placeholder text shown when the search field is empty.
  final String placeholder;

  /// Called when the search text changes, at most every 200 ms while typing.
  final ValueChanged<String>? onChanged;

  /// Called when the user submits a search.
  final ValueChanged<String>? onSubmitted;

  /// Called when the cancel button is tapped.
  final VoidCallback? onCancelTap;

  /// Called when the expansion state changes.
  final ValueChanged<bool>? onExpandStateChanged;

  /// Whether the search bar can expand from a compact icon.
  final bool expandable;

  /// Whether the search bar starts expanded.
  final bool initiallyExpanded;

  /// Height when expanded.
  final double expandedHeight;

  /// Optional tint color for the glass effect.
  final Color? tint;

  /// Optional color for the typed text.
  final Color? textColor;

  /// Optional color for the placeholder text.
  final Color? placeholderColor;

  /// Optional text style for the search input.
  ///
  /// Supported properties: [TextStyle.fontSize], [TextStyle.fontWeight],
  /// [TextStyle.fontFamily], and [TextStyle.letterSpacing].
  final TextStyle? textStyle;

  /// Whether to show a cancel button when expanded.
  final bool showCancelButton;

  /// Text displayed on the cancel button.
  final String cancelText;

  /// Optional color for the cancel button text.
  ///
  /// When null, uses [tint] or the system accent color.
  final Color? cancelButtonColor;

  /// Optional color for the search icon.
  ///
  /// When null, uses [tint] or the system secondary color.
  final Color? iconColor;

  /// Optional corner radius for the search bar shape.
  ///
  /// When null, uses a fully rounded capsule shape.
  final double? borderRadius;

  /// Whether native iOS glass effect should be interactive.
  final bool interactive;

  /// Optional controller for programmatic control.
  final LiquidGlassSearchBarController? controller;

  const LiquidGlassSearchBar({
    super.key,
    this.placeholder = 'Search',
    this.onChanged,
    this.onSubmitted,
    this.onCancelTap,
    this.onExpandStateChanged,
    this.expandable = true,
    this.initiallyExpanded = false,
    this.expandedHeight = 44.0,
    this.tint,
    this.textColor,
    this.placeholderColor,
    this.textStyle,
    this.showCancelButton = true,
    this.cancelText = 'Cancel',
    this.cancelButtonColor,
    this.iconColor,
    this.borderRadius,
    this.interactive = true,
    this.controller,
  });

  @override
  State<LiquidGlassSearchBar> createState() => _LiquidGlassSearchBarState();
}

class _LiquidGlassSearchBarState extends State<LiquidGlassSearchBar> with LiquidGlassRouteSuppression, NativeGlassView {
  /// Coalesces fast typing, so that [LiquidGlassSearchBar.onChanged] can start a
  /// search directly.
  static const Duration _debounce = Duration(milliseconds: 200);

  Timer? _pendingChange;

  @override
  String get viewType => 'liquid-glass-search-bar-view';

  @override
  Map<String, Object?> get creationOnlyParams => {
    'expandable': widget.expandable,
    'initiallyExpanded': widget.initiallyExpanded,
  };

  @override
  NativeGlassProps get nativeProps => {
    'setStyle': {
      'placeholder': widget.placeholder,
      'showCancelButton': widget.showCancelButton,
      'cancelText': widget.cancelText,
      'expandedHeight': widget.expandedHeight,
      'tint': widget.tint?.toARGB32(),
      'textColor': widget.textColor?.toARGB32(),
      'placeholderColor': widget.placeholderColor?.toARGB32(),
      'cancelButtonColor': widget.cancelButtonColor?.toARGB32(),
      'iconColor': widget.iconColor?.toARGB32(),
      'textStyle': textStylePayload(widget.textStyle),
      'borderRadius': widget.borderRadius,
      'interactive': widget.interactive,
    },
  };

  @override
  void initState() {
    super.initState();
    widget.controller?._isExpanded = widget.initiallyExpanded || !widget.expandable;
  }

  @override
  void didUpdateWidget(covariant LiquidGlassSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      if (identical(oldWidget.controller?._channel, nativeChannel)) oldWidget.controller?._channel = null;
      widget.controller?._channel = nativeChannel;
    }
  }

  @override
  void onNativeViewCreated(MethodChannel channel) => widget.controller?._channel = channel;

  @override
  void dispose() {
    _pendingChange?.cancel();
    if (identical(widget.controller?._channel, nativeChannel)) widget.controller?._channel = null;
    super.dispose();
  }

  @override
  void onNativeCall(MethodCall call) {
    switch (call.method) {
      case 'onChanged':
        final text = call.arguments as String;
        _pendingChange?.cancel();
        // An emptied field is not typing, so report it right away.
        if (text.isEmpty) {
          widget.onChanged?.call(text);
        } else {
          _pendingChange = Timer(_debounce, () => widget.onChanged?.call(text));
        }
      case 'onSubmitted':
        _pendingChange?.cancel();
        widget.onSubmitted?.call(call.arguments as String);
      case 'onCancel':
        _pendingChange?.cancel();
        widget.onCancelTap?.call();
      case 'onExpandStateChanged':
        final expanded = call.arguments as bool;
        widget.controller?._setExpanded(expanded);
        widget.onExpandStateChanged?.call(expanded);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return const SizedBox();
    return SizedBox(
      height: widget.expandedHeight,
      child: buildNativeView(gestureRecognizers: NativeGlassGestures.tapAndHorizontalDrag),
    );
  }
}
