import 'dart:async';

import 'package:flutter/widgets.dart';

import 'shares/liquid_glass_icon.dart';
import 'utils/liquid_glass_presenter.dart';
import 'utils/native_liquid_glass_utils.dart';

/// An action button for [LiquidGlassAlert].
class LiquidGlassAlertAction {
  /// Unique identifier.
  final String id;

  /// Display title.
  final String title;

  /// Optional icon. On iOS, only [NativeLiquidGlassIcon.sfSymbol] icons are
  /// rendered natively. Other icon types are shown in the Flutter fallback only.
  final NativeLiquidGlassIcon? icon;

  /// Whether this is a destructive action (shown in red).
  final bool isDestructive;

  /// Whether this is the cancel action.
  final bool isCancel;

  const LiquidGlassAlertAction({
    required this.id,
    required this.title,
    this.icon,
    this.isDestructive = false,
    this.isCancel = false,
  });

  Map<String, Object?> toMap() {
    return <String, Object?>{
      'id': id,
      'title': title,
      'sfSymbolName': icon?.sfSymbolName,
      'isDestructive': isDestructive,
      'isCancel': isCancel,
    };
  }
}

/// Alert style.
enum LiquidGlassAlertStyle {
  /// Centered alert dialog.
  alert,

  /// Action sheet from bottom.
  actionSheet,
}

/// Shows a native `UIAlertController`.
///
/// Below iOS 26 and on other platforms nothing is shown and the result is null.
class LiquidGlassAlert {
  LiquidGlassAlert._();

  /// Shows an alert and returns the id of the selected action, or null when the
  /// alert was dismissed without selecting one.
  static Future<String?> show({
    required BuildContext context,
    String? title,
    String? message,
    List<LiquidGlassAlertAction> actions = const [],
    LiquidGlassAlertStyle style = LiquidGlassAlertStyle.alert,
  }) async {
    if (!NativeLiquidGlassUtils.supportsLiquidGlass) return null;

    final result = Completer<String?>();
    void complete(int id, String? actionId) {
      LiquidGlassPresenter.close(id);
      if (!result.isCompleted) result.complete(actionId);
    }

    await LiquidGlassPresenter.show(
      'showAlert',
      {
        'title': title,
        'message': message,
        'style': style.index,
        'actions': [for (final action in actions) action.toMap()],
      },
      (id, call) => switch (call.method) {
        'alertActionSelected' => complete(id, (call.arguments as Map)['actionId'] as String?),
        'dismissed' => complete(id, null),
        _ => null,
      },
    );
    return result.future;
  }

  /// Convenience: show a confirmation dialog with OK & Cancel.
  static Future<bool> confirm({
    required BuildContext context,
    String? title,
    String? message,
    String confirmTitle = 'OK',
    String cancelTitle = 'Cancel',
  }) async {
    final result = await show(
      context: context,
      title: title,
      message: message,
      actions: [
        LiquidGlassAlertAction(id: 'cancel', title: cancelTitle, isCancel: true),
        LiquidGlassAlertAction(id: 'confirm', title: confirmTitle),
      ],
    );
    return result == 'confirm';
  }

  /// Convenience: show a destructive confirmation dialog.
  static Future<bool> destructive({
    required BuildContext context,
    String? title,
    String? message,
    String destructiveTitle = 'Delete',
    String cancelTitle = 'Cancel',
  }) async {
    final result = await show(
      context: context,
      title: title,
      message: message,
      actions: [
        LiquidGlassAlertAction(id: 'cancel', title: cancelTitle, isCancel: true),
        LiquidGlassAlertAction(id: 'destructive', title: destructiveTitle, isDestructive: true),
      ],
    );
    return result == 'destructive';
  }
}
