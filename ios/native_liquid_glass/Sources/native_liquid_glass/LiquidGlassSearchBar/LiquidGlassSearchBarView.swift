import Flutter
import SwiftUI
import UIKit

/// Platform-view bridge for the expandable glass search bar.
@available(iOS 26.0, *)
final class LiquidGlassSearchBarPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-search-bar-view" }

  private let viewModel = LiquidGlassSearchBarViewModel()
  private var hostingController: UIViewController!

  override func configure(_ args: LiquidGlassArguments) {
    viewModel.expandable = args.bool("expandable", default: true)
    viewModel.isExpanded = args.bool("initiallyExpanded") || !viewModel.expandable
    applyStyle(args)

    viewModel.onTextChanged = { [weak self] in self?.channel.invokeMethod("onChanged", arguments: $0) }
    viewModel.onSubmitted = { [weak self] in self?.channel.invokeMethod("onSubmitted", arguments: $0) }
    viewModel.onExpandStateChanged = { [weak self] in
      self?.channel.invokeMethod("onExpandStateChanged", arguments: $0)
    }
    viewModel.onCancelTapped = { [weak self] in self?.channel.invokeMethod("onCancel", arguments: nil) }

    hostingController = LiquidGlassHostingController(rootView: LiquidGlassSearchBarSwiftUI(viewModel: viewModel))
    embedFilling(hostingController.view)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "expand": viewModel.expand()
    case "collapse": viewModel.collapse()
    case "clear": viewModel.clearText()
    case "setText": viewModel.setText(args.raw["text"] as? String ?? "")
    case "focus": viewModel.requestFocus()
    case "unfocus": viewModel.resignFocus()
    case "setStyle": applyStyle(args)
    default: return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }

  private func applyStyle(_ args: LiquidGlassArguments) {
    func color(_ key: String) -> Color? { args.color(key).map { Color(uiColor: $0) } }
    viewModel.placeholder = args.string("placeholder") ?? "Search"
    viewModel.showCancelButton = args.bool("showCancelButton", default: true)
    viewModel.cancelText = args.string("cancelText") ?? "Cancel"
    viewModel.expandedHeight = args.cgFloat("expandedHeight") ?? 44
    viewModel.tint = color("tint")
    viewModel.textColor = color("textColor")
    viewModel.placeholderColor = color("placeholderColor")
    viewModel.cancelButtonColor = color("cancelButtonColor")
    viewModel.iconColor = color("iconColor")
    viewModel.borderRadius = args.positive("borderRadius")
    viewModel.interactive = args.bool("interactive", default: true)
    let textStyle = args.labelStyle("textStyle")
    viewModel.textFont = textStyle?.swiftUIFont(defaultSize: 16)
    viewModel.textLetterSpacing = textStyle?.letterSpacing
  }
}
