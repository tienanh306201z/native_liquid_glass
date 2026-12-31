import Flutter
import UIKit

/// Presents sheets, alerts and popovers for the Dart `LiquidGlassSheet`,
/// `LiquidGlassAlert` and `LiquidGlassPopover` classes over one plugin-level
/// channel.
@available(iOS 26.0, *)
final class LiquidGlassPresenter: NSObject {
  private let registrar: FlutterPluginRegistrar
  private let channel: FlutterMethodChannel
  /// Presented sheets and popovers by request id.
  private var presented: [Int: UIViewController] = [:]

  init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
    channel = FlutterMethodChannel(name: "liquid-glass-presenter", binaryMessenger: registrar.messenger())
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call.method, LiquidGlassArguments(call.arguments), result: result)
    }
  }

  private func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    guard let id = args.int("id") else {
      return result(FlutterError(code: "BAD_ARGS", message: "Missing request id", details: nil))
    }
    switch method {
    case "dismiss":
      guard let controller = presented[id] else { return result(nil) }
      controller.dismiss(animated: true) { [weak self] in
        self?.didDismiss(id)
        result(nil)
      }
      return
    case "showSheet", "showAlert", "showPopover":
      break
    default:
      return result(FlutterMethodNotImplemented)
    }

    guard let host = topViewController else {
      return result(FlutterError(code: "NO_HOST", message: "No view controller to present from", details: nil))
    }
    let controller: UIViewController
    switch method {
    case "showSheet": controller = makeSheet(id, args)
    case "showAlert": controller = makeAlert(id, args, host: host)
    default: controller = makePopover(id, args, host: host)
    }
    host.present(controller, animated: true) { result(nil) }
  }

  private func didDismiss(_ id: Int) {
    presented[id] = nil
    channel.invokeMethod("dismissed", arguments: ["id": id])
  }

  private var topViewController: UIViewController? {
    var controller =
      registrar.viewController
      ?? UIApplication.shared.connectedScenes
        .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }
        .first
    while let next = controller?.presentedViewController, !next.isBeingDismissed { controller = next }
    return controller
  }

  /// Reports user-driven dismissal. UIKit holds delegates weakly, so the
  /// presented controller retains its own.
  private func observeDismissal(of controller: UIViewController, id: Int) -> DismissalObserver {
    let observer = DismissalObserver { [weak self] in self?.didDismiss(id) }
    objc_setAssociatedObject(controller, &Self.observerKey, observer, .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    return observer
  }

  private static var observerKey: UInt8 = 0

  // MARK: Sheet

  private func makeSheet(_ id: Int, _ args: LiquidGlassArguments) -> UIViewController {
    let controller = LiquidGlassTextViewController(
      title: args.string("title"), message: args.string("message"), topInset: 28)
    controller.isModalInPresentation = args.bool("isModal")
    controller.presentationController?.delegate = observeDismissal(of: controller, id: id)

    if let sheet = controller.sheetPresentationController {
      let names = args.raw["detents"] as? [String] ?? []
      let detents = names.map { name -> UISheetPresentationController.Detent in
        switch name {
        case "large": return .large()
        case "fit":
          return .custom(identifier: .init("fit")) { [weak controller] context in
            min(controller?.fittingHeight ?? 0, context.maximumDetentValue)
          }
        default: return .medium()
        }
      }
      sheet.detents = detents.isEmpty ? [.medium(), .large()] : detents
      sheet.prefersGrabberVisible = args.bool("prefersGrabberVisible", default: true)
    }
    presented[id] = controller
    return controller
  }

  // MARK: Alert

  private func makeAlert(_ id: Int, _ args: LiquidGlassArguments, host: UIViewController) -> UIViewController {
    let isActionSheet = args.int("style") == 1
    let alert = UIAlertController(
      title: args.string("title"), message: args.string("message"),
      preferredStyle: isActionSheet ? .actionSheet : .alert)

    let actions = args.list("actions")
    for action in actions.isEmpty ? [LiquidGlassArguments(["id": "ok", "title": "OK"])] : actions {
      let title = action.string("title") ?? "OK"
      let actionId = action.raw["id"] as? String ?? title
      let style: UIAlertAction.Style =
        action.bool("isCancel") ? .cancel : action.bool("isDestructive") ? .destructive : .default
      alert.addAction(
        UIAlertAction(title: title, style: style) { [weak self] _ in
          self?.channel.invokeMethod("alertActionSelected", arguments: ["id": id, "actionId": actionId])
        })
    }

    // Where action sheets are popovers they need an anchor, and a tap outside
    // closes them without running any action.
    if let popover = alert.popoverPresentationController {
      popover.sourceView = host.view
      popover.sourceRect = CGRect(x: host.view.bounds.midX, y: host.view.bounds.midY, width: 0, height: 0)
      popover.permittedArrowDirections = []
      popover.delegate = observeDismissal(of: alert, id: id)
    }
    return alert
  }

  // MARK: Popover

  private func makePopover(_ id: Int, _ args: LiquidGlassArguments, host: UIViewController) -> UIViewController {
    let controller = LiquidGlassTextViewController(
      title: args.string("title"), message: args.string("message"), topInset: 16)
    controller.modalPresentationStyle = .popover
    controller.isModalInPresentation = !args.bool("barrierDismissible", default: true)
    let width = args.positive("preferredWidth") ?? 320
    controller.preferredContentSize = CGSize(
      width: width, height: args.positive("preferredHeight") ?? controller.fittingHeight(forWidth: width))

    if let popover = controller.popoverPresentationController {
      popover.sourceView = host.view
      // Dart sends global coordinates.
      popover.sourceRect = host.view.convert(
        CGRect(
          x: args.cgFloat("anchorX") ?? 0, y: args.cgFloat("anchorY") ?? 0,
          width: args.cgFloat("anchorWidth") ?? 0, height: args.cgFloat("anchorHeight") ?? 0),
        from: registrar.viewController?.view)
      popover.delegate = observeDismissal(of: controller, id: id)
    }
    presented[id] = controller
    return controller
  }
}

