import SwiftUI
import UIKit

/// One glass shape: an optional solid backdrop, the glass material and an
/// optional border, all following the same outline.
///
/// Rectangles, capsules and circles are drawn by UIKit's own `UIGlassEffect`.
/// Custom paths have no UIKit equivalent, so only those pay for a SwiftUI host.
@available(iOS 26.0, *)
final class LiquidGlassShapeView: UIView {
  private let backdropView = UIView()
  private let effectView = UIVisualEffectView()
  private let borderView = UIView()

  private var customShapeModel: LiquidGlassCustomShapeModel?
  private var customShapeHost: UIViewController?

  init() {
    super.init(frame: .zero)
    isUserInteractionEnabled = false
    for view in [backdropView, effectView, borderView] {
      view.frame = bounds
      view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
      addSubview(view)
    }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func apply(_ args: LiquidGlassArguments, animated: Bool) {
    if let path = LiquidGlassCustomPath(args) {
      applyCustomShape(path, args, animated: animated)
      return
    }
    removeCustomShape()
    guard animated else { return applyBuiltInShape(args) }
    UIView.animate(springDuration: 0.45, bounce: 0.25) { self.applyBuiltInShape(args) }
  }

  /// Press feedback for glass that sits behind Flutter content. The touch never
  /// reaches this view, so Dart forwards press down and up and the spring runs
  /// in Core Animation, with no per-frame work in Flutter.
  func setPressed(_ pressed: Bool) {
    UIView.animate(springDuration: 0.35, bounce: 0.3, options: [.beginFromCurrentState]) {
      self.transform = pressed ? CGAffineTransform(scaleX: 1.04, y: 1.04) : .identity
    }
  }

  // MARK: Built-in shapes

  private func applyBuiltInShape(_ args: LiquidGlassArguments) {
    let corners: UICornerConfiguration
    switch args.string("shape") {
    case "capsule", "circle": corners = .capsule()
    default: corners = .corners(radius: .fixed(args.double("cornerRadius") ?? 16))
    }
    for view in [backdropView, effectView, borderView] { view.cornerConfiguration = corners }

    let glass = UIGlassEffect(style: args.string("effect") == "clear" ? .clear : .regular)
    glass.tintColor = args.color("tint")
    glass.isInteractive = args.bool("interactive")
    effectView.effect = glass

    backdropView.backgroundColor = args.color("backgroundColor")
    borderView.layer.borderColor = args.color("borderColor")?.cgColor
    borderView.layer.borderWidth = args.color("borderColor") == nil ? 0 : args.cgFloat("borderWidth") ?? 0
  }

  // MARK: Custom shapes

  private func applyCustomShape(_ path: LiquidGlassCustomPath, _ args: LiquidGlassArguments, animated: Bool) {
    if let customShapeModel {
      withAnimation(animated ? .spring(response: 0.45, dampingFraction: 0.75) : nil) {
        customShapeModel.apply(path, args)
      }
      return
    }
    let model = LiquidGlassCustomShapeModel(path, args)
    let host = LiquidGlassHostingController(rootView: LiquidGlassCustomShapeRootView(model: model))
    host.view.frame = bounds
    host.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    addSubview(host.view)
    customShapeModel = model
    customShapeHost = host
    for view in [backdropView, effectView, borderView] { view.isHidden = true }
    effectView.effect = nil
  }

  private func removeCustomShape() {
    guard let customShapeHost else { return }
    customShapeHost.view.removeFromSuperview()
    self.customShapeHost = nil
    customShapeModel = nil
    for view in [backdropView, effectView, borderView] { view.isHidden = false }
  }
}
