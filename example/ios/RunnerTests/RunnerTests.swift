import Flutter
import SwiftUI
import UIKit
import XCTest

@testable import native_liquid_glass

// This demonstrates a simple unit test of the Swift portion of this plugin's implementation.
//
// See https://developer.apple.com/documentation/xctest for more information about using XCTest.

/// Records `onTabSelected`/`onActionButtonPressed` invocations from a
/// `LiquidGlassNativeTabBarControllerView` under test.
private final class TabSelectionRecorder {
  var selectedIndices: [Int] = []
  var actionButtonPressCount = 0
}

// MARK: - LiquidGlassNativeTabBarControllerView selection-notification tests
//
// Regression coverage for the native default-tab notification leak: on the
// iOS 26+ `UITab` construction path, `UITabBarController.tabs` and
// `.selectedTab` invoke `UITabBarControllerDelegate` *synchronously*, even
// for programmatic changes made during setup. Assigning
// `tabBarController.delegate = self` before the tabs/selection were
// configured let that synchronous callback leak out as a spurious
// `onTabSelected(0)` call to Flutter before the real `currentIndex`
// selection had even been applied.
//
// On hot reload, `LiquidGlassTabBar.reassemble()` unconditionally bumps
// `_nativeTabsVersion` (see `lib/src/liquid_glass_tab_bar.dart`), which
// changes the platform view's `ValueKey` and forces Flutter to tear down and
// recreate the native view — replaying this whole setup sequence and
// re-leaking the spurious index-0 notification. The app's navigation logic
// reads that as "user tapped tab 0" and pops the stack back to the first
// screen.
@available(iOS 26.0, *)
final class LiquidGlassNativeTabBarControllerViewSelectionTests: XCTestCase {

  private func makeConfig(
    tabCount: Int,
    currentIndex: Int,
    withActionButton: Bool = false
  ) -> LiquidGlassTabBarConfig {
    let tabs: [[String: Any]] = (0..<tabCount).map { index in
      [
        "label": "Tab \(index)",
        "sfSymbolName": "circle",
      ]
    }

    var args: [String: Any] = [
      "tabs": tabs,
      "index": currentIndex,
    ]

    if withActionButton {
      args["actionButton"] = [
        "label": "Action",
        "sfSymbolName": "plus",
      ]
    }

    return LiquidGlassTabBarConfig(arguments: args)
  }

  private func makeView(
    config: LiquidGlassTabBarConfig,
    recorder: TabSelectionRecorder
  ) -> LiquidGlassNativeTabBarControllerView {
    LiquidGlassNativeTabBarControllerView(
      config: config,
      onTabSelected: { [weak recorder] index in
        recorder?.selectedIndices.append(index)
      },
      onActionButtonPressed: { [weak recorder] in
        recorder?.actionButtonPressCount += 1
      }
    )
  }

  // MARK: Setup must never notify Flutter

  func testInit_withNonZeroCurrentIndex_firesNoSelectionDuringSetup() {
    let recorder = TabSelectionRecorder()
    let config = makeConfig(tabCount: 3, currentIndex: 2)

    _ = makeView(config: config, recorder: recorder)

    XCTAssertTrue(
      recorder.selectedIndices.isEmpty,
      "Setup leaked onTabSelected(\(recorder.selectedIndices)) before any user " +
        "interaction; this is the default-tab notification leak that pops Flutter's " +
        "navigation stack on hot reload."
    )
  }

  func testInit_withZeroCurrentIndex_firesNoSelectionDuringSetup() {
    // Index 0 is the trap case: a spurious auto-selected-tab-0 notification
    // and a legitimate `currentIndex == 0` selection are indistinguishable
    // by value alone, so this pins down that neither fires during setup.
    let recorder = TabSelectionRecorder()
    let config = makeConfig(tabCount: 3, currentIndex: 0)

    _ = makeView(config: config, recorder: recorder)

    XCTAssertTrue(recorder.selectedIndices.isEmpty)
  }

