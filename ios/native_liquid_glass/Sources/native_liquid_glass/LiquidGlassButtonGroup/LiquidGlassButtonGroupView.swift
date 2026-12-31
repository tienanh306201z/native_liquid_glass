import Flutter
import SwiftUI
import UIKit

/// Platform-view bridge for buttons that share one glass container.
@available(iOS 26.0, *)
final class LiquidGlassButtonGroupPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-button-group-view" }

  private var viewModel: LiquidGlassButtonGroupViewModel!
  private var hostingController: UIViewController!

  override func configure(_ args: LiquidGlassArguments) {
    viewModel = LiquidGlassButtonGroupViewModel(state: .init(args))
    viewModel.onPressed = { [weak self] index in
      self?.channel.invokeMethod("onButtonPressed", arguments: index)
    }
    hostingController = LiquidGlassHostingController(rootView: LiquidGlassButtonGroupSwiftUI(viewModel: viewModel))
    embedFilling(hostingController.view)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "getIntrinsicSize":
      result(hostingController.view.fittingSizePayload())
    case "updateButtons":
      viewModel.state = .init(args)
      DispatchQueue.main.async { [weak self] in
        result(self?.hostingController.view.fittingSizePayload())
      }
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}

extension UIView {
  /// The view's compressed layout size, encoded for Dart.
  fileprivate func fittingSizePayload() -> [String: Double] {
    setNeedsLayout()
    layoutIfNeeded()
    let size = systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
    return ["width": Double(size.width), "height": Double(size.height)]
  }
}
