import Flutter
import UIKit

/// Hosts and configures the native `UITabBarController`.
@available(iOS 26.0, *)
final class LiquidGlassNativeTabBarControllerView: UIView, UITabBarControllerDelegate {
  let tabBarController = UITabBarController()

  var onAccessoryAction: ((String?) -> Void)?

  private let config: LiquidGlassTabBarConfig
  private let onTabSelected: (Int) -> Void
  private let onActionButtonPressed: () -> Void
  private let defaultTintColor: UIColor?
  private var userInterfaceStyle: UIUserInterfaceStyle

  /// Identifiers of the selectable tabs, in order (excludes the action button).
  private var tabIdentifiers: [String] = []
  private var actionTabIdentifier: String?

  /// True while the plugin itself changes the selection. UIKit calls the
  /// delegate synchronously for programmatic changes too, and echoing those back
  /// to Flutter would look like user taps.
  private var isApplyingProgrammaticSelection = false

  init(
    config: LiquidGlassTabBarConfig,
    onTabSelected: @escaping (Int) -> Void,
    onActionButtonPressed: @escaping () -> Void
  ) {
    self.config = config
    self.onTabSelected = onTabSelected
    self.onActionButtonPressed = onActionButtonPressed
    userInterfaceStyle = config.userInterfaceStyle
    defaultTintColor = tabBarController.tabBar.tintColor
    super.init(frame: .zero)

    backgroundColor = .clear
    buildController()
    applyUserInterfaceStyle()
    registerForTraitChanges([UITraitUserInterfaceStyle.self, UITraitHorizontalSizeClass.self]) {
      (view: LiquidGlassNativeTabBarControllerView, _: UITraitCollection) in
      view.applyLayout()
      view.applySelectedColor()
    }
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  deinit {
    if tabBarController.parent != nil {
      tabBarController.willMove(toParent: nil)
      tabBarController.removeFromParent()
    }
  }

  /// Flutter push/pop detaches and reattaches the platform view, and UIKit then
  /// re-resolves colors against the device appearance, so re-assert ours.
  override func didMoveToWindow() {
    super.didMoveToWindow()
    guard window != nil else { return }
    applyUserInterfaceStyle()
    applySelectedColor()
  }

  /// UIKit requires parent-child containment for embedded controllers.
  func attach(to parent: UIViewController?) {
    guard let parent, tabBarController.parent == nil else { return }
    parent.addChild(tabBarController)
    tabBarController.didMove(toParent: parent)
    applySelectedColor()
  }

  // MARK: Live updates

  func setSelectedIndex(_ index: Int) {
    guard !tabIdentifiers.isEmpty else { return }
    let clamped = min(max(0, index), tabIdentifiers.count - 1)
    guard clamped != selectedIndex else { return }
    selectTab(at: clamped)
    applySelectedColor()
  }

  /// Entries match the tabs in order, then the optional action button.
  func updateBadges(_ badges: [LiquidGlassArguments]) {
    for (tab, badge) in zip(tabBarController.tabs, badges) {
      tab.badgeValue = LiquidGlassTabBarConfig.badgeValue(badge)
    }
  }

  func setUserInterfaceStyle(_ style: UIUserInterfaceStyle) {
    userInterfaceStyle = style
    applyUserInterfaceStyle()
    applySelectedColor()
  }

  func setAccessory(_ accessory: LiquidGlassTabBarConfig.Accessory?, animated: Bool) {
    guard let accessory else {
      tabBarController.setBottomAccessory(nil, animated: animated)
      return
    }
    if let current = tabBarController.bottomAccessory?.contentView as? LiquidGlassTabAccessoryView {
      current.apply(accessory)
      return
    }
    let content = LiquidGlassTabAccessoryView { [weak self] id in self?.onAccessoryAction?(id) }
    content.apply(accessory)
    tabBarController.setBottomAccessory(UITabAccessory(contentView: content), animated: animated)
  }

  // MARK: Construction

  private func buildController() {
    tabBarController.view.backgroundColor = .clear
    tabBarController.view.clipsToBounds = false
    tabBarController.view.isOpaque = false

    tabBarController.tabs = makeTabs()
    if let actionTabIdentifier { markProminent(actionTabIdentifier) }
    selectTab(at: config.currentIndex)
    // On iPad the automatic mode can turn into a top bar or sidebar.
    tabBarController.mode = .tabBar

    // Only now: assigning `tabs` and `selectedTab` calls the delegate
    // synchronously, which would reach Flutter as taps nobody made.
    tabBarController.delegate = self

    tabBarController.tabBar.clipsToBounds = false
    applyLayout()
    applySelectedColor()
    setAccessory(config.accessory, animated: false)

    tabBarController.view.frame = bounds
    tabBarController.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    addSubview(tabBarController.view)
  }

  private func makeTabs() -> [UITab] {
    var tabs = config.tabs.enumerated().map { index, item in
      let tab = UITab(
        title: config.showLabels ? item.label : "",
        image: item.image,
        identifier: "liquid-glass-tab-\(index)",
        viewControllerProvider: { _ in Self.makeContentController() }
      )
      apply(item, to: tab)
      return tab
    }
    tabIdentifiers = tabs.map(\.identifier)

    if let actionButton = config.actionButton {
      // `UISearchTab` is what UIKit renders as the detached circular accessory.
      // Its selection is intercepted below, so system search never activates.
      let tab = UISearchTab { _ in Self.makeContentController() }
      tab.automaticallyActivatesSearch = false
      tab.title = config.showLabels ? actionButton.label : ""
      if let image = actionButton.image { tab.image = image }
      apply(actionButton, to: tab)
      actionTabIdentifier = tab.identifier
      tabs.append(tab)
    }
    return tabs
  }

  private func apply(_ item: LiquidGlassTabBarConfig.TabItem, to tab: UITab) {
    tab.accessibilityLabel = item.label
    if #available(iOS 26.1, *), let selectedImage = item.selectedImage {
      // `UITab.selectedImage` is missing from the iOS 26.0 SDK, and
      // `#available` does not gate compilation, so set it through KVC.
      tab.setValue(selectedImage, forKey: "selectedImage")
    }
  }

