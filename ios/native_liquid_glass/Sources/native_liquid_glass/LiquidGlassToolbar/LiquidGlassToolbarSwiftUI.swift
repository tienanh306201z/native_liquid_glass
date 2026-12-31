import SwiftUI
import UIKit

// MARK: - Observable ViewModel

@available(iOS 26.0, *)
final class LiquidGlassToolbarViewModel: ObservableObject {
  /// A resolved toolbar item ready to render in SwiftUI.
  ///
  /// Icon assets (PNG / IconData / SVG) are pre-decoded to `UIImage` by the
  /// platform-view layer so this struct stays free of decoding concerns.
  struct Item: Identifiable {
    enum Kind {
      case sfSymbol(String)
      case image(UIImage)
      case textOnly
      case flexibleSpacer
      case fixedSpacer(width: CGFloat)
    }

    let id: String
    let kind: Kind
    let label: String?
    let enabled: Bool
    let iconPointSize: CGFloat
    let tintColor: UIColor?
  }

  @Published var items: [Item] = []
  @Published var iconSymbolWeight: Font.Weight = .regular
  @Published var labelStyle: LiquidGlassLabelStyle?
  /// Horizontal gap between adjacent items, in points. Applied per-item
  /// as `itemSpacing / 2` of horizontal padding so the total gap between
  /// adjacent items equals `itemSpacing`.
  @Published var itemSpacing: CGFloat = 8
  /// Padding applied inside each glass capsule — grows the pill around
  /// its items instead of inserting an outer margin around the widget.
  @Published var capsulePadding: EdgeInsets = EdgeInsets()
  /// Optional stroked border color for each capsule. Width is
  /// `capsuleBorderWidth`; a zero width disables the stroke.
  @Published var capsuleBorderColor: UIColor? = nil
  @Published var capsuleBorderWidth: CGFloat = 0

  var onItemTapped: ((String) -> Void)?

  func apply(_ args: LiquidGlassArguments) {
    items = args.list("items").enumerated().map { Self.makeItem($0.element, index: $0.offset) }
    iconSymbolWeight = Self.symbolWeight(args.string("iconWeight"))
    labelStyle = args.labelStyle("labelStyle")
    itemSpacing = args.cgFloat("itemSpacing") ?? 8
    capsulePadding = EdgeInsets(
      top: args.cgFloat("paddingTop") ?? 0,
      leading: args.cgFloat("paddingLeft") ?? 0,
      bottom: args.cgFloat("paddingBottom") ?? 0,
      trailing: args.cgFloat("paddingRight") ?? 0
    )
    capsuleBorderColor = args.color("borderColor")
    capsuleBorderWidth = args.cgFloat("borderWidth") ?? 0
  }

  private static func makeItem(_ args: LiquidGlassArguments, index: Int) -> Item {
    if args.bool("spacer") {
      return Item(
        id: "__spacer_\(index)__",
        kind: args.bool("flexible", default: true) ? .flexibleSpacer : .fixedSpacer(width: args.cgFloat("width") ?? 16),
        label: nil, enabled: true, iconPointSize: 0, tintColor: nil
      )
    }
    let kind: Item.Kind
    var pointSize = args.positive("iconSize")
    if let symbol = args.string("sfSymbol") {
      pointSize = pointSize ?? 20
      kind = .sfSymbol(symbol)
    } else if let image = LiquidGlassImageLoader.image(from: args, size: pointSize ?? 24) {
      pointSize = pointSize ?? 24
      kind = .image(image)
    } else {
      kind = .textOnly
    }
    return Item(
      id: args.raw["id"] as? String ?? "",
      kind: kind,
      label: args.string("label"),
      enabled: args.bool("enabled", default: true),
      iconPointSize: pointSize ?? 0,
      tintColor: args.color("tintColor")
    )
  }

  private static func symbolWeight(_ name: String?) -> Font.Weight {
    switch name {
    case "ultraLight": return .ultraLight
    case "thin": return .thin
    case "light": return .light
    case "medium": return .medium
    case "semibold": return .semibold
    case "bold": return .bold
    case "heavy": return .heavy
    case "black": return .black
    default: return .regular
    }
  }
}

// MARK: - Group splitting

@available(iOS 26.0, *)
fileprivate enum ToolbarGroup: Identifiable {
  case items(id: Int, [LiquidGlassToolbarViewModel.Item])
  case flexibleSpacer(id: Int)
  case fixedSpacer(id: Int, width: CGFloat)

  var id: Int {
    switch self {
    case .items(let id, _): return id
    case .flexibleSpacer(let id): return id
    case .fixedSpacer(let id, _): return id
    }
  }
}