  func testInit_withLastTabSelected_neverLeaksIntermediateIndexZero() {
    // Reproduces the exact reported symptom: currentIndex points at the last
    // tab, so a leaked auto-selected-tab-0 notification firing before the
    // real selection is unambiguous.
    let recorder = TabSelectionRecorder()
    let config = makeConfig(tabCount: 4, currentIndex: 3)

    _ = makeView(config: config, recorder: recorder)

    XCTAssertFalse(recorder.selectedIndices.contains(0))
    XCTAssertTrue(recorder.selectedIndices.isEmpty)
  }

  func testInit_withActionButton_firesNoSelectionOrActionCallbackDuringSetup() {
    let recorder = TabSelectionRecorder()
    let config = makeConfig(tabCount: 2, currentIndex: 1, withActionButton: true)

    _ = makeView(config: config, recorder: recorder)

    XCTAssertTrue(recorder.selectedIndices.isEmpty)
    XCTAssertEqual(recorder.actionButtonPressCount, 0)
  }

  func testInit_calledTwiceInSequence_neitherInstanceLeaksSelection() {
    // Simulates Flutter hot reload: the old platform view is disposed and a
    // brand-new `LiquidGlassNativeTabBarControllerView` is created in its
    // place (a fresh `UITabBarController`, delegate starting `nil`) with a
    // possibly different `currentIndex`. Each instance's own setup must stay
    // silent regardless of what the previous instance did.
    let firstRecorder = TabSelectionRecorder()
    let firstConfig = makeConfig(tabCount: 3, currentIndex: 1)
    let firstView = makeView(config: firstConfig, recorder: firstRecorder)

    let secondRecorder = TabSelectionRecorder()
    let secondConfig = makeConfig(tabCount: 3, currentIndex: 2)
    let secondView = makeView(config: secondConfig, recorder: secondRecorder)

    XCTAssertTrue(firstRecorder.selectedIndices.isEmpty)
    XCTAssertTrue(secondRecorder.selectedIndices.isEmpty)
    XCTAssertNotNil(firstView.tabBarController)
    XCTAssertNotNil(secondView.tabBarController)
  }

  // MARK: Setup still applies the configured selection natively

