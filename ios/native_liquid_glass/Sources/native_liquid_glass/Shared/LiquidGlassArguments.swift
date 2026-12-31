import Flutter
import SwiftUI
import UIKit

/// Typed access to the loosely typed dictionaries Flutter sends over the
/// platform channel. A missing key, an explicit `null` and a value of the wrong
/// type all read as `nil`.
struct LiquidGlassArguments {
  let raw: [String: Any]

  init(_ value: Any?) {
    raw = value as? [String: Any] ?? [:]
  }

  func string(_ key: String) -> String? {
    guard let value = (raw[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
      !value.isEmpty
    else { return nil }
    return value
  }

  func bool(_ key: String, default fallback: Bool = false) -> Bool {
    raw[key] as? Bool ?? fallback
  }

  func int(_ key: String) -> Int? {
    (raw[key] as? NSNumber)?.intValue
  }

  func double(_ key: String) -> Double? {
    (raw[key] as? NSNumber)?.doubleValue
  }

  func cgFloat(_ key: String) -> CGFloat? {
    double(key).map { CGFloat($0) }
  }

  /// A length that only makes sense when it is greater than zero.
  func positive(_ key: String) -> CGFloat? {
    cgFloat(key).flatMap { $0 > 0 ? $0 : nil }
  }

  func color(_ key: String) -> UIColor? {
    int(key).map { UIColor(argb: $0) }
  }

  func data(_ key: String) -> Data? {
    (raw[key] as? FlutterStandardTypedData)?.data ?? raw[key] as? Data
  }

  func date(_ key: String) -> Date? {
    double(key).map { Date(timeIntervalSince1970: $0 / 1000) }
  }

  func list(_ key: String) -> [LiquidGlassArguments] {
    (raw[key] as? [[String: Any]] ?? []).map { LiquidGlassArguments($0) }
  }

  func labelStyle(_ key: String) -> LiquidGlassLabelStyle? {
    LiquidGlassLabelStyle(arguments: raw[key] as? [String: Any])
  }

  /// `"dark"` / `"light"`; anything else follows the device.
  func interfaceStyle(_ key: String) -> UIUserInterfaceStyle {
    switch raw[key] as? String {
    case "dark": return .dark
    case "light": return .light
    default: return .unspecified
    }
  }
}

extension UIColor {
  /// Decodes a Dart `Color.toARGB32()` value.
  convenience init(argb value: Int) {
    let argb = UInt32(truncatingIfNeeded: value)
    self.init(
      red: CGFloat((argb >> 16) & 0xFF) / 255,
      green: CGFloat((argb >> 8) & 0xFF) / 255,
      blue: CGFloat(argb & 0xFF) / 255,
      alpha: CGFloat((argb >> 24) & 0xFF) / 255
    )
  }

  /// Encodes this color as a Dart ARGB32 value.
  var argb: Int {
    var red: CGFloat = 0
    var green: CGFloat = 0
    var blue: CGFloat = 0
    var alpha: CGFloat = 0
    getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    // Wide-gamut colors can fall outside 0...1, and truncating instead of
    // rounding would shift every channel by one on a round trip.
    func byte(_ component: CGFloat) -> Int { Int((min(max(component, 0), 1) * 255).rounded()) }
    return byte(alpha) << 24 | byte(red) << 16 | byte(green) << 8 | byte(blue)
  }
}

/// The subset of a Flutter `TextStyle` the native views support.
struct LiquidGlassLabelStyle {
  let fontSize: CGFloat?
  let fontWeight: UIFont.Weight?
  let fontFamily: String?
  let letterSpacing: CGFloat?
  let color: UIColor?

  /// Returns `nil` when no supported property is set.
  init?(arguments: [String: Any]?) {
    guard let arguments else { return nil }
    let args = LiquidGlassArguments(arguments)
    fontSize = args.cgFloat("fontSize")
    fontWeight = args.int("fontWeight").map { Self.weight(fromFlutter: $0) }
    fontFamily = args.string("fontFamily")
    letterSpacing = args.cgFloat("letterSpacing")
    color = args.color("color")
    if fontSize == nil, fontWeight == nil, fontFamily == nil, letterSpacing == nil, color == nil {
      return nil
    }
  }

  /// `nil` when the style does not change the font.
  func resolvedFont(defaultSize: CGFloat = 17) -> UIFont? {
    guard fontSize != nil || fontWeight != nil || fontFamily != nil else { return nil }
    let size = fontSize ?? defaultSize
    if let fontFamily, let font = UIFont(name: fontFamily, size: size) { return font }
    return .systemFont(ofSize: size, weight: fontWeight ?? .regular)
  }

  /// Title-attribute dictionary contributed by `color`, if set.
  var colorAttributes: [NSAttributedString.Key: Any] {
    color.map { [.foregroundColor: $0] } ?? [:]
  }

  func attributes(defaultSize: CGFloat = 17) -> [NSAttributedString.Key: Any] {
    var attributes = colorAttributes
    attributes[.font] = resolvedFont(defaultSize: defaultSize)
    attributes[.kern] = letterSpacing
    return attributes
  }

  /// SwiftUI counterpart of `resolvedFont(defaultSize:)`.
  func swiftUIFont(defaultSize: CGFloat = 17) -> Font? {
    resolvedFont(defaultSize: defaultSize).map { Font($0 as CTFont) }
  }

  /// Maps Flutter's 100...900 scale onto UIKit's named weights.
  private static func weight(fromFlutter value: Int) -> UIFont.Weight {
    switch value {
    case ...100: return .ultraLight
    case ...200: return .thin
    case ...300: return .light
    case ...400: return .regular
    case ...500: return .medium
    case ...600: return .semibold
    case ...700: return .bold
    case ...800: return .heavy
    default: return .black
    }
  }
}