/// Splits a flat item list on each spacer into separate capsule groups.
///
/// Both flexible and fixed `LiquidGlassToolbarSpacer`s split the toolbar
/// into independent glass capsules — the `flexible` flag only controls
/// whether the *gap* between those capsules is variable (`Spacer()`) or
/// a fixed width. This matches the iOS 26 split-toolbar pattern you see
/// in e.g. Mail / Safari, where each capsule is a distinct floating pill.
@available(iOS 26.0, *)
fileprivate func splitIntoGroups(
  _ items: [LiquidGlassToolbarViewModel.Item]
) -> [ToolbarGroup] {
  var groups: [ToolbarGroup] = []
  var buffer: [LiquidGlassToolbarViewModel.Item] = []
  var nextId = 0

  func flushBuffer() {
    if !buffer.isEmpty {
      groups.append(.items(id: nextId, buffer))
      nextId += 1
      buffer = []
    }
  }

  for item in items {
    switch item.kind {
    case .flexibleSpacer:
      flushBuffer()
      groups.append(.flexibleSpacer(id: nextId))
      nextId += 1
    case .fixedSpacer(let width):
      flushBuffer()
      groups.append(.fixedSpacer(id: nextId, width: width))
      nextId += 1
    default:
      buffer.append(item)
    }
  }
  flushBuffer()
  return groups
}

// MARK: - SwiftUI Root View

/// iOS 26+ Liquid Glass toolbar rendered as a SwiftUI `HStack` of one or
/// more glass capsules split on flexible spacers.
///
/// The whole bar fills its hosting view, so the `SizedBox(height:)`
/// supplied from Flutter directly controls the visible glass bar height.
@available(iOS 26.0, *)
struct LiquidGlassToolbarSwiftUIView: View {
  @ObservedObject var viewModel: LiquidGlassToolbarViewModel

  var body: some View {
    GeometryReader { geometry in
      // A platform view is created before Flutter has committed its final
      // layout, so the first geometry pass can run at a zero / degenerate
      // size. `capsuleHeight` is fed straight from `geometry.size.height`,
      // so drawing at that point produces zero-height capsules that read
      // as a clipped bar until layout settles. Skip the draw until the
      // size is usable — same guard as `LiquidGlassContainerSwiftUIView`.
      if geometry.size.width > 0, geometry.size.height > 0 {
        toolbarBody(in: geometry.size)
      }
    }
  }

  @ViewBuilder
  private func toolbarBody(in size: CGSize) -> some View {
    // Deliberately no `GlassEffectContainer` wrapper: each
    // `ToolbarGroupCapsule` renders its own `.glassEffect(...)`
    // independently, and the toolbar doesn't participate in
    // `glassEffectUnion(id:)` / `glassEffectID(_:)`. Wrapping all
    // capsules in a single `GlassEffectContainer(spacing: 0)` made
    // Apple's Liquid Glass merge pipeline collapse multiple sibling
    // capsule shapes into one fused material, which visually clipped
    // the leading capsule's pill out of the composite when groups
    // were separated by a `Spacer`.
    HStack(spacing: 0) {
      ForEach(splitIntoGroups(viewModel.items)) { group in
        switch group {
        case .flexibleSpacer:
          Spacer(minLength: 0)
        case .fixedSpacer(_, let width):
          Spacer().frame(width: width)
        case .items(_, let groupItems):
          ToolbarGroupCapsule(
            items: groupItems,
            iconSymbolWeight: viewModel.iconSymbolWeight,
            labelStyle: viewModel.labelStyle,
            itemSpacing: viewModel.itemSpacing,
            capsulePadding: viewModel.capsulePadding,
            capsuleHeight: size.height,
            borderColor: viewModel.capsuleBorderColor,
            borderWidth: viewModel.capsuleBorderWidth,
            onItemTapped: { id in viewModel.onItemTapped?(id) }
          )
        }
      }
    }
    .frame(width: size.width, height: size.height)
  }
}

// MARK: - Group Capsule

