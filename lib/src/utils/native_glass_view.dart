import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'liquid_glass_route_suppression.dart';

/// Gesture claims shared by the native views.
///
/// A view that declares the gestures it handles joins the gesture arena for
/// them, so touches are forwarded right away instead of being held back until
/// Flutter's own recognizers give up. The sets are constants of the library
/// because allocating them on every build would be wasted work.
abstract final class NativeGlassGestures {
  static final Set<Factory<OneSequenceGestureRecognizer>> tap = {
    Factory<TapGestureRecognizer>(TapGestureRecognizer.new),
  };

  static final Set<Factory<OneSequenceGestureRecognizer>> tapAndHorizontalDrag = {
    Factory<TapGestureRecognizer>(TapGestureRecognizer.new),
    Factory<HorizontalDragGestureRecognizer>(HorizontalDragGestureRecognizer.new),
  };

  static final Set<Factory<OneSequenceGestureRecognizer>> tapAndDrag = {
    Factory<TapGestureRecognizer>(TapGestureRecognizer.new),
    Factory<HorizontalDragGestureRecognizer>(HorizontalDragGestureRecognizer.new),
    Factory<VerticalDragGestureRecognizer>(VerticalDragGestureRecognizer.new),
  };
}

/// Channel arguments grouped by the native method that applies them.
typedef NativeGlassProps = Map<String, Map<String, Object?>>;

/// Hosts one native view and keeps it in sync with the widget.
///
/// A widget describes its native state once, in [nativeProps]. The same map
/// creates the view (all groups merged into its creation params) and updates it
/// (only the groups that differ from what the native side already has are sent).
mixin NativeGlassView<T extends StatefulWidget> on State<T>, LiquidGlassRouteSuppression<T> {
  MethodChannel? _channel;

  /// What the native side currently has, by method.
  final NativeGlassProps _nativeState = {};

  /// The props the pending native view was created with. They can already be out
  /// of date by the time the view exists.
  NativeGlassProps? _createdWith;

  String get viewType;

  NativeGlassProps get nativeProps;

  /// Extra creation params that are never updated afterwards.
  Map<String, Object?> get creationOnlyParams => const {};

  /// The channel of the live native view; null until it has been created.
  MethodChannel? get nativeChannel => _channel;

  @override
  MethodChannel? get suppressionChannel => _channel;

  /// Called for every message from the native view while mounted.
  void onNativeCall(MethodCall call) {}

  /// Called when the native view is ready for messages.
  void onNativeViewCreated(MethodChannel channel) {}

  Widget buildNativeView({Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers, Key? key}) {
    return _NativeViewHost(key: key, owner: this, gestureRecognizers: gestureRecognizers);
  }

  /// Called whenever a new native view is about to be created, including when
  /// the element is remounted; the previous view is gone by then.
  Map<String, Object?> _prepareCreation() {
    _channel?.setMethodCallHandler(null);
    _channel = null;
    final props = _createdWith = nativeProps;
    return {...creationOnlyParams, for (final group in props.values) ...group};
  }

  void _onPlatformViewCreated(int viewId) {
    if (!mounted) return;
    final channel = MethodChannel('$viewType/$viewId');
    channel.setMethodCallHandler((call) async {
      if (mounted) onNativeCall(call);
    });
    _channel = channel;
    _nativeState
      ..clear()
      ..addAll(_createdWith!);
    onNativeViewCreated(channel);
    syncNativeProps();
    resetGlassRouteVisibility();
  }

  /// Sends every prop group that changed since the last sync.
  ///
  /// The new state is recorded before the message is sent, not after its reply:
  /// waiting would let a second change made in between compare itself with stale
  /// state and be dropped.
  void syncNativeProps() {
    if (_channel == null) return;
    nativeProps.forEach((method, args) {
      if (nativeValueEquals(_nativeState[method], args)) return;
      _nativeState[method] = args;
      sendToNative(method, args);
    });
  }

  /// Records a value the user changed on the native side, so that rebuilding
  /// with the same value does not send it back.
  void recordNativeState(String method, Map<String, Object?> args) => _nativeState[method] = args;

  /// Re-syncs after the frame that handles a native change. If the parent
  /// rejected the new value this puts the control back, as a controlled Flutter
  /// widget would do.
  void revertIfRejected() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) syncNativeProps();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// Sends a message without waiting for it. The native view can be torn down
  /// while a message is in flight, which is not an error worth surfacing.
  void sendToNative(String method, Map<String, Object?> args) => _channel.send(method, args);

  @override
  void didUpdateWidget(covariant T oldWidget) {
    super.didUpdateWidget(oldWidget);
    syncNativeProps();
  }

  @override
  void dispose() {
    _channel?.setMethodCallHandler(null);
    super.dispose();
  }
}

/// Captures the creation params exactly once per native view.
class _NativeViewHost extends StatefulWidget {
  const _NativeViewHost({super.key, required this.owner, this.gestureRecognizers});

  final NativeGlassView owner;
  final Set<Factory<OneSequenceGestureRecognizer>>? gestureRecognizers;

  @override
  State<_NativeViewHost> createState() => _NativeViewHostState();
}

class _NativeViewHostState extends State<_NativeViewHost> {
  late final Map<String, Object?> _creationParams;

  @override
  void initState() {
    super.initState();
    _creationParams = widget.owner._prepareCreation();
  }

  @override
  Widget build(BuildContext context) {
    return UiKitView(
      viewType: widget.owner.viewType,
      creationParams: _creationParams,
      creationParamsCodec: const StandardMessageCodec(),
      onPlatformViewCreated: (viewId) {
        if (mounted) widget.owner._onPlatformViewCreated(viewId);
      },
      gestureRecognizers: widget.gestureRecognizers,
    );
  }
}

extension NativeGlassChannel on MethodChannel? {
  /// Fire-and-forget [MethodChannel.invokeMethod] that tolerates a native view
  /// that is gone.
  void send(String method, [Object? args]) => unawaited(call<void>(method, args));

  /// [MethodChannel.invokeMethod] that returns null when the native view is gone.
  Future<R?> call<R>(String method, [Object? args]) async {
    try {
      return await this?.invokeMethod<R>(method, args);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}

/// Structural equality for channel arguments.
bool nativeValueEquals(Object? a, Object? b) {
  if (identical(a, b)) return true;
  if (a is Uint8List && b is Uint8List) return listEquals(a, b);
  if (a is Map && b is Map) {
    return a.length == b.length && a.keys.every((key) => b.containsKey(key) && nativeValueEquals(a[key], b[key]));
  }
  if (a is List && b is List) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!nativeValueEquals(a[i], b[i])) return false;
    }
    return true;
  }
  return a == b;
}
