import UIKit

/// Turns the icon bytes Flutter sends into template images.
///
/// Decoding, trimming and resizing are the most expensive part of creating an
/// icon-bearing view, and the same icon is usually requested many times (every
/// config update, every theme change, every row), so results are cached.
/// `NSCache` drops them under memory pressure.
enum LiquidGlassImageLoader {
  private final class Key: NSObject {
    let data: Data
    let size: CGFloat
    let trims: Bool

    init(data: Data, size: CGFloat, trims: Bool) {
      self.data = data
      self.size = size
      self.trims = trims
    }

    override var hash: Int {
      var hasher = Hasher()
      hasher.combine(data)
      hasher.combine(size)
      hasher.combine(trims)
      return hasher.finalize()
    }

    // `Data` only hashes its first bytes, which PNGs largely share, so equality
    // has to compare the contents.
    override func isEqual(_ object: Any?) -> Bool {
      guard let other = object as? Key else { return false }
      return size == other.size && trims == other.trims && data == other.data
    }
  }

  private static let cache: NSCache<Key, UIImage> = {
    let cache = NSCache<Key, UIImage>()
    cache.countLimit = 256
    return cache
  }()

  /// Resolves the icon described by `args`: asset bytes first, then a
  /// rasterized Flutter `IconData`.
  static func image(from args: LiquidGlassArguments, size: CGFloat, prefix: String = "") -> UIImage? {
    func key(_ name: String) -> String {
      prefix.isEmpty ? name : prefix + name.prefix(1).uppercased() + name.dropFirst()
    }
    if let asset = args.data(key("assetIconPng")), let image = template(asset, size: size, trims: false) {
      return image
    }
    // Flutter paints `IconData` glyphs on an oversized canvas; trim the padding.
    if let glyph = args.data(key("iconDataPng")) { return template(glyph, size: size, trims: true) }
    return nil
  }

  static func template(_ data: Data, size: CGFloat, trims: Bool) -> UIImage? {
    let key = Key(data: data, size: size, trims: trims)
    if let cached = cache.object(forKey: key) { return cached }
    guard let decoded = UIImage(data: data) else { return nil }
    let source = trims ? trimmed(decoded) : decoded
    guard source.size.width > 0, source.size.height > 0, size > 0 else { return nil }
    let image = fitted(source, into: size).withRenderingMode(.alwaysTemplate)
    cache.setObject(image, forKey: key)
    return image
  }

  private static func fitted(_ image: UIImage, into side: CGFloat) -> UIImage {
    let scale = min(side / image.size.width, side / image.size.height)
    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
    let origin = CGPoint(x: (side - size.width) / 2, y: (side - size.height) / 2)
    return UIGraphicsImageRenderer(size: CGSize(width: side, height: side)).image { context in
      context.cgContext.interpolationQuality = .high
      image.draw(in: CGRect(origin: origin, size: size))
    }
  }

  /// Crops fully transparent padding from all four edges.
  private static func trimmed(_ image: UIImage) -> UIImage {
    guard let source = image.cgImage else { return image }
    let width = source.width
    let height = source.height
    // Only alpha matters here, so draw into an 8-bit alpha buffer: one byte per
    // pixel, and no dependence on the source image's channel layout.
    var alpha = [UInt8](repeating: 0, count: width * height)
    let drawn = alpha.withUnsafeMutableBytes { buffer -> Bool in
      guard
        let context = CGContext(
          data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8,
          bytesPerRow: width, space: CGColorSpaceCreateDeviceGray(),
          bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
      else { return false }
      context.draw(source, in: CGRect(x: 0, y: 0, width: width, height: height))
      return true
    }
    guard drawn else { return image }

    var minX = width
    var minY = height
    var maxX = -1
    var maxY = -1
    for y in 0..<height {
      for x in 0..<width where alpha[y * width + x] != 0 {
        minX = min(minX, x)
        maxX = max(maxX, x)
        minY = min(minY, y)
        maxY = max(maxY, y)
      }
    }
    guard maxX >= minX, maxY >= minY else { return image }
    let bounds = CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
    guard let cropped = source.cropping(to: bounds) else { return image }
    return UIImage(cgImage: cropped, scale: image.scale, orientation: image.imageOrientation)
  }
}
