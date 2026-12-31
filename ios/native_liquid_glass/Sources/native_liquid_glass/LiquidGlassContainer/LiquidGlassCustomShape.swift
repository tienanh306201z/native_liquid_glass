import SwiftUI
import UIKit

// MARK: - Path data

/// A custom outline, normalised to the unit square and to a fixed number of
/// cubic segments so that any two paths can be interpolated.
@available(iOS 26.0, *)
struct LiquidGlassCustomPath {
  let normalizedPoints: [CGFloat]

  /// `nil` unless `args` describes a usable custom shape.
  init?(_ args: LiquidGlassArguments) {
    guard args.string("shape") == "custom",
      let operations = args.raw["customPath"] as? [[Any]],
      let width = args.positive("customPathWidth"),
      let height = args.positive("customPathHeight")
    else { return nil }
    normalizedPoints = Self.normalizeOps(operations, sourceWidth: width, sourceHeight: height)
  }

  // MARK: - Path normalisation

  /// Max cubic segments the animatable path supports. Paths with fewer
  /// segments are padded with degenerate cubics at the last point.
  private static let maxSegments = 32

  /// Converts raw path ops into a fixed-length `[CGFloat]` normalised to [0,1].
  /// All ops are converted to cubic beziers so the array always has the
  /// same structure, enabling smooth interpolation between any two paths.
  static func normalizeOps(_ ops: [[Any]], sourceWidth: CGFloat, sourceHeight: CGFloat) -> [CGFloat] {
    var coords: [CGFloat] = []
    var prevX: CGFloat = 0
    var prevY: CGFloat = 0
    var firstX: CGFloat = 0
    var firstY: CGFloat = 0
    var segCount = 0

    for op in ops {
      guard let verb = op.first as? String else { continue }
      if segCount >= maxSegments { break }

      switch verb {
      case "moveTo":
        guard op.count >= 3 else { continue }
        let x = cgFloat(op[1]) / sourceWidth
        let y = cgFloat(op[2]) / sourceHeight
        if coords.isEmpty {
          coords.append(contentsOf: [x, y])
          firstX = x; firstY = y
        }
        prevX = x; prevY = y

      case "lineTo":
        guard op.count >= 3 else { continue }
        let x = cgFloat(op[1]) / sourceWidth
        let y = cgFloat(op[2]) / sourceHeight
        coords.append(contentsOf: [prevX, prevY, x, y, x, y])
        prevX = x; prevY = y
        segCount += 1

      case "cubicTo":
        guard op.count >= 7 else { continue }
        let c1x = cgFloat(op[1]) / sourceWidth
        let c1y = cgFloat(op[2]) / sourceHeight
        let c2x = cgFloat(op[3]) / sourceWidth
        let c2y = cgFloat(op[4]) / sourceHeight
        let x   = cgFloat(op[5]) / sourceWidth
        let y   = cgFloat(op[6]) / sourceHeight
        coords.append(contentsOf: [c1x, c1y, c2x, c2y, x, y])
        prevX = x; prevY = y
        segCount += 1

      case "quadTo":
        guard op.count >= 5 else { continue }
        let cx = cgFloat(op[1]) / sourceWidth
        let cy = cgFloat(op[2]) / sourceHeight
        let x  = cgFloat(op[3]) / sourceWidth
        let y  = cgFloat(op[4]) / sourceHeight
        let c1x = prevX + 2.0 / 3.0 * (cx - prevX)
        let c1y = prevY + 2.0 / 3.0 * (cy - prevY)
        let c2x = x + 2.0 / 3.0 * (cx - x)
        let c2y = y + 2.0 / 3.0 * (cy - y)
        coords.append(contentsOf: [c1x, c1y, c2x, c2y, x, y])
        prevX = x; prevY = y
        segCount += 1

      case "close":
        if prevX != firstX || prevY != firstY {
          coords.append(contentsOf: [prevX, prevY, firstX, firstY, firstX, firstY])
          prevX = firstX; prevY = firstY
          segCount += 1
        }

      default:
        break
      }
    }

    // Ensure we have at least the moveTo.
    if coords.count < 2 { coords = [0, 0] }

    // Pad remaining segments with degenerate cubics at the last point.
    let lastX = coords[coords.count - 2]
    let lastY = coords[coords.count - 1]
    while segCount < maxSegments {
      coords.append(contentsOf: [lastX, lastY, lastX, lastY, lastX, lastY])
      segCount += 1
    }

    return coords
  }

  private static func cgFloat(_ value: Any) -> CGFloat {
    if let d = value as? Double { return CGFloat(d) }
    if let n = value as? NSNumber { return CGFloat(n.doubleValue) }
    return 0
  }
}

// MARK: - Animatable Path Vector (VectorArithmetic)

/// Fixed-length float array that SwiftUI can interpolate element-wise.
struct AnimatablePathVector: VectorArithmetic {
  var values: [CGFloat]

  /// 2 (moveTo) + 32 segments * 6 (cubicTo) = 194
  private static let fixedLength = 194

