import Flutter
import SwiftUI
import UIKit

/// Platform-view bridge for a standalone button.
@available(iOS 26.0, *)
final class LiquidGlassButtonPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-button-view" }

  private var viewModel: LiquidGlassButtonViewModel!
  private var hostingController: LiquidGlassHostingController<LiquidGlassButtonRootView>!

  override func configure(_ args: LiquidGlassArguments) {
    viewModel = LiquidGlassButtonViewModel(config: LiquidGlassButtonConfig(args))
    viewModel.onPressed = { [weak self] in
      self?.channel.invokeMethod("onPressed", arguments: nil)
    }
    hostingController = LiquidGlassHostingController(rootView: LiquidGlassButtonRootView(viewModel: viewModel))
    embedFilling(hostingController.view)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "getIntrinsicSize":
      result(idealSizePayload)
    case "updateConfig":
      viewModel.config = LiquidGlassButtonConfig(args)
      // SwiftUI applies the change on the next run-loop turn.
      DispatchQueue.main.async { [weak self] in
        result(self?.idealSizePayload)
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  /// The size the button wants when nothing constrains it. Measuring at the
  /// smallest possible size instead would squeeze the label out.
  private var idealSizePayload: [String: Double] {
    let unbounded = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
    let size = hostingController.sizeThatFits(in: unbounded)
    return ["width": Double(size.width.rounded(.up)), "height": Double(size.height.rounded(.up))]
  }
}
