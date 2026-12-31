import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_liquid_glass/native_liquid_glass.dart';

void main() {
  testWidgets('container keeps its child without glass', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(child: LiquidGlassContainer(width: 120, height: 40, child: Text('content'))),
      ),
    );
    expect(find.text('content'), findsOneWidget);
    expect(tester.getSize(find.byType(LiquidGlassContainer)), const Size(120, 40));
  });

  testWidgets('layer is transparent without glass', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: LiquidGlassLayer(child: Text('content'))));
    expect(find.text('content'), findsOneWidget);
  });

  testWidgets('the navigator observer does not need a native side', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorObservers: [LiquidGlassNavigatorObserver()],
        home: const Scaffold(body: SizedBox()),
      ),
    );
    showDialog<void>(context: tester.element(find.byType(SizedBox).first), builder: (_) => const Text('dialog'));
    await tester.pumpAndSettle();
    expect(find.text('dialog'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheets and popovers complete immediately', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    final context = tester.element(find.byType(SizedBox));
    expect(LiquidGlassSheet.show(context: context, title: 'S').isActive, isFalse);
    expect(LiquidGlassPopover.show(context: context, title: 'P', anchorRect: Rect.zero).isActive, isFalse);
  });

  group('icon payloads', () {
    setUp(clearNativeLiquidGlassIconCaches);

    bool isPng(Uint8List? bytes) => bytes != null && bytes[0] == 0x89 && bytes[1] == 0x50;

    testWidgets('SVG assets are rasterized to PNG', (tester) async {
      const icon = NativeLiquidGlassIcon.asset('icons/test.svg');
      const svg = '<svg viewBox="0 0 10 20" xmlns="http://www.w3.org/2000/svg"><path d="M0 0h10v20H0z"/></svg>';
      tester.binding.defaultBinaryMessenger.setMockMessageHandler(
        'flutter/assets',
        (_) async => ByteData.sublistView(Uint8List.fromList(svg.codeUnits)),
      );
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMessageHandler('flutter/assets', null));

      expect(resolvedIconPayload(icon), isNull);
      final payloads = await tester.runAsync(() => Future.wait([resolveIconPayload(icon), resolveIconPayload(icon)]));
      expect(isPng(payloads!.first.assetIconPng), isTrue);
      expect(payloads[0], same(payloads[1]), reason: 'simultaneous requests share one rasterization');
      expect(resolvedIconPayload(icon), same(payloads[0]));
    });

    testWidgets('a missing asset does not throw', (tester) async {
      final payload = await tester.runAsync(() => resolveIconPayload(const NativeLiquidGlassIcon.asset('nope.png')));
      expect(payload!.isEmpty, isTrue);
    });
  });
}
