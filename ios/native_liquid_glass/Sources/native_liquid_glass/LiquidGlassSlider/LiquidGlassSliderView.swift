import Flutter
import UIKit

/// Platform-view bridge for `UISlider`.
@available(iOS 26.0, *)
final class LiquidGlassSliderPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-slider-view" }

  private let slider = UISlider()
  private var minimum = 0.0
  private var maximum = 1.0
  private var step: Double?
  private var neutralValue: Double?

  override func configure(_ args: LiquidGlassArguments) {
    applyRange(args)
    applyStep(args)
    slider.value = Float(args.double("value") ?? minimum)
    slider.isEnabled = args.bool("enabled", default: true)
    slider.accessibilityLabel = args.string("semanticLabel")
    applyStyle(args)
    slider.addTarget(self, action: #selector(valueChanged), for: .valueChanged)
    for event in [UIControl.Event.touchUpInside, .touchUpOutside, .touchCancel] {
      slider.addTarget(self, action: #selector(interactionEnded), for: event)
    }
    embedHorizontally(slider, inset: 16)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "setValue":
      if let value = args.double("value") {
        slider.setValue(Float(value), animated: args.bool("animated"))
      }
    case "setRange":
      applyRange(args)
    case "setStep":
      applyStep(args)
    case "setEnabled":
      slider.isEnabled = args.bool("enabled", default: true)
    case "setStyle":
      applyStyle(args)
    case "setSemanticLabel":
      slider.accessibilityLabel = args.string("semanticLabel")
    default:
      return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }

  private func applyRange(_ args: LiquidGlassArguments) {
    minimum = args.double("min") ?? 0
    maximum = args.double("max") ?? 1
    slider.minimumValue = Float(minimum)
    slider.maximumValue = Float(maximum)
    applyNeutralValue()
  }

  private func applyStep(_ args: LiquidGlassArguments) {
    step = args.double("step").flatMap { $0 > 0 ? $0 : nil }
  }

  private func applyStyle(_ args: LiquidGlassArguments) {
    slider.minimumTrackTintColor = args.color("trackColor") ?? args.color("color")
    slider.maximumTrackTintColor = args.color("trackBackgroundColor")
    slider.thumbTintColor = args.color("thumbColor")
    slider.sliderStyle = args.bool("showThumb", default: true) ? .default : .thumbless
    neutralValue = args.double("neutralValue")
    applyNeutralValue()
  }

  /// The filled part of the track starts at the neutral value instead of the
  /// minimum, e.g. at 0 for a -1...1 balance slider.
  private func applyNeutralValue() {
    guard let neutralValue else {
      slider.trackConfiguration = nil
      return
    }
    slider.trackConfiguration = .init(
      allowsTickValuesOnly: false,
      neutralValue: Float(neutralValue),
      enabledRange: slider.minimumValue...slider.maximumValue,
      ticks: []
    )
  }

  /// The current value, snapped to `step`. Computed in `Double` so Dart receives
  /// 0.3, not `Float`'s 0.30000001192.
  private var steppedValue: Double {
    let value = Double(slider.value)
    guard let step else { return value }
    return min(max(minimum + ((value - minimum) / step).rounded() * step, minimum), maximum)
  }

  @objc private func valueChanged() {
    let value = steppedValue
    if step != nil { slider.value = Float(value) }
    channel.invokeMethod("valueChanged", arguments: value)
  }

  @objc private func interactionEnded() {
    channel.invokeMethod("interactionEnded", arguments: steppedValue)
  }
}
