import Flutter
import UIKit

/// Platform-view bridge for a single `LiquidGlassContainer`.
@available(iOS 26.0, *)
final class LiquidGlassContainerPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-container-view" }

  private let shapeView = LiquidGlassShapeView()

  override func configure(_ args: LiquidGlassArguments) {
    shapeView.apply(args, animated: false)
    embedFilling(shapeView)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "updateConfig":
      shapeView.apply(args, animated: args.bool("animated"))
    case "setPressed":
      shapeView.setPressed(args.bool("pressed"))
    default:
      return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }
}