  private static func makeContentController() -> UIViewController {
    let controller = UIViewController()
    controller.view.backgroundColor = .clear
    return controller
  }

  /// iOS 27 detaches the action tab only on request. The API needs the iOS 27
  /// SDK, so older toolchains reach the setter dynamically.
  private func markProminent(_ identifier: String) {
    #if compiler(>=6.4)
      if #available(iOS 27.0, *) {
        tabBarController.setProminentTabIdentifier(identifier, animated: false)
      }
    #else
      if tabBarController.responds(to: NSSelectorFromString("setProminentTabIdentifier:")) {
        tabBarController.setValue(identifier, forKey: "prominentTabIdentifier")
      }
    #endif
  }

  // MARK: Selection

  private var selectedIndex: Int {
    tabBarController.selectedTab.flatMap { tabIdentifiers.firstIndex(of: $0.identifier) } ?? 0
  }

  private func selectTab(at index: Int) {
    guard tabIdentifiers.indices.contains(index),
      let tab = tabBarController.tab(forIdentifier: tabIdentifiers[index])
    else { return }
    isApplyingProgrammaticSelection = true
    defer { isApplyingProgrammaticSelection = false }
    tabBarController.selectedTab = tab
  }

  func tabBarController(_ tabBarController: UITabBarController, shouldSelectTab tab: UITab) -> Bool {
    guard tab.identifier == actionTabIdentifier else { return true }
    onActionButtonPressed()
    return false
  }

  func tabBarController(
    _ tabBarController: UITabBarController, didSelectTab selectedTab: UITab, previousTab: UITab?
  ) {
    guard !isApplyingProgrammaticSelection,
      let index = tabIdentifiers.firstIndex(of: selectedTab.identifier)
    else { return }
    applySelectedColor()
    onTabSelected(index)
  }

  // MARK: Appearance

  private func applyUserInterfaceStyle() {
    tabBarController.overrideUserInterfaceStyle = userInterfaceStyle
    overrideUserInterfaceStyle = userInterfaceStyle
  }

  private func applyLayout() {
    let tabBar = tabBarController.tabBar
    tabBar.itemPositioning = config.itemPositioning
    if let itemSpacing = config.itemSpacing { tabBar.itemSpacing = itemSpacing }
    if let itemWidth = config.itemWidth { tabBar.itemWidth = itemWidth }
  }

  /// Applies the current tab's selected color. The appearance has to match the
  /// tint: UIKit falls back to it when it re-renders on its own, e.g. after a
  /// Flutter push/pop.
  private func applySelectedColor() {
    let index = selectedIndex
    let tabColor = config.tabs.indices.contains(index) ? config.tabs[index].selectedItemColor : nil
    let color = tabColor ?? config.selectedItemColor
    let tabBar = tabBarController.tabBar
    tabBar.tintColor = color ?? defaultTintColor
    tabBarController.view.tintColor = color
    tintColor = color

    // With nothing customized, leave UIKit's own appearance alone.
    let isCustomized =
      config.labelStyle != nil || config.badgeColor != nil || config.badgeTextColor != nil
      || config.selectedItemColor != nil || config.tabs.contains { $0.selectedItemColor != nil }
    guard isCustomized else { return }
    let appearance = makeAppearance(selectedColor: color)
    tabBar.standardAppearance = appearance
    tabBar.scrollEdgeAppearance = appearance
  }

  private func makeAppearance(selectedColor: UIColor?) -> UITabBarAppearance {
    let appearance = UITabBarAppearance()
    appearance.configureWithDefaultBackground()
    var titleAttributes = config.labelStyle?.attributes(defaultSize: 10) ?? [:]
    titleAttributes[.foregroundColor] = nil

    // Which layout is used depends on device and size class; style all three.
    for layout in [
      appearance.stackedLayoutAppearance, appearance.inlineLayoutAppearance, appearance.compactInlineLayoutAppearance,
    ] {
      for state in [layout.normal, layout.selected, layout.focused] {
        if let badgeColor = config.badgeColor { state.badgeBackgroundColor = badgeColor }
        if let badgeTextColor = config.badgeTextColor {
          state.badgeTextAttributes = [.foregroundColor: badgeTextColor]
        }
        state.titleTextAttributes.merge(titleAttributes) { _, new in new }
      }
      if let selectedColor {
        for state in [layout.selected, layout.focused] {
          state.iconColor = selectedColor
          state.titleTextAttributes[.foregroundColor] = selectedColor
        }
      }
    }
    return appearance
  }
}

