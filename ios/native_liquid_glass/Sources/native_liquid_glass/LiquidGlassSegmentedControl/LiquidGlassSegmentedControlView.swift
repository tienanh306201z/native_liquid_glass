import Flutter
import UIKit

/// Platform-view bridge for `UISegmentedControl`.
@available(iOS 26.0, *)
final class LiquidGlassSegmentedControlPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-segmented-control-view" }

  private let control = UISegmentedControl()

  override func configure(_ args: LiquidGlassArguments) {
    applySegments(args)
    select(args.int("selectedIndex"))
    control.isEnabled = args.bool("enabled", default: true)
    control.selectedSegmentTintColor = args.color("color")
    control.addTarget(self, action: #selector(valueChanged), for: .valueChanged)
    embedHorizontally(control, inset: 16)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "updateSegments":
      applySegments(args)
    case "setSelectedIndex":
      select(args.int("selectedIndex"))
    case "setEnabled":
      control.isEnabled = args.bool("enabled", default: true)
    case "setColor":
      control.selectedSegmentTintColor = args.color("color")
    default:
      return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }

  private func applySegments(_ args: LiquidGlassArguments) {
    let labels = args.raw["labels"] as? [String] ?? []
    // Same count: retitle in place so the selection and its animation survive.
    if labels.count == control.numberOfSegments {
      for (index, label) in labels.enumerated() where control.titleForSegment(at: index) != label {
        control.setTitle(label, forSegmentAt: index)
      }
      return
    }
    let selected = control.selectedSegmentIndex
    control.removeAllSegments()
    for (index, label) in labels.enumerated() {
      control.insertSegment(withTitle: label, at: index, animated: false)
    }
    select(min(selected, labels.count - 1))
  }

  private func select(_ index: Int?) {
    guard let index, (0..<control.numberOfSegments).contains(index) else { return }
    control.selectedSegmentIndex = index
  }

  @objc private func valueChanged() {
    channel.invokeMethod("valueChanged", arguments: control.selectedSegmentIndex)
  }
}
