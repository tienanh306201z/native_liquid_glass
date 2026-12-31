import Flutter
import UIKit

/// Platform-view bridge for `UISwitch`.
@available(iOS 26.0, *)
final class LiquidGlassTogglePlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-toggle-view" }

  private let toggle = UISwitch()

  override func configure(_ args: LiquidGlassArguments) {
    toggle.isOn = args.bool("value")
    toggle.isEnabled = args.bool("enabled", default: true)
    toggle.onTintColor = args.color("color")
    toggle.accessibilityLabel = args.string("semanticLabel")
    toggle.addTarget(self, action: #selector(valueChanged), for: .valueChanged)
    embedCentered(toggle)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "setValue":
      toggle.setOn(args.bool("value"), animated: args.bool("animated", default: true))
    case "setEnabled":
      toggle.isEnabled = args.bool("enabled", default: true)
    case "setColor":
      toggle.onTintColor = args.color("color")
    case "setSemanticLabel":
      toggle.accessibilityLabel = args.string("semanticLabel")
    default:
      return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }

  @objc private func valueChanged() {
    channel.invokeMethod("valueChanged", arguments: toggle.isOn)
  }
}
