import Flutter
import UIKit

/// Platform-view bridge for a `UIButton` that opens a `UIMenu`.
@available(iOS 26.0, *)
final class LiquidGlassMenuPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-menu-view" }

  private let button = UIButton(type: .system)

  override func configure(_ args: LiquidGlassArguments) {
    button.showsMenuAsPrimaryAction = true
    apply(args)
    embedCentered(button)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "updateMenu":
      apply(args)
      result(sizePayload)
    case "getIntrinsicSize":
      result(sizePayload)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private var sizePayload: [String: Double] {
    let size = button.intrinsicContentSize
    return ["width": Double(size.width), "height": Double(size.height)]
  }

  // MARK: Trigger

  private func apply(_ args: LiquidGlassArguments) {
    let label = args.string("label")
    let symbol = args.string("sfSymbol") ?? (label == nil ? "ellipsis" : nil)
    let color = args.color("color")

    var configuration: UIButton.Configuration
    switch args.string("style") {
    case "glass": configuration = .glass()
    case "prominentGlass": configuration = .prominentGlass()
    default: configuration = .plain()
    }
    if let label {
      var title = AttributedString(label)
      if let style = args.labelStyle("labelStyle") {
        title.mergeAttributes(AttributeContainer(style.attributes(defaultSize: 16)))
      }
      configuration.attributedTitle = title
      configuration.imagePadding = 8
    }
    configuration.image = symbol.flatMap { UIImage(systemName: $0) }
    if let size = args.positive("iconSize") {
      configuration.preferredSymbolConfigurationForImage = .init(pointSize: size, weight: .semibold)
    }
    configuration.cornerStyle = .capsule
    button.configuration = configuration
    button.tintColor = color
    button.accessibilityLabel = args.string("semanticLabel")
    button.menu = UIMenu(title: args.string("menuTitle") ?? "", children: elements(args.list("items")))
  }

  // MARK: Items

  private func elements(_ items: [LiquidGlassArguments]) -> [UIMenuElement] {
    items.compactMap { item in
      guard let id = item.raw["id"] as? String, let title = item.raw["title"] as? String else { return nil }
      let image = item.string("sfSymbol").flatMap { UIImage(systemName: $0) }

      let children = item.list("children")
      if !children.isEmpty {
        let menu = UIMenu(
          title: title,
          image: image,
          options: item.bool("isInline") ? .displayInline : [],
          children: elements(children)
        )
        menu.subtitle = item.string("subtitle")
        return menu
      }

      var attributes: UIMenuElement.Attributes = []
      if item.bool("isDestructive") { attributes.insert(.destructive) }
      if item.bool("isDisabled") { attributes.insert(.disabled) }
      return UIAction(
        title: title,
        subtitle: item.string("subtitle"),
        image: image,
        attributes: attributes,
        state: item.bool("isChecked") ? .on : .off
      ) { [weak self] _ in
        self?.channel.invokeMethod("itemSelected", arguments: id)
      }
    }
  }
}