  func testInit_selectsConfiguredIndex_onTabsAPI() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("UITab-based selection requires iOS 26+.")
    }

    let recorder = TabSelectionRecorder()
    let config = makeConfig(tabCount: 3, currentIndex: 2)
    let view = makeView(config: config, recorder: recorder)

    let tabs = view.tabBarController.tabs
    XCTAssertEqual(tabs.count, 3)
    XCTAssertEqual(view.tabBarController.selectedTab, tabs[2])
  }

  func testInit_appliesTabBarModeAndClampsOutOfRangeIndex() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("UITab-based selection requires iOS 26+.")
    }

    let recorder = TabSelectionRecorder()
    // `currentIndex` arrives pre-clamped from `LiquidGlassTabBarConfig.init`
    // (99 -> 1 for a 2-tab bar); exercise the boundary explicitly too.
    let config = makeConfig(tabCount: 2, currentIndex: 99)
    let view = makeView(config: config, recorder: recorder)

    XCTAssertTrue(recorder.selectedIndices.isEmpty)
    XCTAssertEqual(config.currentIndex, 1)
    XCTAssertEqual(view.tabBarController.selectedTab, view.tabBarController.tabs[1])
    if #available(iOS 18.0, *) {
      XCTAssertEqual(view.tabBarController.mode, .tabBar)
    }
  }

  // MARK: Delegate stays live for real, post-setup interactions

  func testUserDrivenSelection_afterSetup_stillNotifiesFlutter() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("UITab-based selection requires iOS 26+.")
    }

    let recorder = TabSelectionRecorder()
    let config = makeConfig(tabCount: 3, currentIndex: 0)
    let view = makeView(config: config, recorder: recorder)
    XCTAssertTrue(recorder.selectedIndices.isEmpty, "Sanity check: setup must stay silent.")

    let tabs = view.tabBarController.tabs
    XCTAssertEqual(tabs.count, 3)

    // Programmatically select a different tab the same way UIKit does in
    // response to a real user tap.
    view.tabBarController.selectedTab = tabs[1]

    XCTAssertEqual(
      recorder.selectedIndices, [1],
      "Delegate must still fire for genuine post-setup selection changes."
    )
  }

  func testUserDrivenSelection_actionButtonTap_isInterceptedNotForwardedAsTabSelection() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("UISearchTab interception requires iOS 26+.")
    }

    let recorder = TabSelectionRecorder()
    let config = makeConfig(tabCount: 2, currentIndex: 0, withActionButton: true)
    let view = makeView(config: config, recorder: recorder)
    XCTAssertTrue(recorder.selectedIndices.isEmpty)

    guard let actionTab = view.tabBarController.tabs.last else {
      return XCTFail("Expected a trailing action tab.")
    }

    let shouldSelect = view.tabBarController(view.tabBarController, shouldSelectTab: actionTab)

    XCTAssertFalse(shouldSelect, "The action tab must never become the selected tab.")
    XCTAssertEqual(recorder.actionButtonPressCount, 1)
    XCTAssertTrue(recorder.selectedIndices.isEmpty)
  }

  // MARK: Programmatic selection from Dart must not echo back to Flutter

  func testSetSelectedIndex_programmatic_doesNotNotifyFlutter() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("UITab-based selection requires iOS 26+.")
    }

    let recorder = TabSelectionRecorder()
    let config = makeConfig(tabCount: 3, currentIndex: 0)
    let view = makeView(config: config, recorder: recorder)
    XCTAssertTrue(recorder.selectedIndices.isEmpty, "Sanity check: setup must stay silent.")

    // Dart calls `setSelectedIndex` when the app changes `currentIndex`
    // itself (deep link, programmatic navigation, selection rollback). That
    // selection originated in Flutter, so echoing it back as `onTabSelected`
    // would make the app treat its own state change as a user tap.
    view.setSelectedIndex(2)

    XCTAssertEqual(view.tabBarController.selectedTab, view.tabBarController.tabs[2])
    XCTAssertTrue(
      recorder.selectedIndices.isEmpty,
      "setSelectedIndex echoed onTabSelected(\(recorder.selectedIndices)) back to Flutter."
    )
  }

  func testSetSelectedIndex_thenUserTap_stillNotifiesFlutter() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("UITab-based selection requires iOS 26+.")
    }

    let recorder = TabSelectionRecorder()
    let config = makeConfig(tabCount: 3, currentIndex: 0)
    let view = makeView(config: config, recorder: recorder)

    view.setSelectedIndex(2)
    XCTAssertTrue(recorder.selectedIndices.isEmpty)

    // A later user-driven selection must still reach Flutter: the
    // programmatic-selection guard has to be scoped to the call, not sticky.
    view.tabBarController.selectedTab = view.tabBarController.tabs[1]
    XCTAssertEqual(recorder.selectedIndices, [1])
  }

  func testDelegateDidSelectTab_mapsIdentifierBackToCorrectIndex() throws {
    guard #available(iOS 26.0, *) else {
      throw XCTSkip("UITab identifiers require iOS 26+.")
    }

    let recorder = TabSelectionRecorder()
    let config = makeConfig(tabCount: 5, currentIndex: 0)
    let view = makeView(config: config, recorder: recorder)
    XCTAssertTrue(recorder.selectedIndices.isEmpty, "Sanity check: setup must stay silent.")

    let tabs = view.tabBarController.tabs
    view.tabBarController(view.tabBarController, didSelectTab: tabs[4], previousTab: tabs[0])

    XCTAssertEqual(recorder.selectedIndices, [4])
  }
}

// MARK: - LiquidGlassLabelStyle color decoding
//
// `titleTextStyle.color` support: the Dart side forwards `TextStyle.color` as
// an ARGB32 int under the `color` key; the native side must decode it into a
// `.foregroundColor` title attribute and treat a color-only style as a real
// style rather than "no style".
@available(iOS 26.0, *)
final class LiquidGlassNavigationBarLabelStyleTests: XCTestCase {


  func testLabelStyleDecodesColorIntoForegroundColorAttribute() {
    // ARGB32 for opaque #FF6B6B.
    let argb = 0xFFFF6B6B
    let style = LiquidGlassLabelStyle(arguments: ["color": argb])

    XCTAssertNotNil(style)
    let color = style?.colorAttributes[.foregroundColor] as? UIColor
    XCTAssertNotNil(color)

    var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
    color?.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    XCTAssertEqual(red, 1.0, accuracy: 0.01)
    XCTAssertEqual(green, 0x6B / 255.0, accuracy: 0.01)
    XCTAssertEqual(blue, 0x6B / 255.0, accuracy: 0.01)
    XCTAssertEqual(alpha, 1.0, accuracy: 0.01)
  }

