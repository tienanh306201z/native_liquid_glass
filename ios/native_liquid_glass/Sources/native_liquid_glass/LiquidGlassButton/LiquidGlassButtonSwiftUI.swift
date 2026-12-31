import SwiftUI
import UIKit

// MARK: - View model

@available(iOS 26.0, *)
final class LiquidGlassButtonViewModel: ObservableObject {
  @Published var config: LiquidGlassButtonConfig
  var onPressed: (() -> Void)?

  init(config: LiquidGlassButtonConfig) {
    self.config = config
  }
}

// MARK: - Root view of a standalone button

@available(iOS 26.0, *)
struct LiquidGlassButtonRootView: View {
  @ObservedObject var viewModel: LiquidGlassButtonViewModel
  @Namespace private var namespace

  var body: some View {
    LiquidGlassButtonContent(
      config: viewModel.config,
      defaultPadding: viewModel.config.iconOnly
        ? EdgeInsets() : EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16),
      isGrouped: false,
      namespace: namespace,
      action: { viewModel.onPressed?() }
    )
  }
}

// MARK: - Button

/// A button with its badge. Used standalone and inside a button group.
@available(iOS 26.0, *)
struct LiquidGlassButtonContent: View {
  let config: LiquidGlassButtonConfig
  let defaultPadding: EdgeInsets
  /// Grouped buttons share the group's `GlassEffectContainer`.
  let isGrouped: Bool
  let namespace: Namespace.ID
  let action: () -> Void

  var body: some View {
    ZStack(alignment: .topTrailing) {
      if !config.isGlass {
        standardButton
      } else if isGrouped {
        glassButton
      } else {
        GlassEffectContainer(spacing: 0) { glassButton }
      }
      if config.showBadge { LiquidGlassButtonBadge(config: config) }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(config.accessibilityLabel)
    .accessibilityValue(config.badgeValue ?? "")
    .accessibilityAddTraits(.isButton)
    .disabled(!config.enabled)
  }

  private var glassButton: some View {
    Button(action: action) {
      LiquidGlassButtonLabel(config: config)
        .padding(config.contentInsets ?? defaultPadding)
        .frame(width: config.width, height: config.height)
        .contentShape(config.shape)
        .glassEffect(config.glass, in: config.shape)
        .overlay { border }
        .applyLiquidGlassEffectModifiers(
          unionId: config.glassEffectUnionId,
          id: config.glassEffectId,
          namespace: namespace
        )
    }
    .buttonStyle(LiquidGlassNoHighlightButtonStyle())
    .allowsHitTesting(config.interaction)
  }

  @ViewBuilder
  private var border: some View {
    if config.borderWidth > 0, let color = config.borderColor {
      config.shape
        .stroke(Color(uiColor: color), lineWidth: config.borderWidth)
        .allowsHitTesting(false)
    }
  }

  // MARK: Non-glass styles

  private var standardButton: some View {
    let tint = (config.tint ?? config.foregroundColor).map { Color(uiColor: $0) }
    // The system styles add their own padding on top of explicit insets.
    let button = Button(action: action) {
      LiquidGlassButtonLabel(config: config).padding(config.contentInsets ?? EdgeInsets())
    }
    return Group {
      switch config.buttonStyle {
      case "plain":
        button.buttonStyle(.plain)
      case "gray":
        button.buttonStyle(.bordered).tint(Color(.systemGray))
      case "filled", "borderedProminent":
        button.buttonStyle(.borderedProminent).tint(tint)
      default:
        button.buttonStyle(.bordered).tint(tint)
      }
    }
    .allowsHitTesting(config.interaction)
    .frame(width: config.width, height: config.height)
    .clipShape(config.shape)
  }
}

// MARK: - Label

@available(iOS 26.0, *)
struct LiquidGlassButtonLabel: View {
  let config: LiquidGlassButtonConfig

  var body: some View {
    if config.iconOnly {
      icon
    } else {
      switch config.imagePlacement {
      case "trailing": HStack(spacing: config.imagePadding) { text; icon }
      case "top": VStack(spacing: config.imagePadding) { icon; text }
      case "bottom": VStack(spacing: config.imagePadding) { text; icon }
      default: HStack(spacing: config.imagePadding) { icon; text }
      }
    }
  }

  @ViewBuilder
  private var icon: some View {
    if let image = config.image {
      Image(uiImage: image)
        .foregroundColor(config.resolvedIconColor)
    } else if let symbol = config.sfSymbolName {
      Image(systemName: symbol)
        .font(.system(size: config.iconSize, weight: .semibold))
        .foregroundColor(config.resolvedIconColor)
    }
  }

  private var text: some View {
    Text(config.title ?? "Button")
      .lineLimit(config.maxLines)
      .multilineTextAlignment(.leading)
      .font(config.labelStyle?.swiftUIFont())
      .kerning(config.labelStyle?.letterSpacing ?? 0)
      .foregroundColor(config.textColor)
  }
}

// MARK: - Badge

@available(iOS 26.0, *)
struct LiquidGlassButtonBadge: View {
  let config: LiquidGlassButtonConfig

  var body: some View {
    let background = config.badgeColor.map { Color(uiColor: $0) } ?? .red
    if let value = config.badgeValue {
      let size = config.badgeSize ?? 12
      Text(value)
        .font(.system(size: size, weight: .semibold))
        .foregroundColor(config.badgeTextColor.map { Color(uiColor: $0) } ?? .white)
        .padding(.horizontal, size * 0.42)
        .padding(.vertical, size * 0.17)
        .background(background)
        .clipShape(Capsule())
        .frame(minWidth: size * 1.67, minHeight: size * 1.67)
        .allowsHitTesting(false)
    } else {
      let size = config.badgeSize ?? 10
      Circle()
        .fill(background)
        .frame(width: size, height: size)
        .allowsHitTesting(false)
    }
  }
}

// MARK: - Modifiers

@available(iOS 26.0, *)
extension View {
  @ViewBuilder
  func applyLiquidGlassEffectModifiers(unionId: String?, id: String?, namespace: Namespace.ID) -> some View {
    switch (unionId, id) {
    case let (unionId?, id?):
      glassEffectUnion(id: unionId, namespace: namespace).glassEffectID(id, in: namespace)
    case let (unionId?, nil):
      glassEffectUnion(id: unionId, namespace: namespace)
    case let (nil, id?):
      glassEffectID(id, in: namespace)
    case (nil, nil):
      self
    }
  }
}

/// Leaves press feedback to the interactive glass.
@available(iOS 26.0, *)
struct LiquidGlassNoHighlightButtonStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label
  }
}
