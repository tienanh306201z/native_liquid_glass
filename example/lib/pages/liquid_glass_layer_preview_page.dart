import 'package:flutter/material.dart';
import 'package:native_liquid_glass/native_liquid_glass.dart';

import '../widgets/theme_mode_action_button.dart';

class LiquidGlassLayerPreviewPage extends StatefulWidget {
  final ValueChanged<bool> onThemeChanged;

  const LiquidGlassLayerPreviewPage({super.key, required this.onThemeChanged});

  @override
  State<LiquidGlassLayerPreviewPage> createState() =>
      _LiquidGlassLayerPreviewPageState();
}

class _LiquidGlassLayerPreviewPageState
    extends State<LiquidGlassLayerPreviewPage> {
  int _cards = 6;
  double _spacing = 0;
  double _gap = 12;
  int _taps = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('LiquidGlassLayer preview'),
        actions: [ThemeModeActionButton(onThemeChanged: widget.onThemeChanged)],
      ),
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF6FB6FF), Color(0xFF9D8CFF), Color(0xFFFFC08A)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  // One native view, however many cards there are.
                  child: LiquidGlassLayer(
                    spacing: _spacing,
                    child: Column(
                      children: [
                        for (var i = 0; i < _cards; i++)
                          Padding(
                            padding: EdgeInsets.only(bottom: _gap),
                            child: LiquidGlassContainer(
                              height: 72,
                              config: const LiquidGlassConfig(
                                cornerRadius: 24,
                                interactive: true,
                              ),
                              onTap: () => setState(() => _taps++),
                              child: Center(child: Text('Card ${i + 1}')),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Card(
                margin: const EdgeInsets.all(16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      Text('$_cards cards, 1 native view. Card taps: $_taps'),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'Remove card',
                            onPressed: _cards > 1
                                ? () => setState(() => _cards--)
                                : null,
                            icon: const Icon(Icons.remove),
                          ),
                          IconButton(
                            tooltip: 'Add card',
                            onPressed: () => setState(() => _cards++),
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      ),
                      _slider(
                        'Merge distance',
                        _spacing,
                        40,
                        (v) => setState(() => _spacing = v),
                      ),
                      _slider('Gap', _gap, 40, (v) => setState(() => _gap = v)),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _slider(
    String label,
    double value,
    double max,
    ValueChanged<double> onChanged,
  ) => Row(
    children: [
      SizedBox(width: 110, child: Text(label)),
      Expanded(
        child: Slider(value: value, max: max, onChanged: onChanged),
      ),
      Text(value.round().toString()),
    ],
  );
}
