import 'package:flutter/material.dart';
import 'package:native_liquid_glass/native_liquid_glass.dart';

import '../widgets/theme_mode_action_button.dart';

class LiquidGlassPopoverPreviewPage extends StatefulWidget {
  final ValueChanged<bool> onThemeChanged;

  const LiquidGlassPopoverPreviewPage({super.key, required this.onThemeChanged});

  @override
  State<LiquidGlassPopoverPreviewPage> createState() => _LiquidGlassPopoverPreviewPageState();
}

class _LiquidGlassPopoverPreviewPageState extends State<LiquidGlassPopoverPreviewPage> {
  LiquidGlassPopoverHandle? _activeHandle;
  final GlobalKey _anchorKey = GlobalKey();
  bool _barrierDismissible = true;
  double _preferredWidth = 280;

  void _showPopover() {
    final box = _anchorKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;

    final position = box.localToGlobal(Offset.zero);
    final anchorRect = position & box.size;

    _activeHandle?.dismiss();
    _activeHandle = LiquidGlassPopover.show(
      context: context,
      anchorRect: anchorRect,
      preferredWidth: _preferredWidth,
      barrierDismissible: _barrierDismissible,
      title: 'Popover title',
      message: 'A native iOS popover. Its title and message are drawn by UIKit.',
    );
  }

  @override
  void dispose() {
    _activeHandle?.dismiss();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('LiquidGlassPopover preview'),
        actions: [ThemeModeActionButton(onThemeChanged: widget.onThemeChanged)],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Tap the button to show a popover', style: Theme.of(context).textTheme.bodyMedium),
                      const SizedBox(height: 24),
                      FilledButton.icon(
                        key: _anchorKey,
                        onPressed: () => _showPopover(),
                        icon: const Icon(Icons.info_outline_rounded),
                        label: const Text('Show Popover'),
                      ),
                    ],
                  ),
                ),
              ),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Tap outside to dismiss'),
                        value: _barrierDismissible,
                        onChanged: (v) => setState(() => _barrierDismissible = v),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Text('Width'),
                          Expanded(
                            child: Slider.adaptive(
                              min: 180,
                              max: 400,
                              value: _preferredWidth,
                              label: _preferredWidth.toStringAsFixed(0),
                              onChanged: (v) => setState(() => _preferredWidth = v),
                            ),
                          ),
                          Text(_preferredWidth.toStringAsFixed(0)),
                        ],
                      ),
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
}
