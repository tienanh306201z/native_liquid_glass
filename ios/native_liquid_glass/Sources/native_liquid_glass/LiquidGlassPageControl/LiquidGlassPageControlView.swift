import Flutter
import UIKit

/// Platform-view bridge for `UIPageControl`.
@available(iOS 26.0, *)
final class LiquidGlassPageControlPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-page-control-view" }

  private let pageControl = UIPageControl()

  override func configure(_ args: LiquidGlassArguments) {
    applyPages(args)
    applyStyle(args)
    pageControl.addTarget(self, action: #selector(pageChanged), for: .valueChanged)
    embedFilling(pageControl)
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "setPages":
      applyPages(args)
    case "setStyle":
      applyStyle(args)
    default:
      return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }

  private func applyPages(_ args: LiquidGlassArguments) {
    pageControl.numberOfPages = args.int("pageCount") ?? 0
    pageControl.currentPage = args.int("currentPage") ?? 0
  }

  private func applyStyle(_ args: LiquidGlassArguments) {
    pageControl.currentPageIndicatorTintColor = args.color("activeColor")
    pageControl.pageIndicatorTintColor = args.color("inactiveColor")
    pageControl.preferredIndicatorImage = args.string("indicatorSymbol").flatMap { UIImage(systemName: $0) }
    pageControl.hidesForSinglePage = args.bool("hidesForSinglePage")
    pageControl.isEnabled = args.bool("enabled", default: true)
    switch args.string("backgroundStyle") {
    case "prominent": pageControl.backgroundStyle = .prominent
    case "minimal": pageControl.backgroundStyle = .minimal
    default: pageControl.backgroundStyle = .automatic
    }
  }

  @objc private func pageChanged() {
    channel.invokeMethod("pageChanged", arguments: pageControl.currentPage)
  }
}