  func testLabelStyleColorAloneIsSufficientToConstructStyle() {
    // Regression: before `color` support, a title-style map with only a
    // color and no font properties would be treated as "no style" and
    // dropped entirely.
    let style = LiquidGlassLabelStyle(arguments: ["color": 0xFF000000])

    XCTAssertNotNil(style)
    XCTAssertNil(style?.fontSize)
    XCTAssertNil(style?.fontWeight)
    XCTAssertNil(style?.fontFamily)
    XCTAssertFalse(style?.colorAttributes.isEmpty ?? true)
  }

  func testLabelStyleWithoutColorHasNoForegroundColorAttribute() {
    let style = LiquidGlassLabelStyle(arguments: ["fontSize": 20])

    XCTAssertNotNil(style)
    XCTAssertTrue(style?.colorAttributes.isEmpty ?? false)
  }

  func testLabelStyleReturnsNilForEmptyArguments() {
    let style = LiquidGlassLabelStyle(arguments: [:])
    XCTAssertNil(style)
  }
}

// MARK: - LiquidGlassNavigationBarPlatformView brightness mirroring
//
// The bar must follow the Flutter theme (`brightness` creation param), not
// the device appearance, and must switch live on `setBrightness`.

/// Minimal `FlutterBinaryMessenger` so a platform view can be constructed
/// without a running engine. Messages go nowhere.
private final class NoopBinaryMessenger: NSObject, FlutterBinaryMessenger {
  func send(onChannel channel: String, message: Data?) {}
  func send(onChannel channel: String, message: Data?, binaryReply callback: FlutterBinaryReply? = nil) {}
  func setMessageHandlerOnChannel(
    _ channel: String, binaryMessageHandler handler: FlutterBinaryMessageHandler? = nil
  ) -> FlutterBinaryMessengerConnection { 0 }
  func cleanUpConnection(_ connection: FlutterBinaryMessengerConnection) {}
}

@available(iOS 26.0, *)
final class LiquidGlassNavigationBarBrightnessTests: XCTestCase {

  private func makeView(args: [String: Any]) -> LiquidGlassNavigationBarPlatformView {
    LiquidGlassNavigationBarPlatformView(
      frame: CGRect(x: 0, y: 0, width: 390, height: 44),
      viewId: 1,
      arguments: args,
      messenger: NoopBinaryMessenger()
    )
  }

  private func navigationBar(in view: LiquidGlassNavigationBarPlatformView) -> UINavigationBar? {
    view.view().subviews.compactMap { $0 as? UINavigationBar }.first
  }

  private static func style(_ value: String?) -> UIUserInterfaceStyle {
    LiquidGlassArguments(value.map { ["brightness": $0] }).interfaceStyle("brightness")
  }

  func testDecodeUserInterfaceStyle() {
    XCTAssertEqual(Self.style("dark"), .dark)
    XCTAssertEqual(Self.style("light"), .light)
    XCTAssertEqual(Self.style(nil), .unspecified)
    XCTAssertEqual(Self.style("auto"), .unspecified)
  }

  func testInit_appliesBrightnessFromCreationParams_toContainerAndBar() {
    let view = makeView(args: ["title": "Inbox", "brightness": "dark"])

    XCTAssertEqual(view.view().overrideUserInterfaceStyle, .dark)
    XCTAssertEqual(navigationBar(in: view)?.overrideUserInterfaceStyle, .dark)
  }

  func testInit_withoutBrightness_followsSystem() {
    // Older Dart callers (or a missing key) must keep the pre-0.3.0 behaviour.
    let view = makeView(args: ["title": "Inbox"])

    XCTAssertEqual(view.view().overrideUserInterfaceStyle, .unspecified)
  }

