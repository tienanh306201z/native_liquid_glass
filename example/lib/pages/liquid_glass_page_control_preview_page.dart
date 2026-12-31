import 'package:flutter/material.dart';
import 'package:native_liquid_glass/native_liquid_glass.dart';

import '../widgets/theme_mode_action_button.dart';

class LiquidGlassPageControlPreviewPage extends StatefulWidget {
  final ValueChanged<bool> onThemeChanged;

  const LiquidGlassPageControlPreviewPage({
    super.key,
    required this.onThemeChanged,
  });

  @override
  State<LiquidGlassPageControlPreviewPage> createState() =>
      _LiquidGlassPageControlPreviewPageState();
}

class _LiquidGlassPageControlPreviewPageState
    extends State<LiquidGlassPageControlPreviewPage> {
  static const _pages = [
    Colors.indigo,
    Colors.teal,
    Colors.deepOrange,
    Colors.pink,
    Colors.brown,
  ];

  final PageController _controller = PageController();
  int _page = 0;
  bool _prominent = true;
  bool _hearts = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('LiquidGlassPageControl preview'),
        actions: [ThemeModeActionButton(onThemeChanged: widget.onThemeChanged)],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  PageView(
                    controller: _controller,
                    onPageChanged: (page) => setState(() => _page = page),
                    children: [
                      for (final (index, color) in _pages.indexed)
                        ColoredBox(
                          color: color.shade300,
                          child: Center(
                            child: Text(
                              'Page ${index + 1}',
                              style: const TextStyle(fontSize: 32),
                            ),
                          ),
                        ),
                    ],
                  ),
                  LiquidGlassPageControl(
                    pageCount: _pages.length,
                    currentPage: _page,
                    background: _prominent
                        ? LiquidGlassPageControlBackground.prominent
                        : LiquidGlassPageControlBackground.automatic,
                    indicatorSymbol: _hearts ? 'heart.fill' : null,
                    onPageChanged: (page) => _controller.animateToPage(
                      page,
                      duration: const Duration(milliseconds: 300),
                      curve: Curves.easeOut,
                    ),
                  ),
                ],
              ),
            ),
            SwitchListTile.adaptive(
              title: const Text('Prominent background'),
              value: _prominent,
              onChanged: (v) => setState(() => _prominent = v),
            ),
            SwitchListTile.adaptive(
              title: const Text('Custom indicator symbol'),
              value: _hearts,
              onChanged: (v) => setState(() => _hearts = v),
            ),
          ],
        ),
      ),
    );
  }
}
