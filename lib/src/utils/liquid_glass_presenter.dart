import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'native_glass_view.dart';

/// Dart side of the channel shared by alerts, sheets and popovers.
///
/// A channel has a single handler per name, so this is the only place allowed to
/// set it: when each class installed its own, the last one shown silently
/// received the results of all of them.
abstract final class LiquidGlassPresenter {
  static const MethodChannel _channel = MethodChannel('liquid-glass-presenter');

  /// Handlers for messages about a presentation, by request id.
  static final Map<int, void Function(MethodCall call)> _requests = {};
  static int _nextId = 0;

  /// Presents something natively. [onCall] receives every later message about
  /// it until [close] is called with the returned id.
  ///
  /// Throws when the native side could not present.
  static Future<int> show(
    String method,
    Map<String, Object?> args,
    void Function(int id, MethodCall call) onCall,
  ) async {
    _channel.setMethodCallHandler(_dispatch);
    final id = _nextId++;
    _requests[id] = (call) => onCall(id, call);
    try {
      await _channel.invokeMethod<void>(method, {'id': id, ...args});
      return id;
    } catch (_) {
      close(id);
      rethrow;
    }
  }

  /// Stops listening for messages about [id].
  static void close(int id) => _requests.remove(id);

  /// Dismisses a presented sheet or popover.
  static Future<void> dismiss(int id) => _channel.call<void>('dismiss', {'id': id});

  /// Presents a sheet or popover and tracks it with a [LiquidGlassPresentation].
  static void present(LiquidGlassPresentation presentation, String method, Map<String, Object?> args) {
    presentation._id =
        show(method, args, (id, call) {
          if (call.method == 'dismissed') {
            close(id);
            presentation._finish();
          }
        }).then<int?>(
          (id) => id,
          onError: (Object error, StackTrace stack) {
            FlutterError.reportError(
              FlutterErrorDetails(exception: error, stack: stack, library: 'native_liquid_glass'),
            );
            presentation._finish();
            return null;
          },
        );
  }

  static Future<void> _dispatch(MethodCall call) async {
    final id = (call.arguments as Map?)?['id'] as int?;
    if (id != null) _requests[id]?.call(call);
  }
}

/// Handle to a native sheet or popover.
abstract class LiquidGlassPresentation {
  Future<int?> _id = Future.value();
  final Completer<void> _dismissed = Completer<void>();

  /// Completes when the presentation is gone, whether it was closed by the user
  /// or with [dismiss].
  Future<void> get dismissed => _dismissed.future;

  /// Whether it is still on screen (or on its way there).
  bool get isActive => !_dismissed.isCompleted;

  /// Dismisses the presentation. Does nothing if it is already gone.
  Future<void> dismiss() async {
    final id = await _id;
    if (id == null || !isActive) return;
    await LiquidGlassPresenter.dismiss(id);
  }

  /// Marks a presentation that this platform cannot show as gone.
  @internal
  void markUnavailable() => _finish();

  void _finish() {
    if (!_dismissed.isCompleted) _dismissed.complete();
  }
}
