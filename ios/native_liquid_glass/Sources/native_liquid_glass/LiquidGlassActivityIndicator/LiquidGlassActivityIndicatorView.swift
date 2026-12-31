import Flutter
import UIKit

/// Platform-view bridge for `UIActivityIndicatorView`.
@available(iOS 26.0, *)
final class LiquidGlassActivityIndicatorPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-activity-indicator-view" }

  private let indicator = UIActivityIndicatorView(style: .medium)

  override func configure(_ args: LiquidGlassArguments) {
    indicator.style = args.string("style") == "large" ? .large : .medium
    indicator.hidesWhenStopped = args.bool("hidesWhenStopped", default: true)
    applyColor(args)
    applyAnimating(args)
    embedCentered(indicator)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "setAnimating":
      applyAnimating(args)
    case "setColor":
      applyColor(args)
    default:
      return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }

  private func applyAnimating(_ args: LiquidGlassArguments) {
    if args.bool("animating", default: true) {
      indicator.startAnimating()
    } else {
      indicator.stopAnimating()
    }
  }

  private func applyColor(_ args: LiquidGlassArguments) {
    indicator.color = args.color("color")
  }
}
