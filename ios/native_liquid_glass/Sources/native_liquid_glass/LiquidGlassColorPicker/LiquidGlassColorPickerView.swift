import Flutter
import UIKit

/// Platform-view bridge for `UIColorWell`, which opens the system color picker
/// when tapped.
@available(iOS 26.0, *)
final class LiquidGlassColorPickerPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-color-picker-view" }

  private let colorWell = UIColorWell()

  override func configure(_ args: LiquidGlassArguments) {
    colorWell.selectedColor = args.color("color")
    applyOptions(args)
    colorWell.addTarget(self, action: #selector(colorChanged), for: .valueChanged)
    embedFilling(colorWell)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "setColor":
      colorWell.selectedColor = args.color("color")
    case "setOptions":
      applyOptions(args)
    default:
      return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }

  private func applyOptions(_ args: LiquidGlassArguments) {
    colorWell.title = args.string("title")
    colorWell.supportsAlpha = args.bool("supportsAlpha", default: true)
  }

  @objc private func colorChanged() {
    guard let color = colorWell.selectedColor else { return }
    channel.invokeMethod("colorChanged", arguments: color.argb)
  }
}
