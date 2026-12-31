import Flutter
import SwiftUI
import UIKit

/// Platform-view bridge for the glass toolbar.
///
/// Drawn in SwiftUI rather than with `UIToolbar`, whose bar height is fixed: the
/// capsules take the height Flutter asks for.
@available(iOS 26.0, *)
final class LiquidGlassToolbarPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-toolbar-view" }

  private let viewModel = LiquidGlassToolbarViewModel()
  private var hostingController: UIViewController!

  override func configure(_ args: LiquidGlassArguments) {
    viewModel.onItemTapped = { [weak self] id in
      self?.channel.invokeMethod("itemTapped", arguments: id)
    }
    viewModel.apply(args)
    hostingController = LiquidGlassHostingController(rootView: LiquidGlassToolbarSwiftUIView(viewModel: viewModel))
    embedFilling(hostingController.view)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    guard method == "updateToolbar" else { return result(FlutterMethodNotImplemented) }
    viewModel.apply(args)
    result(nil)
  }
}
