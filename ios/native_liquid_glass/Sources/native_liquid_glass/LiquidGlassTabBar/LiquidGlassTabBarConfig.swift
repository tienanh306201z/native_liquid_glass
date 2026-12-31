import UIKit

/// Typed form of the creation params sent by `LiquidGlassTabBar`.
@available(iOS 26.0, *)
struct LiquidGlassTabBarConfig {
  struct TabItem {
    let label: String
    let image: UIImage?
    let selectedImage: UIImage?
    let badgeColor: UIColor?
    let badgeTextColor: UIColor?
    let selectedItemColor: UIColor?

    init(_ args: LiquidGlassArguments, barIconSize: CGFloat?) {
      let size = args.positive("iconSize") ?? barIconSize
      label = args.raw["label"] as? String ?? ""
      let base = Self.image(args, prefix: "", symbol: args.string("sfSymbolName"), size: size)
      image = base ?? UIImage(systemName: "circle")
      selectedImage =
        Self.image(args, prefix: "selected", symbol: args.string("selectedSfSymbolName"), size: size) ?? image
      badgeColor = args.color("badgeColor")
      badgeTextColor = args.color("badgeTextColor")
      selectedItemColor = args.color("selectedItemColor")
    }

    private static func image(
      _ args: LiquidGlassArguments, prefix: String, symbol: String?, size: CGFloat?
    ) -> UIImage? {
      if let image = LiquidGlassImageLoader.image(from: args, size: size ?? 25, prefix: prefix) { return image }
      return symbol.flatMap {
        UIImage(systemName: $0, withConfiguration: size.map { UIImage.SymbolConfiguration(pointSize: $0) })
      }
    }
  }

  /// Content of the bar's bottom accessory.
  struct Accessory {
    struct Action {
      let id: String
      let image: UIImage?
      let label: String?
    }

    let title: String
    let subtitle: String?
    let image: UIImage?
    let actions: [Action]

    init?(_ args: LiquidGlassArguments) {
      guard let title = args.string("title") else { return nil }
      self.title = title
      subtitle = args.string("subtitle")
      image = Self.icon(args, size: 22)
      actions = args.list("actions").map {
        Action(id: $0.raw["id"] as? String ?? "", image: Self.icon($0, size: 18), label: $0.string("label"))
      }
    }

    private static func icon(_ args: LiquidGlassArguments, size: CGFloat) -> UIImage? {
      args.string("sfSymbolName").flatMap {
        UIImage(systemName: $0, withConfiguration: UIImage.SymbolConfiguration(pointSize: size))
      } ?? LiquidGlassImageLoader.image(from: args, size: size)
    }
  }

  let tabs: [TabItem]
  let actionButton: TabItem?
  let accessory: Accessory?
  let currentIndex: Int
  let showLabels: Bool
  let selectedItemColor: UIColor?
  let labelStyle: LiquidGlassLabelStyle?
  let itemPositioning: UITabBar.ItemPositioning
  let itemSpacing: CGFloat?
  let itemWidth: CGFloat?
  /// Empty space above the bar for glass effects to spill into.
  let glassOverflow: CGFloat
  let userInterfaceStyle: UIUserInterfaceStyle

  /// UIKit ignores per-item badge colors, so they are applied to the whole bar:
  /// the first item that defines one wins, `nil` keeps the system default.
  let badgeColor: UIColor?
  let badgeTextColor: UIColor?

  init(arguments: [String: Any]?) {
    let args = LiquidGlassArguments(arguments)
    let iconSize = args.positive("iconSize")
    tabs = args.list("tabs").map { TabItem($0, barIconSize: iconSize) }
    actionButton = (args.raw["actionButton"] as? [String: Any]).map {
      TabItem(LiquidGlassArguments($0), barIconSize: iconSize)
    }
    accessory = Accessory(LiquidGlassArguments(args.raw["accessory"]))
    currentIndex = min(max(0, args.int("index") ?? 0), max(tabs.count - 1, 0))
    showLabels = args.bool("showLabels", default: true)
    selectedItemColor = args.color("selectedItemColor")
    labelStyle = args.labelStyle("labelStyle")
    switch args.string("itemPositioning") {
    case "fill": itemPositioning = .fill
    case "centered": itemPositioning = .centered
    default: itemPositioning = .automatic
    }
    itemSpacing = args.cgFloat("itemSpacing")
    itemWidth = args.cgFloat("itemWidth")
    glassOverflow = max(0, args.cgFloat("glassOverflow") ?? 0)
    userInterfaceStyle = args.interfaceStyle("brightness")

    let items = tabs + (actionButton.map { [$0] } ?? [])
    badgeColor = items.lazy.compactMap(\.badgeColor).first
    badgeTextColor = items.lazy.compactMap(\.badgeTextColor).first
  }

  /// Non-empty for a text badge, empty for a dot, `nil` for none.
  static func badgeValue(_ args: LiquidGlassArguments) -> String? {
    args.string("badgeValue") ?? (args.bool("showBadge") ? "" : nil)
  }
}
