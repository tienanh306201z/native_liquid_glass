import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_liquid_glass/native_liquid_glass.dart';

/// Stands in for the iOS side: accepts platform views and records what the
/// widgets send to them.
///
/// Makes the package believe it runs on iOS 26, so use it with
/// `variant: TargetPlatformVariant.only(TargetPlatform.iOS)`.
class FakePlatformViews {
  FakePlatformViews(this.tester) {
    NativeLiquidGlassUtils.debugIosVersion = 26;
    addTearDown(NativeLiquidGlassUtils.reset);
    _messenger.setMockMethodCallHandler(SystemChannels.platform_views, _handle);
    addTearDown(() => _messenger.setMockMethodCallHandler(SystemChannels.platform_views, null));
  }

  final WidgetTester tester;
  final List<FakePlatformView> created = [];

  TestDefaultBinaryMessenger get _messenger => tester.binding.defaultBinaryMessenger;

  /// The most recently created view.
  FakePlatformView get last => created.last;

  Future<Object?> _handle(MethodCall call) async {
    if (call.method != 'create') return null;
    final args = call.arguments as Map;
    final params = args['params'] as Uint8List;
    final view = FakePlatformView._(
      this,
      '${args['viewType']}/${args['id']}',
      const StandardMessageCodec().decodeMessage(ByteData.sublistView(params)) as Map,
    );
    created.add(view);
    _messenger.setMockMethodCallHandler(MethodChannel(view.channel), (call) async {
      view.calls.add(call);
      return view.replies[call.method];
    });
    return null;
  }
}

class FakePlatformView {
  FakePlatformView._(this._views, this.channel, this.creationParams);

  final FakePlatformViews _views;
  final String channel;
  final Map<Object?, Object?> creationParams;

  /// Everything the widget sent after the view was created.
  final List<MethodCall> calls = [];
  final Map<String, Object?> replies = {};

  List<String> get methods => [for (final call in calls) call.method];

  /// Simulates a message from the native view.
  Future<void> send(String method, [Object? args]) => _views._messenger.handlePlatformMessage(
    channel,
    const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
    (_) {},
  );
}

final iosOnly = TargetPlatformVariant.only(TargetPlatform.iOS);