  static var zero: AnimatablePathVector {
    AnimatablePathVector(values: [CGFloat](repeating: 0, count: fixedLength))
  }

  static func + (lhs: AnimatablePathVector, rhs: AnimatablePathVector) -> AnimatablePathVector {
    let count = max(lhs.values.count, rhs.values.count)
    var r = [CGFloat](repeating: 0, count: count)
    for i in 0..<count {
      let l = i < lhs.values.count ? lhs.values[i] : 0
      let rv = i < rhs.values.count ? rhs.values[i] : 0
      r[i] = l + rv
    }
    return AnimatablePathVector(values: r)
  }

  static func - (lhs: AnimatablePathVector, rhs: AnimatablePathVector) -> AnimatablePathVector {
    let count = max(lhs.values.count, rhs.values.count)
    var r = [CGFloat](repeating: 0, count: count)
    for i in 0..<count {
      let l = i < lhs.values.count ? lhs.values[i] : 0
      let rv = i < rhs.values.count ? rhs.values[i] : 0
      r[i] = l - rv
    }
    return AnimatablePathVector(values: r)
  }

  mutating func scale(by rhs: Double) {
    for i in values.indices { values[i] *= CGFloat(rhs) }
  }

  var magnitudeSquared: Double {
    values.reduce(0.0) { $0 + Double($1 * $1) }
  }
}

// MARK: - Animatable Custom Path Shape

/// A `Shape` whose control points are interpolated by SwiftUI's animation
/// system. All coordinates are normalised to [0,1] and scaled to the target
/// rect in `path(in:)`.
struct AnimatableCustomPathShape: Shape, Animatable {
  var pathData: AnimatablePathVector

  var animatableData: AnimatablePathVector {
    get { pathData }
    set { pathData = newValue }
  }

  func path(in rect: CGRect) -> SwiftUI.Path {
    let v = pathData.values
    guard v.count >= 2 else { return SwiftUI.Path() }

    var path = SwiftUI.Path()

    // First 2 values = moveTo (normalised).
    path.move(to: pt(v[0], v[1], in: rect))

    // Remaining values = cubic segments, 6 floats each.
    var i = 2
    while i + 5 < v.count {
      let c1  = pt(v[i],   v[i+1], in: rect)
      let c2  = pt(v[i+2], v[i+3], in: rect)
      let end = pt(v[i+4], v[i+5], in: rect)
      path.addCurve(to: end, control1: c1, control2: c2)
      i += 6
    }

    path.closeSubpath()
    return path
  }

  private func pt(_ nx: CGFloat, _ ny: CGFloat, in rect: CGRect) -> CGPoint {
    CGPoint(x: nx * rect.width + rect.minX,
            y: ny * rect.height + rect.minY)
  }
}

// MARK: - Model

@available(iOS 26.0, *)
final class LiquidGlassCustomShapeModel: ObservableObject {
  struct State {
    var points: [CGFloat]
    var usesClearGlass: Bool
    var tint: UIColor?
    var isInteractive: Bool
    var backgroundColor: UIColor?
    var borderColor: UIColor?
    var borderWidth: CGFloat
  }

  // One published value, so an update is one SwiftUI invalidation.
  @Published private(set) var state: State

  init(_ path: LiquidGlassCustomPath, _ args: LiquidGlassArguments) {
    state = Self.makeState(path, args)
  }

  func apply(_ path: LiquidGlassCustomPath, _ args: LiquidGlassArguments) {
    state = Self.makeState(path, args)
  }

  private static func makeState(_ path: LiquidGlassCustomPath, _ args: LiquidGlassArguments) -> State {
    State(
      points: path.normalizedPoints,
      usesClearGlass: args.string("effect") == "clear",
      tint: args.color("tint"),
      isInteractive: args.bool("interactive"),
      backgroundColor: args.color("backgroundColor"),
      borderColor: args.color("borderColor"),
      borderWidth: args.cgFloat("borderWidth") ?? 0
    )
  }
}

// MARK: - View

@available(iOS 26.0, *)
struct LiquidGlassCustomShapeRootView: View {
  @ObservedObject var model: LiquidGlassCustomShapeModel

  var body: some View {
    let state = model.state
    let shape = AnimatableCustomPathShape(pathData: AnimatablePathVector(values: state.points))
    // `Glass.clear` only renders its translucent material inside a container.
    GlassEffectContainer(spacing: 0) {
      Color.clear
        .glassEffect(glass(state), in: shape)
        .background {
          if let color = state.backgroundColor { shape.fill(Color(uiColor: color)) }
        }
        .overlay {
          if let color = state.borderColor, state.borderWidth > 0 {
            shape.stroke(Color(uiColor: color), lineWidth: state.borderWidth)
          }
        }
    }
    .allowsHitTesting(false)
  }

  private func glass(_ state: LiquidGlassCustomShapeModel.State) -> Glass {
    (state.usesClearGlass ? Glass.clear : .regular)
      .tint(state.tint.map { Color(uiColor: $0) })
      .interactive(state.isInteractive)
  }
}
