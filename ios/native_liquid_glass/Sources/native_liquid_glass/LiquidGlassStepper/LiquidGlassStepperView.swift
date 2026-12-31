import Flutter
import UIKit

/// Platform-view bridge for `UIStepper`.
@available(iOS 26.0, *)
final class LiquidGlassStepperPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-stepper-view" }

  private let stepper = UIStepper()

  override func configure(_ args: LiquidGlassArguments) {
    applyRange(args)
    stepper.value = args.double("value") ?? 0
    stepper.wraps = args.bool("wraps")
    stepper.isEnabled = args.bool("enabled", default: true)
    stepper.tintColor = args.color("color")
    stepper.addTarget(self, action: #selector(valueChanged), for: .valueChanged)
    embedCentered(stepper)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "setValue":
      stepper.value = args.double("value") ?? stepper.value
    case "setRange":
      let previous = stepper.value
      applyRange(args)
      // UIStepper silently clamps its value into the new range; tell Dart.
      if stepper.value != previous { valueChanged() }
    case "setWraps":
      stepper.wraps = args.bool("wraps")
    case "setEnabled":
      stepper.isEnabled = args.bool("enabled", default: true)
    case "setColor":
      stepper.tintColor = args.color("color")
    default:
      return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }

  private func applyRange(_ args: LiquidGlassArguments) {
    // UIStepper throws if the minimum ever exceeds the maximum, so widen the
    // range before narrowing it.
    let minimum = args.double("min") ?? 0
    let maximum = args.double("max") ?? 100
    stepper.maximumValue = max(maximum, stepper.minimumValue)
    stepper.minimumValue = minimum
    stepper.maximumValue = maximum
    stepper.stepValue = args.double("step") ?? 1
  }

  @objc private func valueChanged() {
    channel.invokeMethod("valueChanged", arguments: stepper.value)
  }
}
