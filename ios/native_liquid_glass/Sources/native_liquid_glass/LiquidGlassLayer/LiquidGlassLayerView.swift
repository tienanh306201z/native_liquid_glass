import Flutter
import UIKit

/// Platform-view bridge for `LiquidGlassLayer`: draws the glass of many
/// containers in one view.
///
/// `UIGlassContainerEffect` renders all of its shapes in one combined pass, and
/// shapes closer than `spacing` flow into each other, which separate platform
/// views cannot do.
@available(iOS 26.0, *)
final class LiquidGlassLayerPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-layer-view" }

  private let glassContainer = UIVisualEffectView()
  private var shapes: [Int: LiquidGlassShapeView] = [:]

  override func configure(_ args: LiquidGlassArguments) {
    applySpacing(args)
    embedFilling(glassContainer)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "setSpacing":
      applySpacing(args)
    case "updateShapes":
      updateShapes(args.list("shapes"))
    case "removeShapes":
      for id in args.raw["ids"] as? [Int] ?? [] {
        shapes.removeValue(forKey: id)?.removeFromSuperview()
      }
    case "setPressed":
      args.int("id").flatMap { shapes[$0] }?.setPressed(args.bool("pressed"))
    default:
      return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }

  private func applySpacing(_ args: LiquidGlassArguments) {
    let effect = UIGlassContainerEffect()
    effect.spacing = args.cgFloat("spacing") ?? 0
    glassContainer.effect = effect
  }

  /// Each entry carries a shape's id plus only what changed: its frame
  /// (`x`, `y`, `width`, `height`) and/or its `config`.
  private func updateShapes(_ updates: [LiquidGlassArguments]) {
    for update in updates {
      guard let id = update.int("id") else { continue }
      let isNew = shapes[id] == nil
      let shape = shapes[id] ?? LiquidGlassShapeView()
      if isNew {
        shapes[id] = shape
        glassContainer.contentView.addSubview(shape)
      }
      if let x = update.cgFloat("x"), let y = update.cgFloat("y"),
        let width = update.cgFloat("width"), let height = update.cgFloat("height")
      {
        // `bounds` + `center` rather than `frame`, which is undefined while the
        // press animation has a transform applied.
        shape.bounds = CGRect(x: 0, y: 0, width: width, height: height)
        shape.center = CGPoint(x: x + width / 2, y: y + height / 2)
      }
      if update.raw["config"] is [String: Any] {
        let config = LiquidGlassArguments(update.raw["config"])
        shape.apply(config, animated: !isNew && config.bool("animated"))
      }
    }
  }
}
