import Flutter
import SwiftUI
import UIKit

/// Base class for every view this plugin embeds in Flutter.
///
/// Owns the container view, the per-view method channel and overlay
/// suppression, so subclasses only build their control and apply arguments.
@available(iOS 26.0, *)
class LiquidGlassPlatformView: NSObject, FlutterPlatformView {
  /// The platform view type; also the prefix of the per-view channel name.
  class var viewType: String { preconditionFailure("Subclasses must override viewType") }

  let containerView: UIView
  let channel: FlutterMethodChannel
  private(set) weak var hostViewController: UIViewController?
  private let suppressObserver: GlassSuppressObserver

  required init(
    frame: CGRect,
    viewId: Int64,
    arguments: [String: Any]?,
    messenger: FlutterBinaryMessenger,
    hostViewController: UIViewController? = nil
  ) {
    containerView = UIView(frame: frame)
    containerView.backgroundColor = .clear
    channel = FlutterMethodChannel(name: "\(Self.viewType)/\(viewId)", binaryMessenger: messenger)
    self.hostViewController = hostViewController
    suppressObserver = GlassSuppressObserver(view: containerView)
    super.init()

    configure(LiquidGlassArguments(arguments))
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      if call.method == "setSuppressed" {
        self.suppressObserver.setRouteSuppressed(LiquidGlassArguments(call.arguments).bool("suppressed"))
        return result(nil)
      }
      self.handle(call.method, LiquidGlassArguments(call.arguments), result: result)
    }
  }

  deinit {
    // The messenger retains handlers by channel name, so without this every
    // disposed view would leave one behind.
    channel.setMethodCallHandler(nil)
  }

  func view() -> UIView { containerView }

  /// Builds the native control. Called once, from `init`.
  func configure(_ args: LiquidGlassArguments) {}

  /// Handles a call from Dart. Implementations must call `result` exactly once.
  func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    result(FlutterMethodNotImplemented)
  }

  // MARK: Embedding helpers

  /// Adds `child` so that it fills the container.
  func embedFilling(_ child: UIView) {
    child.frame = containerView.bounds
    child.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    containerView.addSubview(child)
  }

  /// Adds `child` centered at its intrinsic size.
  func embedCentered(_ child: UIView) {
    child.translatesAutoresizingMaskIntoConstraints = false
    containerView.addSubview(child)
    NSLayoutConstraint.activate([
      child.centerXAnchor.constraint(equalTo: containerView.centerXAnchor),
      child.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
    ])
  }

  /// Adds `child` vertically centered and as wide as the container minus
  /// `inset` on both sides.
  func embedHorizontally(_ child: UIView, inset: CGFloat) {
    child.translatesAutoresizingMaskIntoConstraints = false
    containerView.addSubview(child)
    NSLayoutConstraint.activate([
      child.leadingAnchor.constraint(equalTo: containerView.leadingAnchor, constant: inset),
      child.trailingAnchor.constraint(equalTo: containerView.trailingAnchor, constant: -inset),
      child.centerYAnchor.constraint(equalTo: containerView.centerYAnchor),
    ])
  }
}

/// Hosts SwiftUI content at exactly the frame Flutter gave the platform view.
///
/// A stock `UIHostingController` insets its content by whatever part of the
/// window's safe area overlaps it. Flutter has already done safe-area layout, so
/// for a platform view that inset is always wrong: during a rotation it moved
/// the glass ~30 pt away from its Flutter position and out of reach of taps, and
/// it left the view misplaced under a notch or above the keyboard.
@available(iOS 26.0, *)
final class LiquidGlassHostingController<Content: View>: UIHostingController<Content> {
  override init(rootView: Content) {
    super.init(rootView: rootView)
    safeAreaRegions = []
    view.backgroundColor = .clear
    // Glass shadows and press effects extend past the bounds.
    view.clipsToBounds = false
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }
}

/// Creates one kind of platform view.
@available(iOS 26.0, *)
final class LiquidGlassViewFactory: NSObject, FlutterPlatformViewFactory {
  private let type: LiquidGlassPlatformView.Type
  private let messenger: FlutterBinaryMessenger
  private let registrar: FlutterPluginRegistrar

  init(type: LiquidGlassPlatformView.Type, registrar: FlutterPluginRegistrar) {
    self.type = type
    self.registrar = registrar
    messenger = registrar.messenger()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }

  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    type.init(
      frame: frame,
      viewId: viewId,
      arguments: args as? [String: Any],
      messenger: messenger,
      hostViewController: registrar.viewController
    )
  }
}