/// A single glass capsule containing one run of toolbar items.
///
/// Uses Apple's native `Glass.regular.interactive()` so the press
/// feedback matches `LiquidGlassButton` exactly — the iOS 26 Liquid
/// Glass system handles the spring-out + tint on press internally. No
/// manual gesture / scale / spring is layered on top.
@available(iOS 26.0, *)
fileprivate struct ToolbarGroupCapsule: View {
  let items: [LiquidGlassToolbarViewModel.Item]
  let iconSymbolWeight: Font.Weight
  let labelStyle: LiquidGlassLabelStyle?
  let itemSpacing: CGFloat
  /// Padding applied *inside* this capsule — grows the glass pill so
  /// items have breathing room between themselves and the capsule edge.
  let capsulePadding: EdgeInsets
  /// Explicit capsule height from the Flutter-supplied `widget.height`,
  /// so the glass pill snaps to exactly that height instead of relying
  /// on `.frame(maxHeight: .infinity)` (which doesn't force the full
  /// height through every SwiftUI layout path).
  let capsuleHeight: CGFloat
  /// Optional stroked border color/width, applied on top of the glass
  /// material and following the capsule shape.
  let borderColor: UIColor?
  let borderWidth: CGFloat
  let onItemTapped: (String) -> Void

  var body: some View {
    // Each capsule owns its own `GlassEffectContainer` so
    // `Glass.regular.interactive()` gets the compositing context it
    // needs to render fully. Wrapping all capsules in a *single*
    // shared container merged sibling pills into one fused surface and
    // clipped the leading one; wrapping zero made the interactive
    // material under-render. Per-capsule containment gives each pill
    // a full, independent glass surface with no cross-capsule merge.
    GlassEffectContainer(spacing: 0) {
      HStack(spacing: 0) {
        ForEach(Array(items.enumerated()), id: \.offset) { _, item in
          itemView(for: item)
        }
      }
      .padding(capsulePadding)
      .frame(height: capsuleHeight)
      .glassEffect(.regular.interactive(), in: Capsule())
      .overlay { borderOverlay }
    }
  }

  /// Strokes the capsule shape with the configured border color/width
  /// on top of the glass material. No-op when unset or zero-width.
  @ViewBuilder
  private var borderOverlay: some View {
    if borderWidth > 0, let color = borderColor {
      Capsule()
        .stroke(Color(uiColor: color), lineWidth: borderWidth)
        .allowsHitTesting(false)
    }
  }

  // MARK: Item rendering

  @ViewBuilder
  private func itemView(for item: LiquidGlassToolbarViewModel.Item) -> some View {
    switch item.kind {
    case .fixedSpacer(let width):
      Spacer().frame(width: width)
    case .flexibleSpacer:
      // Flexible spacers are consumed during group splitting and never
      // reach a group capsule.
      EmptyView()
    default:
      Button(action: { onItemTapped(item.id) }) {
        itemContent(for: item)
          // Items size to their content. The only horizontal contribution
          // is `.padding(.horizontal, itemSpacing / 2)` so `itemSpacing`
          // is the *only* knob controlling gaps between items — no hidden
          // 44pt minimum-width floor fighting `itemSpacing: 0`.
          // Vertical follows the capsule height set on the parent.
          .frame(maxHeight: .infinity)
          .padding(.horizontal, itemSpacing / 2)
          .contentShape(Rectangle())
      }
      .disabled(!item.enabled)
      .buttonStyle(ToolbarItemButtonStyle())
      .accessibilityLabel(item.label ?? item.id)
    }
  }

  @ViewBuilder
  private func itemContent(for item: LiquidGlassToolbarViewModel.Item) -> some View {
    // Apply `foregroundStyle` directly to the visible element. `.tint` on a
    // `Button` doesn't propagate through the `ToolbarItemButtonStyle`
    // (which only returns `configuration.label`), so per-item tint has to
    // be painted on the Image/Text itself.
    let tint = item.tintColor.map { Color(uiColor: $0) }
    switch item.kind {
    case .sfSymbol(let name):
      Image(systemName: name)
        .font(.system(size: item.iconPointSize, weight: iconSymbolWeight))
        .applyForegroundIfPresent(tint)
    case .image(let uiImage):
      Image(uiImage: uiImage)
        .renderingMode(.template)
        .resizable()
        .scaledToFit()
        .frame(width: item.iconPointSize, height: item.iconPointSize)
        .applyForegroundIfPresent(tint)
    case .textOnly:
      Text(item.label ?? item.id)
        .font(labelStyle?.swiftUIFont() ?? .body)
        .kerning(labelStyle?.letterSpacing ?? 0)
        .applyForegroundIfPresent(tint)
    case .flexibleSpacer, .fixedSpacer:
      EmptyView()
    }
  }
}

// MARK: - Button style

/// Suppresses SwiftUI's default button highlight so the capsule's spring
/// scale is the only visual press feedback.
@available(iOS 26.0, *)
fileprivate struct ToolbarItemButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
  }
}

// MARK: - Helpers

@available(iOS 26.0, *)
extension View {
  /// Applies `.foregroundStyle(color)` only when a non-nil color is
  /// supplied so that items without an override inherit the ambient
  /// foreground color from the host.
  @ViewBuilder
  fileprivate func applyForegroundIfPresent(_ color: Color?) -> some View {
    if let color {
      self.foregroundStyle(color)
    } else {
      self
    }
  }
}
