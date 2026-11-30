import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:native_liquid_glass/native_liquid_glass.dart';

// `flutter test` runs on the host, so `NativeLiquidGlassUtils.supportsLiquidGlass`
// is false and every widget below takes its widgets-layer fallback path (the
// one used below iOS 26). These tests pin that the fallbacks build without
// package:flutter/material.dart and still behave.

Widget _host(Widget child) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(child: child),
);

void main() {
  testWidgets('activity indicator fallback animates without errors', (tester) async {
    await tester.pumpWidget(_host(const LiquidGlassActivityIndicator(color: Color(0xFF336699))));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    expect(find.byType(CustomPaint), findsWidgets);

    await tester.pumpWidget(_host(const SizedBox()));
    expect(tester.takeException(), isNull, reason: 'controller must dispose cleanly');
  });

  testWidgets('activity indicator fallback hides when stopped', (tester) async {
    await tester.pumpWidget(_host(const LiquidGlassActivityIndicator(animating: false)));
    expect(find.byType(CustomPaint), findsNothing);
  });

  testWidgets('progress view fallback fills the requested fraction', (tester) async {
    await tester.pumpWidget(_host(const SizedBox(width: 200, child: LiquidGlassProgressView(progress: 0.25))));
    final bar = tester.widget<FractionallySizedBox>(find.byType(FractionallySizedBox));
    expect(bar.widthFactor, 0.25);
    expect(tester.getSize(find.byType(LiquidGlassProgressView)), const Size(200, 8));
  });

  testWidgets('stepper fallback steps within bounds', (tester) async {
    final values = <double>[];
    await tester.pumpWidget(_host(LiquidGlassStepper(value: 1, min: 0, max: 2, onChanged: values.add)));

    await tester.tap(find.text('+'));
    await tester.tap(find.text('−'));
    expect(values, [2, 0]);
  });

  testWidgets('stepper fallback disables the button at the limit', (tester) async {
    final values = <double>[];
    await tester.pumpWidget(_host(LiquidGlassStepper(value: 2, min: 0, max: 2, onChanged: values.add)));

    await tester.tap(find.text('+'));
    expect(values, isEmpty);
    expect(tester.getSize(find.text('+').hitTestable()), isNot(Size.zero));
  });

  testWidgets('SF symbol fallback icon keeps the requested size', (tester) async {
    await tester.pumpWidget(_host(const NativeLiquidGlassIcon.sfSymbol('star.fill').fallbackIcon(size: 30)));
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(SizedBox).first), const Size(30, 30));
  });
}
