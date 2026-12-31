import SwiftUI
import UIKit

/// Strongly typed config shared by standalone and grouped buttons.
@available(iOS 26.0, *)
struct LiquidGlassButtonConfig {
  let title: String?
  let semanticLabel: String?
  let sfSymbolName: String?
  /// Decoded asset or `IconData` icon; `nil` when the icon is an SF Symbol.
  let image: UIImage?
  let width: CGFloat?
  let height: CGFloat
  let enabled: Bool
  let iconOnly: Bool
  let iconSize: CGFloat
  let foregroundColor: UIColor?
  let iconColor: UIColor?
  let labelColor: UIColor?
  let tint: UIColor?
  let imagePadding: CGFloat
  let imagePlacement: String
  let interactive: Bool
  let interaction: Bool
  let glassEffectUnionId: String?
  let glassEffectId: String?
  let badgeValue: String?
  let showBadge: Bool
  let badgeColor: UIColor?
  let badgeTextColor: UIColor?
  let badgeSize: CGFloat?
  let labelStyle: LiquidGlassLabelStyle?
  let buttonStyle: String
  let borderRadius: CGFloat?
  let contentInsets: EdgeInsets?
  let maxLines: Int?
  let borderColor: UIColor?
  let borderWidth: CGFloat

  init(_ args: LiquidGlassArguments) {
    title = args.string("title")
    semanticLabel = args.string("semanticLabel")
    sfSymbolName = args.string("sfSymbolName")
    width = args.positive("width")
    height = max(32, args.positive("height") ?? 50)
    enabled = args.bool("enabled", default: true)
    iconOnly = args.bool("iconOnly")
    iconSize = max(12, args.positive("iconSize") ?? (iconOnly ? 20 : 18))
    image = LiquidGlassImageLoader.image(from: args, size: iconSize)
    foregroundColor = args.color("foregroundColor")
    iconColor = args.color("iconColor")
    labelColor = args.color("labelColor")
    tint = args.color("tint")
    imagePadding = args.cgFloat("imagePadding") ?? 8
    imagePlacement = args.string("imagePlacement") ?? "leading"
    interactive = args.bool("interactive", default: true)
    interaction = args.bool("interaction", default: true)
    glassEffectUnionId = args.string("glassEffectUnionId")
    glassEffectId = args.string("glassEffectId")
    badgeValue = args.string("badgeValue")
    showBadge = args.bool("showBadge", default: badgeValue != nil)
    badgeColor = args.color("badgeColor")
    badgeTextColor = args.color("badgeTextColor")
    badgeSize = args.positive("badgeSize")
    labelStyle = args.labelStyle("labelStyle")
    buttonStyle = args.string("buttonStyle") ?? "prominentGlass"
    borderRadius = args.positive("borderRadius")
    let insets = ["paddingTop", "paddingLeft", "paddingBottom", "paddingRight"].map { args.cgFloat($0) }
    contentInsets =
      insets.contains { $0 != nil }
      ? EdgeInsets(top: insets[0] ?? 0, leading: insets[1] ?? 0, bottom: insets[2] ?? 0, trailing: insets[3] ?? 0)
      : nil
    maxLines = args.int("maxLines").flatMap { $0 > 0 ? $0 : nil }
    borderColor = args.color("borderColor")
    borderWidth = args.cgFloat("borderWidth") ?? 0
  }

  // MARK: Derived appearance

  var isGlass: Bool {
    ["glass", "clearGlass", "prominentGlass", "automatic"].contains(buttonStyle)
  }

  var shape: AnyShape {
    borderRadius.map { AnyShape(RoundedRectangle(cornerRadius: $0)) } ?? AnyShape(Capsule())
  }

  var glass: Glass {
    let base: Glass = buttonStyle == "clearGlass" ? .clear : .regular
    let isProminent = buttonStyle == "prominentGlass" || buttonStyle == "automatic"
    let tintColor = tint.map { Color(uiColor: $0) } ?? (isProminent ? Color.accentColor.opacity(0.25) : nil)
    return base.interactive(interactive).tint(tintColor)
  }

  /// What VoiceOver reads. An SF Symbol name is a last resort.
  var accessibilityLabel: String {
    semanticLabel ?? title ?? sfSymbolName ?? "Button"
  }

  var textColor: Color? {
    // Styles with a tinted background keep their own contrast color.
    let hasTintedBackground = ["filled", "borderedProminent", "prominentGlass"].contains(buttonStyle)
    return (labelColor ?? foregroundColor ?? (hasTintedBackground ? nil : tint)).map { Color(uiColor: $0) }
  }

  /// Next to a label the icon follows the label's color, like UIKit's
  /// `baseForegroundColor`.
  var resolvedIconColor: Color? {
    if let iconColor { return Color(uiColor: iconColor) }
    return iconOnly ? (labelColor ?? foregroundColor ?? tint).map { Color(uiColor: $0) } : textColor
  }
}
