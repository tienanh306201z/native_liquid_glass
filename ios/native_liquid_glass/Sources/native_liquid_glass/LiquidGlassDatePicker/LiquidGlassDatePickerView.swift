import Flutter
import UIKit

/// Platform-view bridge for `UIDatePicker`.
@available(iOS 26.0, *)
final class LiquidGlassDatePickerPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-date-picker-view" }

  private let datePicker = UIDatePicker()

  override func configure(_ args: LiquidGlassArguments) {
    applyConfig(args)
    applyLimits(args)
    datePicker.tintColor = args.color("color")
    if let date = args.date("initialDate") { datePicker.date = date }
    datePicker.addTarget(self, action: #selector(dateChanged), for: .valueChanged)
    embedFilling(datePicker)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "setDate":
      if let date = args.date("date") { datePicker.setDate(date, animated: args.bool("animated")) }
    case "setLimits":
      applyLimits(args)
    case "setMinimumDate":
      datePicker.minimumDate = args.date("date")
    case "setMaximumDate":
      datePicker.maximumDate = args.date("date")
    case "setColor":
      datePicker.tintColor = args.color("color")
    case "updateConfig":
      applyConfig(args)
    default:
      return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }

  private func applyConfig(_ args: LiquidGlassArguments) {
    let mode: UIDatePicker.Mode
    switch args.int("mode") {
    case 0: mode = .date
    case 1: mode = .time
    default: mode = .dateAndTime
    }
    let style: UIDatePickerStyle
    switch args.int("style") {
    case 1: style = .inline
    case 2: style = .wheels
    default: style = .compact
    }
    // UIKit throws for combinations a style does not support, and inline does
    // not support every mode the previous style did, so reset the style first.
    datePicker.preferredDatePickerStyle = .automatic
    datePicker.datePickerMode = mode
    datePicker.preferredDatePickerStyle = style
    datePicker.minuteInterval = args.int("minuteInterval") ?? 1
  }

  private func applyLimits(_ args: LiquidGlassArguments) {
    datePicker.minimumDate = args.date("minimumDate")
    datePicker.maximumDate = args.date("maximumDate")
  }

  @objc private func dateChanged() {
    channel.invokeMethod("dateChanged", arguments: Int64((datePicker.date.timeIntervalSince1970 * 1000).rounded()))
  }
}