  func testTitleColorResolvesAgainstMirroredBrightness_notDevice() {
    // The whole point: with the app dark, the default title color must
    // resolve to the dark-mode label color even if the device is light.
    let view = makeView(args: ["title": "Inbox", "brightness": "dark"])
    // Traits only resolve once the view is in a window.
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 390, height: 100))
    window.addSubview(view.view())
    view.view().updateTraitsIfNeeded()
    let traits = view.view().traitCollection
    XCTAssertEqual(traits.userInterfaceStyle, .dark)

    let resolved = UIColor.label.resolvedColor(with: traits)
    var white: CGFloat = 0, alpha: CGFloat = 0
    XCTAssertTrue(resolved.getWhite(&white, alpha: &alpha))
    XCTAssertGreaterThan(white, 0.5, "dark-mode label color should be light")
  }
}


// MARK: - Issue #27: safe area must not move platform-view content

@available(iOS 26.0, *)
final class LiquidGlassSafeAreaTests: XCTestCase {

  /// Every SwiftUI-backed view has to use this host: a stock
  /// `UIHostingController` moves content that overlaps the window's safe area.
  /// The misplacement itself needs a real rotation, so this pins the mechanism.
  func testHostingController_ignoresTheSafeArea() {
    XCTAssertTrue(UIHostingController(rootView: Color.red).safeAreaRegions.contains(.container))
    XCTAssertTrue(LiquidGlassHostingController(rootView: Color.red).safeAreaRegions.isEmpty)
  }
}

// MARK: - Shared native layer

@available(iOS 26.0, *)
final class LiquidGlassSharedLayerTests: XCTestCase {

  private func call(_ view: LiquidGlassPlatformView, _ method: String, _ args: [String: Any]) {
    view.handle(method, LiquidGlassArguments(args)) { _ in }
  }

  func testArgbRoundTrip_isLossless() {
    for argb in [0xFF00_0000, 0xFF12_3456, 0x80FE_DCBA, 0x0101_0101] {
      XCTAssertEqual(UIColor(argb: argb).argb, argb)
    }
  }

  func testLabelStyle_ofUnknownFamily_keepsTheWeight() throws {
    let style = try XCTUnwrap(LiquidGlassLabelStyle(arguments: ["fontFamily": "Nope", "fontWeight": 700]))
    XCTAssertEqual(style.resolvedFont(), .systemFont(ofSize: 17, weight: .bold))
  }

  func testEveryView_isDeallocatedAfterUse() {
    let types: [LiquidGlassPlatformView.Type] = [
      LiquidGlassActivityIndicatorPlatformView.self, LiquidGlassButtonPlatformView.self,
      LiquidGlassButtonGroupPlatformView.self, LiquidGlassColorPickerPlatformView.self,
      LiquidGlassContainerPlatformView.self, LiquidGlassDatePickerPlatformView.self,
      LiquidGlassLayerPlatformView.self, LiquidGlassMenuPlatformView.self,
      LiquidGlassNavigationBarPlatformView.self, LiquidGlassPageControlPlatformView.self,
      LiquidGlassProgressViewPlatformView.self, LiquidGlassSearchBarPlatformView.self,
      LiquidGlassSegmentedControlPlatformView.self, LiquidGlassSliderPlatformView.self,
      LiquidGlassStepperPlatformView.self, LiquidGlassTabBarPlatformView.self,
      LiquidGlassTogglePlatformView.self, LiquidGlassToolbarPlatformView.self,
    ]
    for type in types {
      weak var leaked: LiquidGlassPlatformView?
      autoreleasepool {
        let view = type.init(
          frame: CGRect(x: 0, y: 0, width: 200, height: 60), viewId: 1, arguments: ["title": "T"],
          messenger: NoopBinaryMessenger())
        leaked = view
      }
      XCTAssertNil(leaked, "\(type) leaks")
    }
  }