// MARK: - Bottom accessory

/// Content of the bar's bottom accessory: icon, title, subtitle and buttons.
@available(iOS 26.0, *)
final class LiquidGlassTabAccessoryView: UIView {
  private let onAction: (String?) -> Void
  private let imageView = UIImageView()
  private let titleLabel = UILabel()
  private let subtitleLabel = UILabel()
  private let actionStack = UIStackView()

  /// `onAction` receives an action's id, or `nil` for a tap on the accessory.
  init(onAction: @escaping (String?) -> Void) {
    self.onAction = onAction
    super.init(frame: .zero)

    imageView.contentMode = .scaleAspectFit
    imageView.tintColor = .label
    imageView.setContentHuggingPriority(.required, for: .horizontal)
    titleLabel.font = .preferredFont(forTextStyle: .subheadline, weight: .semibold)
    subtitleLabel.font = .preferredFont(forTextStyle: .caption1)
    subtitleLabel.textColor = .secondaryLabel

    let labels = UIStackView(arrangedSubviews: [titleLabel, subtitleLabel])
    labels.axis = .vertical
    labels.isUserInteractionEnabled = false
    let content = UIStackView(arrangedSubviews: [imageView, labels, actionStack])
    content.alignment = .center
    content.spacing = 12
    content.translatesAutoresizingMaskIntoConstraints = false
    addSubview(content)
    NSLayoutConstraint.activate([
      content.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
      content.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
      content.centerYAnchor.constraint(equalTo: centerYAnchor),
    ])
    addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(tapped)))
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

  func apply(_ accessory: LiquidGlassTabBarConfig.Accessory) {
    imageView.image = accessory.image
    imageView.isHidden = accessory.image == nil
    titleLabel.text = accessory.title
    subtitleLabel.text = accessory.subtitle
    subtitleLabel.isHidden = accessory.subtitle == nil

    actionStack.arrangedSubviews.forEach { $0.removeFromSuperview() }
    for action in accessory.actions {
      var configuration = UIButton.Configuration.plain()
      configuration.image = action.image
      configuration.title = action.image == nil ? action.label : nil
      configuration.baseForegroundColor = .label
      let button = UIButton(
        configuration: configuration, primaryAction: UIAction { [weak self] _ in self?.onAction(action.id) })
      button.accessibilityLabel = action.label
      // Let the text take the free space, so the buttons sit at the end.
      button.setContentHuggingPriority(.required, for: .horizontal)
      button.setContentCompressionResistancePriority(.required, for: .horizontal)
      actionStack.addArrangedSubview(button)
    }
    actionStack.isHidden = accessory.actions.isEmpty
  }

  @objc private func tapped() {
    onAction(nil)
  }
}

