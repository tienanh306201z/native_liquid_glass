import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_liquid_glass/native_liquid_glass.dart';

import 'support/fake_platform_views.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

/// Rebuilds [builder] with whatever value it reports.
class _Controlled<T> extends StatefulWidget {
  const _Controlled(this.initial, this.builder, {this.accept = true});

  final T initial;
  final bool accept;
  final Widget Function(T value, ValueChanged<T> onChanged) builder;

  @override
  State<_Controlled<T>> createState() => _ControlledState<T>();
}

class _ControlledState<T> extends State<_Controlled<T>> {
  late T _value = widget.initial;

  @override
  Widget build(BuildContext context) =>
      widget.builder(_value, (value) => setState(() => _value = widget.accept ? value : _value));
}

const _tabs = [
  LiquidGlassTabItem(label: 'A', icon: NativeLiquidGlassIcon.sfSymbol('a')),
  LiquidGlassTabItem(label: 'B', icon: NativeLiquidGlassIcon.sfSymbol('b')),
];

void main() {
  testWidgets('a rebuild without changes sends nothing', variant: iosOnly, (tester) async {
    final views = FakePlatformViews(tester);
    for (var i = 0; i < 3; i++) {
      // ignore: prefer_const_constructors
      await tester.pumpWidget(
        _host(LiquidGlassSegmentedControl(labels: ['A', 'B'], selectedIndex: 0, onValueChanged: (_) {})),
      );
      await tester.pump();
    }
    expect(views.created, hasLength(1));
    expect(views.last.creationParams, containsPair('labels', ['A', 'B']));
    expect(views.last.calls, isEmpty);
  });

  testWidgets('only the changed prop group is sent', variant: iosOnly, (tester) async {
    final views = FakePlatformViews(tester);
    Widget slider({Color? color}) => _host(LiquidGlassSlider(value: 0.5, color: color, onChanged: (_) {}));
    await tester.pumpWidget(slider(color: Colors.red));
    await tester.pump();
    await tester.pumpWidget(slider());
    expect(views.last.methods, ['setStyle']);
    expect((views.last.calls.single.arguments as Map)['color'], isNull, reason: 'clearing a color must reach native');
  });

  testWidgets('two changes in a row both reach native', variant: iosOnly, (tester) async {
    final views = FakePlatformViews(tester);
    Widget toggle(bool value) => _host(LiquidGlassToggle(value: value, onChanged: (_) {}));
    await tester.pumpWidget(toggle(false));
    await tester.pump();
    // No await between them, so the first message has not been answered yet.
    await tester.pumpWidget(toggle(true));
    await tester.pumpWidget(toggle(false));
    expect([for (final call in views.last.calls) (call.arguments as Map)['value']], [true, false]);
  });

  testWidgets('an accepted native value is not echoed back', variant: iosOnly, (tester) async {
    final views = FakePlatformViews(tester);
    await tester.pumpWidget(
      _host(_Controlled(false, (value, onChanged) => LiquidGlassToggle(value: value, onChanged: onChanged))),
    );
    await tester.pump();
    await views.last.send('valueChanged', true);
    await tester.pumpAndSettle();
    expect(views.last.calls, isEmpty);
  });

  testWidgets('a rejected native value is reverted', variant: iosOnly, (tester) async {
    final views = FakePlatformViews(tester);
    await tester.pumpWidget(_host(LiquidGlassToggle(value: false, onChanged: (_) {})));
    await tester.pump();
    await views.last.send('valueChanged', true);
    await tester.pump();
    expect(views.last.calls.single.method, 'setValue');
    expect(views.last.calls.single.arguments, {'value': false});
  });

  testWidgets('a controller is released with its widget', variant: iosOnly, (tester) async {
    final views = FakePlatformViews(tester);
    final controller = LiquidGlassSliderController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_host(LiquidGlassSlider(value: 0, controller: controller, onChanged: (_) {})));
    await tester.pump();
    await controller.setValue(1);
    expect(views.last.methods, ['setValue']);
    await tester.pumpWidget(_host(const SizedBox()));
    await controller.setValue(0);
    expect(views.last.methods, ['setValue']);
  });

  testWidgets('slider reports the end of a drag', variant: iosOnly, (tester) async {
    final views = FakePlatformViews(tester);
    final ended = <double>[];
    await tester.pumpWidget(_host(LiquidGlassSlider(value: 0, max: 0.3, onChanged: (_) {}, onChangeEnd: ended.add)));
    await tester.pump();
    // `Float` 0.3 is slightly more than `double` 0.3.
    await views.last.send('interactionEnded', 0.30000001192092896);
    expect(ended, [0.3]);
  });

  group('tab bar', () {
    Widget bar({int index = 0, Brightness brightness = Brightness.light, String? badge, bool labels = true}) =>
        MaterialApp(
          theme: ThemeData(brightness: brightness),
          themeAnimationDuration: Duration.zero,
          home: LiquidGlassTabBar(
            items: [
              _tabs.first,
              LiquidGlassTabItem(label: 'B', icon: _tabs.last.icon, iosBadgeValue: badge),
            ],
            currentIndex: index,
            showLabels: labels,
            onTabSelected: (_) {},
          ),
        );

    testWidgets('is there in the first frame and starts at currentIndex', variant: iosOnly, (tester) async {
      final views = FakePlatformViews(tester);
      await tester.pumpWidget(bar(index: 1));
      expect(find.byType(UiKitView), findsOneWidget);
      await tester.pump();
      expect(views.last.creationParams, containsPair('index', 1));
      expect(views.last.calls, isEmpty);
    });

    testWidgets('theme, badge and index changes keep the native view', variant: iosOnly, (tester) async {
      final views = FakePlatformViews(tester);
      await tester.pumpWidget(bar());
      await tester.pump();
      await tester.pumpWidget(bar(brightness: Brightness.dark));
      await tester.pumpWidget(bar(brightness: Brightness.dark, badge: '3'));
      await tester.pumpWidget(bar(brightness: Brightness.dark, badge: '3', index: 1));
      await tester.pump();
      expect(views.created, hasLength(1));
      expect(views.last.methods, ['setBrightness', 'updateBadges', 'setSelectedIndex']);
    });

    testWidgets('a structural change replaces the native view', variant: iosOnly, (tester) async {
      final views = FakePlatformViews(tester);
      await tester.pumpWidget(bar(index: 1));
      await tester.pump();
      await tester.pumpWidget(bar(index: 1, labels: false));
      await tester.pump();
      expect(views.created, hasLength(2));
      expect(views.last.creationParams, containsPair('index', 1));
    });

    testWidgets('a rejected tab is rolled back', variant: iosOnly, (tester) async {
      final views = FakePlatformViews(tester);
      await tester.pumpWidget(bar());
      await tester.pump();
      await views.last.send('onTabSelected', 1);
      await tester.pump();
      expect(views.last.calls.single.arguments, {'index': 0});
    });

    testWidgets('accessory actions reach their callbacks', variant: iosOnly, (tester) async {
      final views = FakePlatformViews(tester);
      final log = <String>[];
      await tester.pumpWidget(
        MaterialApp(
          home: LiquidGlassTabBar(
            items: _tabs,
            currentIndex: 0,
            onTabSelected: (_) {},
            accessory: LiquidGlassTabAccessory(
              title: 'Song',
              onTap: () => log.add('tap'),
              actions: [
                LiquidGlassTabAccessoryAction(
                  icon: const NativeLiquidGlassIcon.sfSymbol('play'),
                  semanticLabel: 'Play',
                  onPressed: () => log.add('play'),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      await views.last.send('onAccessoryPressed');
      await views.last.send('onAccessoryPressed', '0');
      expect(log, ['tap', 'play']);
    });
  });

  group('button', () {
    testWidgets('wraps its content using the size native reports', variant: iosOnly, (tester) async {
      final views = FakePlatformViews(tester);
      Widget button(String label) => _host(LiquidGlassButton(label: label, onPressed: () {}));
      await tester.pumpWidget(button('Go'));
      expect(find.byType(UiKitView), findsOneWidget);
      views.last.replies['updateConfig'] = {'width': 123.0, 'height': 40.0};
      await tester.pump();
      await tester.pumpWidget(button('Go on'));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(UiKitView)).width, 123);
      expect(views.last.methods, [
        'getIntrinsicSize',
        'updateConfig',
      ], reason: 'measuring must not cause another update');
    });

    testWidgets('sends the tooltip as the accessibility label', variant: iosOnly, (tester) async {
      final views = FakePlatformViews(tester);
      await tester.pumpWidget(
        _host(
          LiquidGlassButton.icon(icon: const NativeLiquidGlassIcon.sfSymbol('plus'), tooltip: 'Add', onPressed: () {}),
        ),
      );
      await tester.pump();
      expect(views.last.creationParams, containsPair('semanticLabel', 'Add'));
    });
  });

  testWidgets('search bar controller follows the native state', variant: iosOnly, (tester) async {
    final views = FakePlatformViews(tester);
    final controller = LiquidGlassSearchBarController();
    addTearDown(controller.dispose);
    final changes = <String>[];
    await tester.pumpWidget(_host(LiquidGlassSearchBar(controller: controller, onChanged: changes.add)));
    await tester.pump();
    expect(controller.isExpanded, isFalse);
    await views.last.send('onExpandStateChanged', true);
    expect(controller.isExpanded, isTrue);

    await views.last.send('onChanged', 'f');
    await views.last.send('onChanged', 'fl');
    await tester.pump(const Duration(milliseconds: 250));
    await views.last.send('onChanged', '');
    expect(changes, ['fl', '']);
  });

  group('presenter', () {
    const channel = MethodChannel('liquid-glass-presenter');

    testWidgets('alert, sheet and popover do not steal each other\'s results', variant: iosOnly, (tester) async {
      FakePlatformViews(tester);
      final messenger = tester.binding.defaultBinaryMessenger;
      final shown = <String, int>{};
      messenger.setMockMethodCallHandler(channel, (call) async {
        shown[call.method] = (call.arguments as Map)['id'] as int;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      Future<void> send(String method, Map<String, Object?> args) => messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(MethodCall(method, args)),
        (_) {},
      );

      await tester.pumpWidget(_host(const SizedBox()));
      final context = tester.element(find.byType(SizedBox).first);
      String? answer;
      unawaited(LiquidGlassAlert.show(context: context, title: 'Q').then((id) => answer = id));
      final sheet = LiquidGlassSheet.show(context: context, title: 'S');
      final popover = LiquidGlassPopover.show(context: context, title: 'P', anchorRect: Rect.zero);
      await tester.pump();
      expect(shown.values.toSet(), hasLength(3), reason: 'ids are shared, so they must be unique');

      await send('alertActionSelected', {'id': shown['showAlert'], 'actionId': 'yes'});
      await send('dismissed', {'id': shown['showSheet']});
      await tester.pump();
      expect(answer, 'yes');
      expect(sheet.isActive, isFalse);
      expect(popover.isActive, isTrue);
    });

    testWidgets('an alert dismissed without a choice returns null', variant: iosOnly, (tester) async {
      FakePlatformViews(tester);
      final messenger = tester.binding.defaultBinaryMessenger;
      late int id;
      messenger.setMockMethodCallHandler(channel, (call) async {
        id = (call.arguments as Map)['id'] as int;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
      await tester.pumpWidget(_host(const SizedBox()));
      Object? answer = 'pending';
      unawaited(LiquidGlassAlert.show(context: tester.element(find.byType(SizedBox).first)).then((id) => answer = id));
      await tester.pump();
      await messenger.handlePlatformMessage(
        channel.name,
        const StandardMethodCodec().encodeMethodCall(MethodCall('dismissed', {'id': id})),
        (_) {},
      );
      await tester.pump();
      expect(answer, isNull);
    });
  });

  group('layer', () {
    Map<Object?, Object?> shape(FakePlatformView view, int id) => {
      for (final call in view.calls.where((call) => call.method == 'updateShapes'))
        for (final update in (call.arguments as Map)['shapes'] as List)
          if ((update as Map)['id'] == id) ...update,
    };

    Widget layer(int count, {double gap = 10, Color? tint}) => _host(
      SizedBox(
        width: 200,
        child: LiquidGlassLayer(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < count; i++)
                Padding(
                  padding: EdgeInsets.only(bottom: gap),
                  child: LiquidGlassContainer(
                    width: 200,
                    height: 50,
                    config: LiquidGlassConfig(tint: tint),
                    child: Text('$i'),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    testWidgets('draws all containers in one native view', variant: iosOnly, (tester) async {
      final views = FakePlatformViews(tester);
      await tester.pumpWidget(layer(3));
      await tester.pump();
      expect(views.created, hasLength(1));
      expect(views.last.channel, startsWith('liquid-glass-layer-view/'));
      expect(shape(views.last, 2), containsPair('y', 120.0));
      expect(shape(views.last, 2), containsPair('height', 50.0));
      expect(shape(views.last, 2)['config'], containsPair('effect', 'regular'));
    });

    testWidgets('sends only what changed', variant: iosOnly, (tester) async {
      final views = FakePlatformViews(tester);
      await tester.pumpWidget(layer(3));
      await tester.pump();
      views.last.calls.clear();
      await tester.pumpWidget(layer(3));
      await tester.pump();
      expect(views.last.calls, isEmpty, reason: 'an equal config is not a change');

      await tester.pumpWidget(layer(3, gap: 20));
      await tester.pump();
      expect(shape(views.last, 0), isEmpty, reason: 'the first card did not move');
      expect(shape(views.last, 1), {'id': 1, 'x': 0.0, 'y': 70.0, 'width': 200.0, 'height': 50.0});

      views.last.calls.clear();
      await tester.pumpWidget(layer(2, gap: 20, tint: Colors.red));
      await tester.pump();
      expect(views.last.methods, ['removeShapes', 'updateShapes']);
      expect(views.last.calls.first.arguments, {
        'ids': [2],
      });
      expect(shape(views.last, 0).keys, unorderedEquals(['id', 'config']));
    });

    testWidgets('containers that scroll inside the layer host their own view', variant: iosOnly, (tester) async {
      final views = FakePlatformViews(tester);
      await tester.pumpWidget(
        _host(
          LiquidGlassLayer(
            child: ListView(children: const [LiquidGlassContainer(height: 50, child: SizedBox())]),
          ),
        ),
      );
      await tester.pump();
      expect(
        [for (final view in views.created) view.channel.split('/').first],
        ['liquid-glass-layer-view', 'liquid-glass-container-view'],
      );
    });
  });

  testWidgets('container taps fire onTap and drive the native press', variant: iosOnly, (tester) async {
    final views = FakePlatformViews(tester);
    var taps = 0;
    await tester.pumpWidget(
      _host(
        LiquidGlassContainer(
          width: 100,
          height: 50,
          config: const LiquidGlassConfig(interactive: true),
          onTap: () => taps++,
          child: const SizedBox(),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byType(LiquidGlassContainer));
    await tester.pump();
    expect(taps, 1);
    expect([for (final call in views.last.calls) (call.arguments as Map)['pressed']], [true, false]);
  });
}