  func testButton_reportsRoomForItsLabel() throws {
    func width(_ title: String) throws -> Double {
      let view = LiquidGlassButtonPlatformView(
        frame: CGRect(x: 0, y: 0, width: 44, height: 50), viewId: 1,
        arguments: ["title": title, "sfSymbolName": "star", "height": 50], messenger: NoopBinaryMessenger())
      var reply: Any?
      view.handle("getIntrinsicSize", LiquidGlassArguments(nil)) { reply = $0 }
      return try XCTUnwrap((reply as? [String: Double])?["width"])
    }
    let label = ("Get started now" as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 17)]).width
    XCTAssertGreaterThan(try width("Get started now"), Double(label) + 32)
    XCTAssertLessThan(try width("Go"), try width("Get started now"))
  }

  func testStepper_movesToADisjointRange() {
    let view = LiquidGlassStepperPlatformView(
      frame: .zero, viewId: 1, arguments: ["min": 0, "max": 10, "value": 5], messenger: NoopBinaryMessenger())
    // UIKit throws if the minimum passes the maximum in between.
    call(view, "setRange", ["min": 100, "max": 200, "step": 1])
    call(view, "setRange", ["min": 0, "max": 10, "step": 1])
    let stepper = view.view().subviews.first as? UIStepper
    XCTAssertEqual(stepper?.minimumValue, 0)
    XCTAssertEqual(stepper?.maximumValue, 10)
  }

  func testDatePicker_survivesEveryModeAndStyleChange() {
    let view = LiquidGlassDatePickerPlatformView(
      frame: .zero, viewId: 1, arguments: ["mode": 0, "style": 1], messenger: NoopBinaryMessenger())
    for mode in 0...2 {
      for style in 0...2 { call(view, "updateConfig", ["mode": mode, "style": style]) }
    }
    call(view, "setLimits", ["minimumDate": 0])
    let picker = view.view().subviews.first as? UIDatePicker
    XCTAssertNotNil(picker?.minimumDate)
    call(view, "setLimits", ["minimumDate": NSNull()])
    XCTAssertNil(picker?.minimumDate)
  }

  func testSegmentedControl_keepsSelection_whenLabelsChange() {
    let view = LiquidGlassSegmentedControlPlatformView(
      frame: .zero, viewId: 1, arguments: ["labels": ["A", "B", "C"], "selectedIndex": 2],
      messenger: NoopBinaryMessenger())
    let control = view.view().subviews.first as? UISegmentedControl
    call(view, "updateSegments", ["labels": ["X", "Y", "Z"]])
    XCTAssertEqual(control?.selectedSegmentIndex, 2)
    call(view, "updateSegments", ["labels": ["X", "Y"]])
    XCTAssertEqual(control?.selectedSegmentIndex, 1)
  }

  func testLayer_addsMovesAndRemovesShapes() throws {
    let view = LiquidGlassLayerPlatformView(
      frame: CGRect(x: 0, y: 0, width: 200, height: 200), viewId: 1, arguments: ["spacing": 8],
      messenger: NoopBinaryMessenger())
    let content = try XCTUnwrap(view.view().subviews.first as? UIVisualEffectView).contentView
    let shape: [String: Any] = ["id": 1, "x": 10, "y": 20, "width": 100, "height": 50, "config": ["shape": "capsule"]]
    call(view, "updateShapes", ["shapes": [shape]])
    XCTAssertEqual(content.subviews.map(\.frame), [CGRect(x: 10, y: 20, width: 100, height: 50)])
    call(view, "updateShapes", ["shapes": [["id": 1, "x": 0, "y": 0, "width": 40, "height": 40]]])
    XCTAssertEqual(content.subviews.map(\.frame), [CGRect(x: 0, y: 0, width: 40, height: 40)])
    call(view, "removeShapes", ["ids": [1]])
    XCTAssertTrue(content.subviews.isEmpty)
  }

  func testTabBar_updatesInPlace() {
    let tabs = [["label": "A", "sfSymbolName": "house"], ["label": "B", "sfSymbolName": "gear"]]
    let config = LiquidGlassTabBarConfig(arguments: ["tabs": tabs, "index": 1])
    let view = LiquidGlassNativeTabBarControllerView(config: config, onTabSelected: { _ in }, onActionButtonPressed: {})
    view.updateBadges([["badgeValue": "3"], ["showBadge": true]].map { LiquidGlassArguments($0) })
    XCTAssertEqual(view.tabBarController.tabs.map(\.badgeValue), ["3", ""])
    view.setUserInterfaceStyle(.dark)
    XCTAssertEqual(view.tabBarController.overrideUserInterfaceStyle, .dark)
    view.setAccessory(.init(LiquidGlassArguments(["title": "Song"])), animated: false)
    XCTAssertNotNil(view.tabBarController.bottomAccessory)
    view.setAccessory(nil, animated: false)
    XCTAssertNil(view.tabBarController.bottomAccessory)
  }
}