extension UIFont {
  fileprivate static func preferredFont(forTextStyle style: TextStyle, weight: Weight) -> UIFont {
    let size = UIFontDescriptor.preferredFontDescriptor(withTextStyle: style).pointSize
    return UIFont.systemFont(ofSize: size, weight: weight)
  }
}

// MARK: - Platform view bridge

@available(iOS 26.0, *)
final class LiquidGlassTabBarPlatformView: LiquidGlassPlatformView {
  override class var viewType: String { "liquid-glass-tab-bar-view" }

  private var tabBarView: LiquidGlassNativeTabBarControllerView!

  override func configure(_ args: LiquidGlassArguments) {
    let config = LiquidGlassTabBarConfig(arguments: args.raw)
    tabBarView = LiquidGlassNativeTabBarControllerView(
      config: config,
      onTabSelected: { [weak self] in self?.channel.invokeMethod("onTabSelected", arguments: $0) },
      onActionButtonPressed: { [weak self] in
        self?.channel.invokeMethod("onActionButtonPressed", arguments: nil)
      }
    )
    tabBarView.onAccessoryAction = { [weak self] in
      self?.channel.invokeMethod("onAccessoryPressed", arguments: $0)
    }
    tabBarView.updateBadges(args.list("badges"))
    tabBarView.attach(to: hostViewController)

    // Glass effects spill into the empty strip above the bar instead of being
    // clipped at the edge of the platform view.
    tabBarView.translatesAutoresizingMaskIntoConstraints = false
    containerView.addSubview(tabBarView)
    NSLayoutConstraint.activate([
      tabBarView.leadingAnchor.constraint(equalTo: containerView.leadingAnchor),
      tabBarView.trailingAnchor.constraint(equalTo: containerView.trailingAnchor),
      tabBarView.topAnchor.constraint(equalTo: containerView.topAnchor, constant: config.glassOverflow),
      tabBarView.bottomAnchor.constraint(equalTo: containerView.bottomAnchor),
    ])
  }

  override func handle(_ method: String, _ args: LiquidGlassArguments, result: @escaping FlutterResult) {
    switch method {
    case "setSelectedIndex":
      if let index = args.int("index") { tabBarView.setSelectedIndex(index) }
    case "updateBadges":
      tabBarView.updateBadges(args.list("badges"))
    case "setBrightness":
      tabBarView.setUserInterfaceStyle(args.interfaceStyle("brightness"))
    case "setAccessory":
      let accessory = LiquidGlassTabBarConfig.Accessory(LiquidGlassArguments(args.raw["accessory"]))
      tabBarView.setAccessory(accessory, animated: true)
    default:
      return result(FlutterMethodNotImplemented)
    }
    result(nil)
  }
}
