import Flutter
import UIKit

/// Platform-view bridge for `UIProgressView`.
@available(iOS 26.0, *)
final class LiquidGlassProgressViewPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-progress-view" }

  private let progressView = UIProgressView(progressViewStyle: .default)

  override func configure(_ args: LiquidGlassArguments) {
    progressView.progress = Float(args.double("progress") ?? 0)
    applyColors(args)
    embedHorizontally(progressView, inset: 0)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "setProgress":
      progressView.setProgress(Float(args.double("progress") ?? 0), animated: false)
    case "setColors":
      applyColors(args)
    default:
      return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }

  private func applyColors(_ args: LiquidGlassArguments) {
    progressView.progressTintColor = args.color("progressTintColor")
    progressView.trackTintColor = args.color("trackTintColor")
  }
}
