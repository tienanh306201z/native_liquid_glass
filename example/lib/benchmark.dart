// Performance benchmark for the native views.
//
//   flutter run --profile -t lib/benchmark.dart -d <physical device>
//
// Prints one `BENCH` line per measurement and `BENCH DONE` at the end. Only
// numbers from a profile build on a physical device mean anything: debug builds
// and the simulator both exaggerate platform-view cost.
import 'dart:ui' show FrameTiming;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:native_liquid_glass/native_liquid_glass.dart';

void main() => runApp(const MaterialApp(home: _BenchmarkPage()));

/// Creation params for every view type, shaped like the ones the widgets send.
final Map<String, Map<String, Object?>> _viewTypes = {
  'liquid-glass-container-view': const LiquidGlassConfig(
    shape: LiquidGlassEffectShape.capsule,
  ).toCreationParams(),
  'liquid-glass-toggle-view': {'value': true, 'enabled': true},
  'liquid-glass-slider-view': {
    'value': 0.5,
    'min': 0.0,
    'max': 1.0,
    'enabled': true,
  },
  'liquid-glass-segmented-control-view': {
    'labels': ['Day', 'Week', 'Month'],
    'selectedIndex': 0,
    'enabled': true,
  },
  'liquid-glass-button-view': {
    'title': 'Continue',
    'sfSymbolName': 'arrow.right',
    'width': 160.0,
    'height': 50.0,
    'enabled': true,
    'iconOnly': false,
    'iconSize': 18.0,
    'buttonStyle': 'glass',
  },
  'liquid-glass-stepper-view': {
    'value': 1.0,
    'min': 0.0,
    'max': 10.0,
    'step': 1.0,
    'enabled': true,
  },
};

class _BenchmarkPage extends StatefulWidget {
  const _BenchmarkPage();

  @override
  State<_BenchmarkPage> createState() => _BenchmarkPageState();
}

class _BenchmarkPageState extends State<_BenchmarkPage> {
  final ScrollController _scroll = ScrollController();
  final List<FrameTiming> _timings = [];
  List<Widget> Function()? _scene;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addTimingsCallback(_timings.addAll);
    WidgetsBinding.instance.addPostFrameCallback((_) => _run());
  }

  Future<void> _run() async {
    await Future<void>.delayed(const Duration(seconds: 2));
    for (final entry in _viewTypes.entries) {
      await _measureCreation(entry.key, entry.value);
    }
    await _measureScene('no glass (Flutter only)', () => _cards(glass: false));
    await _measureScene('8 LiquidGlassContainers', () => _cards(glass: true));
    await _measureScene('8 LiquidGlassContainers in a LiquidGlassLayer', () {
      return [LiquidGlassLayer(child: Column(children: _cards(glass: true)))];
    });
    // ignore: avoid_print
    print('BENCH DONE');
  }

  /// Times the platform-side factory: the main-thread work one native view
  /// costs before it can appear.
  Future<void> _measureCreation(
    String viewType,
    Map<String, Object?> params,
  ) async {
    const warmUp = 5, runs = 40;
    final samples = <int>[];
    for (var i = 0; i < warmUp + runs; i++) {
      final id = platformViewsRegistry.getNextPlatformViewId();
      final watch = Stopwatch()..start();
      final view = await PlatformViewsService.initUiKitView(
        id: id,
        viewType: viewType,
        layoutDirection: TextDirection.ltr,
        creationParams: params,
        creationParamsCodec: const StandardMessageCodec(),
      );
      watch.stop();
      if (i >= warmUp) samples.add(watch.elapsedMicroseconds);
      await view.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 8));
    }
    samples.sort();
    // ignore: avoid_print
    print(
      'BENCH create $viewType median=${(samples[runs ~/ 2] / 1000).toStringAsFixed(2)}ms',
    );
  }

  Future<void> _measureScene(String name, List<Widget> Function() scene) async {
    setState(() => _scene = null);
    await Future<void>.delayed(const Duration(seconds: 1));
    _timings.clear();
    setState(() => _scene = scene);
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    final mount = _timings
        .map((t) => t.totalSpan.inMicroseconds)
        .fold<int>(0, (a, b) => a > b ? a : b);
    _timings.clear();
    for (var i = 0; i < 3; i++) {
      await _scroll.animateTo(
        600,
        duration: const Duration(milliseconds: 900),
        curve: Curves.linear,
      );
      await _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 900),
        curve: Curves.linear,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 1200));
    final build = _percentiles(
      _timings.map((t) => t.buildDuration.inMicroseconds),
    );
    final raster = _percentiles(
      _timings.map((t) => t.rasterDuration.inMicroseconds),
    );
    // ignore: avoid_print
    print(
      'BENCH scene "$name" frames=${_timings.length} worstMountFrame=${(mount / 1000).toStringAsFixed(1)}ms '
      'build(p50/p90)=$build raster(p50/p90)=$raster',
    );
  }

  String _percentiles(Iterable<int> micros) {
    final sorted = micros.toList()..sort();
    if (sorted.isEmpty) return '-';
    String at(double q) =>
        (sorted[((sorted.length - 1) * q).round()] / 1000).toStringAsFixed(2);
    return '${at(0.5)}/${at(0.9)}ms';
  }

  List<Widget> _cards({required bool glass}) => [
    for (var i = 0; i < 8; i++)
      Padding(
        padding: const EdgeInsets.all(8),
        child: SizedBox(
          height: 96,
          child: glass
              ? LiquidGlassContainer(
                  config: const LiquidGlassConfig(cornerRadius: 24),
                  child: Center(child: Text('Card $i')),
                )
              : Center(child: Text('Card $i')),
        ),
      ),
  ];

  @override
  Widget build(BuildContext context) {
    final scene = _scene;
    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(colors: [Colors.indigo, Colors.orange]),
        ),
        child: scene == null
            ? const SizedBox.expand()
            : SingleChildScrollView(
                controller: _scroll,
                child: Column(
                  children: [...scene(), const SizedBox(height: 900)],
                ),
              ),
      ),
    );
  }
}
