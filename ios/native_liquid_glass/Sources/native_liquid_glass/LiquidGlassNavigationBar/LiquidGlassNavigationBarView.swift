import Flutter
import UIKit

/// Platform-view bridge for `UINavigationBar`.
@available(iOS 26.0, *)
final class LiquidGlassNavigationBarPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-navigation-bar-view" }

  private let navigationBar = UINavigationBar()
  private let item = UINavigationItem()
  private var tintColor: UIColor?

  override func configure(_ args: LiquidGlassArguments) {
    applyBrightness(args)
    let usesLargeTitle = args.bool("largeTitle")
    navigationBar.prefersLargeTitles = usesLargeTitle
    item.largeTitleDisplayMode = usesLargeTitle ? .always : .never
    applyTitle(args)
    applyStyle(args)
    applyItems(args)
    navigationBar.items = [item]
    embedFilling(navigationBar)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "setTitle":
      applyTitle(args)
    case "setStyle":
      applyStyle(args)
    case "setItems":
      applyItems(args)
    case "setBrightness":
      applyBrightness(args)
    default:
      return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }

  private func applyTitle(_ args: LiquidGlassArguments) {
    item.title = args.raw["title"] as? String
    item.subtitle = args.string("subtitle")
  }

  /// Pins the bar to the Flutter app's brightness instead of the device's.
  /// Set on both views so a Flutter push/pop, which detaches and reattaches the
  /// platform view, cannot re-resolve it.
  private func applyBrightness(_ args: LiquidGlassArguments) {
    let style = args.interfaceStyle("brightness")
    containerView.overrideUserInterfaceStyle = style
    navigationBar.overrideUserInterfaceStyle = style
  }

  /// Always rebuilt from the system default, so clearing a property in Dart
  /// restores the stock look.
  private func applyStyle(_ args: LiquidGlassArguments) {
    tintColor = args.color("tintColor")
    navigationBar.tintColor = tintColor
    let items = (item.leftBarButtonItems ?? []) + (item.rightBarButtonItems ?? [])
    items.forEach { $0.tintColor = tintColor }

    let background = args.color("backgroundColor")
    let titleStyle = args.labelStyle("titleStyle")
    guard background != nil || titleStyle != nil else {
      navigationBar.standardAppearance = UINavigationBarAppearance()
      navigationBar.scrollEdgeAppearance = nil
      return
    }
    let appearance = UINavigationBarAppearance()
    if let background { appearance.backgroundColor = background }
    if let titleStyle {
      appearance.titleTextAttributes = titleStyle.attributes()
      if navigationBar.prefersLargeTitles {
        appearance.largeTitleTextAttributes = titleStyle.attributes(defaultSize: 34)
      }
    }
    navigationBar.standardAppearance = appearance
    navigationBar.scrollEdgeAppearance = appearance
  }

  // MARK: Items

  private func applyItems(_ args: LiquidGlassArguments) {
    item.leftBarButtonItems = args.list("leadingItems").map { makeItem($0) }
    // UIKit lays right items out from the trailing edge inwards.
    item.rightBarButtonItems = args.list("trailingItems").map { makeItem($0) }
  }

  private func makeItem(_ args: LiquidGlassArguments) -> UIBarButtonItem {
    let id = args.raw["id"] as? String ?? ""
    let label = args.string("label")
    let image = icon(args)
    let action = UIAction(title: image == nil ? label ?? id : "", image: image) { [weak self] _ in
      self?.channel.invokeMethod("itemTapped", arguments: id)
    }
    let barItem = UIBarButtonItem(primaryAction: action)
    barItem.accessibilityLabel = args.string("semanticLabel") ?? label
    barItem.accessibilityIdentifier = id
    // Glass bar items do not inherit the bar's tint, so each needs its own.
    barItem.tintColor = tintColor
    barItem.isEnabled = args.bool("enabled", default: true)
    if args.bool("isProminent") { barItem.style = .prominent }
    // Flutter creates and calls platform views on the main thread.
    MainActor.assumeIsolated {
      if let badge = args.string("badgeValue") {
        barItem.badge = .string(badge)
      } else if args.bool("showBadge") {
        barItem.badge = .indicator()
      }
    }
    return barItem
  }

  private func icon(_ args: LiquidGlassArguments) -> UIImage? {
    let size = args.positive("iconSize")
    if let symbol = args.string("sfSymbol") {
      let configuration = size.map { UIImage.SymbolConfiguration(pointSize: $0, weight: .regular) }
      return UIImage(systemName: symbol, withConfiguration: configuration)
    }
    return LiquidGlassImageLoader.image(from: args, size: size ?? 22)
  }
}