// MARK: - Text content

/// A title and a message. The background stays clear so the system's glass
/// sheet or popover material shows through.
@available(iOS 26.0, *)
private final class LiquidGlassTextViewController: UIViewController {
  private let stack = UIStackView()
  private let topInset: CGFloat

  init(title: String?, message: String?, topInset: CGFloat) {
    self.topInset = topInset
    super.init(nibName: nil, bundle: nil)
    if let title { stack.addArrangedSubview(label(title, style: .headline)) }
    if let message { stack.addArrangedSubview(label(message, style: .body)) }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .clear
    stack.axis = .vertical
    stack.spacing = 8
    stack.translatesAutoresizingMaskIntoConstraints = false
    view.addSubview(stack)
    let guide = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      stack.topAnchor.constraint(equalTo: guide.topAnchor, constant: topInset),
      stack.leadingAnchor.constraint(equalTo: guide.leadingAnchor, constant: 20),
      stack.trailingAnchor.constraint(equalTo: guide.trailingAnchor, constant: -20),
    ])
  }

  var fittingHeight: CGFloat { fittingHeight(forWidth: view.bounds.width) }

  func fittingHeight(forWidth width: CGFloat) -> CGFloat {
    loadViewIfNeeded()
    let size = stack.systemLayoutSizeFitting(
      CGSize(width: width - 40, height: 0),
      withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel)
    return size.height + topInset + 20
  }

  private func label(_ text: String, style: UIFont.TextStyle) -> UILabel {
    let label = UILabel()
    label.text = text
    label.font = .preferredFont(forTextStyle: style)
    label.adjustsFontForContentSizeCategory = true
    label.numberOfLines = 0
    return label
  }
}

// MARK: - Dismissal

private final class DismissalObserver: NSObject, UIPopoverPresentationControllerDelegate {
  private let onDismiss: () -> Void

  init(onDismiss: @escaping () -> Void) {
    self.onDismiss = onDismiss
  }

  func presentationControllerDidDismiss(_ presentationController: UIPresentationController) {
    onDismiss()
  }

  /// Keeps popovers as popovers on iPhone, where UIKit would turn them into
  /// full-screen sheets.
  func adaptivePresentationStyle(
    for controller: UIPresentationController, traitCollection: UITraitCollection
  ) -> UIModalPresentationStyle {
    controller is UIPopoverPresentationController ? .none : .automatic
  }
}
