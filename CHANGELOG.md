# Changelog

## 0.4.0

### Breaking

- **`LiquidGlassSearchScaffold` removed.** It never showed its `tabBuilders`: the native view covered the screen with empty pages. Use `LiquidGlassTabBar` with `LiquidGlassSearchBar`.
- **`LiquidGlassIconButton`** and **`LiquidGlassButton.shrinkWrap`** removed, both deprecated earlier. Use `LiquidGlassButton.icon`, and drop `shrinkWrap`, which had no effect.
- **`LiquidGlassToolbar.shadowColor`** and **`LiquidGlassSearchBar.glassEffectUnionId` / `glassEffectId`** removed. They had no effect on iOS 26+.
- Toggle, stepper and segmented control are now truly controlled: if `onChanged` does not lead to a rebuild with the new value, the control goes back. Before, it kept showing a value your app had rejected.
- `LiquidGlassContainer` shows its child without glass below iOS 26 and on other platforms, as documented. It used to drop the child.

### New

- **`LiquidGlassLayer`** draws the glass of all `LiquidGlassContainer`s below it in one native view instead of one each, and can merge neighbouring shapes.
- **`LiquidGlassPageControl`**, a native `UIPageControl`.
- `LiquidGlassTabBar.accessory`: the system's bottom accessory, like the mini player in Music.
- `LiquidGlassNavigationBar`: `subtitle`, and per item `badgeValue`, `showBadge`, `isProminent`, `enabled`, plus `IconData` and asset icons.
- `LiquidGlassMenu`: glass triggers (`style`), and per item `subtitle`, `isChecked`, `isInline`.
- `LiquidGlassSlider`: `onChangeEnd`, `neutralValue`, `showThumb`.
- `LiquidGlassButtonStyle.clearGlass`, `LiquidGlassSheetDetent.fit`, `title` / `message` for popovers, and `dismissed` / `isActive` on sheet and popover handles.
- VoiceOver labels: `semanticLabel` on toggle, slider, menu and grouped buttons; `LiquidGlassButton.tooltip` is now read out.

### Fixed

- `LiquidGlassButton` was drawn ~30 pt beside its position and could not be tapped when it was created during a rotation ([#27](https://github.com/tienanh306201z/native_liquid_glass/issues/27)). All SwiftUI-backed views now ignore the window's safe area, which Flutter has already applied.
- After showing two of alert, sheet and popover, the first one never got its result: `await LiquidGlassAlert.show(...)` could hang forever.
- An alert closed by tapping outside of it (action sheets on iPad) now returns null instead of hanging.
- `LiquidGlassSheet.builder` and `LiquidGlassPopover.builder` never had an effect and are deprecated. A native sheet cannot host Flutter widgets.
- Sheets and popovers no longer paint an opaque background over the system's glass, and popovers stay popovers on iPhone.
- Two changes to a widget in quick succession could drop the second one.
- Slider: `thumbColor` and `trackBackgroundColor` were ignored on iOS 26+. Segmented control: so was `color`.
- Clearing a color (setting it back to null) now restores the system default on every widget.
- `LiquidGlassTabBar` no longer recreates its native view when the theme changes.
- `LiquidGlassNavigatorObserver` no longer throws `MissingPluginException` outside iOS.
- `LiquidGlassSearchBar`: `placeholderColor` is applied, `onChanged` fires once when clearing, and style changes reach the live view.

### Performance

- Eight cards in a `LiquidGlassLayer` raster in about 0.6 ms per frame while scrolling, against 1.4 ms as eight separate views and 0.5 ms without any glass (iOS 27 simulator, debug build, median).
- `LiquidGlassContainer`, slider and segmented control use UIKit directly instead of a SwiftUI host, which makes creating and laying them out roughly 1.5 to 4 times as fast in the same setup. Only custom container paths still need SwiftUI. The toggle moved to UIKit too, without a measurable gain.
- Decoded icons are cached natively and rasterized once in Dart, also when several widgets ask for the same one at the same time.
- Rebuilding with unchanged values sends nothing to the native side, and each change sends only what changed.
- **No native dependencies.** SVGKit and CocoaLumberjack are gone; SVG icons are rasterized with `flutter_svg`, which was already a dependency.
- `example/lib/benchmark.dart` measures creation, mount and scroll cost.

### Package

- `Package.swift` declares `FlutterFramework`, which newer Flutter versions ask for.

## 0.3.2

### Compatibility — no more deprecated `material.dart` imports

- Flutter 3.47 deprecated `package:flutter/material.dart` and `cupertino.dart` in favour of the standalone `material_ui` / `cupertino_ui` packages, and pub.dev's analysis flagged all 24 imports (150/160 pub points). The package now builds on the widgets layer only, so apps on Flutter 3.47+ see no deprecation infos coming from it.
- The fallbacks used below iOS 26 (`LiquidGlassActivityIndicator`, `LiquidGlassProgressView`, `LiquidGlassStepper`, SF-symbol icons) are now drawn with plain widgets that match the previous iOS look. No API changes.
- `LiquidGlassTabBar` keeps one material import for `Theme.of(context).brightness`, which has no widgets-layer equivalent. Moving to `material_ui` needs Flutter >= 3.47, while this release still supports Flutter >= 3.41.

### Foldables — verified on iPhone Duo

- Tested on the iOS 27.2 iPhone Duo simulator folded (cover display), unfolded (inner display), half-open, and while folding/unfolding with the app running. Every widget on the Showcase page re-lays out live, and `LiquidGlassTabBar` stays a bottom bar on the wide inner display instead of UIKit's iPad-style top tab bar or sidebar. No code changes were needed.

### Package

- Code formatted with `dart format` (`page_width: 120`, set in `analysis_options.yaml`).
- pub.dev description and topics reworded so the package is easier to find when you search for *Liquid Glass*: `liquid-glass`, `ios`, `cupertino`, `glassmorphism`, `widget`.

## 0.3.1

### Docs

- README rewritten as a landing page: pitch, hero screenshots (light/dark), *why native* and the trade-offs up front, a 30-second quick start, a linked widget table with a screenshot gallery, then the full per-widget usage, *things to know* (platform support and fallbacks, overlay suppression, theme brightness, performance, limitations) and the extras. Every usage snippet from 0.3.0 is preserved verbatim. Fixes the stale `^0.2.7` install snippet and the outdated claim of a Flutter fallback on non-iOS platforms (widgets render an empty `SizedBox` there).
- `screenshots:` added to `pubspec.yaml` so pub.dev shows the gallery. All images are captured from the example app on an iOS 27.0 simulator.

### Example

- New **Showcase** page (first catalog entry): every widget composed on one screen over a real gradient background, with an in-bar theme toggle. Source of the README hero image.
- `LiquidGlassButtonGroup` preview no longer overflows on small screens.

## 0.3.0

### `LiquidGlassTabBar` — `onTabSelected` no longer fires for selections Flutter made itself

- On iOS 26+ the bar is built with the `UITab` API, and `UITabBarController` invokes its delegate **synchronously for programmatic selection changes too**, not just for user taps. Two paths leaked that back to Flutter as `onTabSelected`:
  - **View creation.** Assigning `tabs` and the initial `selectedTab` during setup ran with the delegate already attached, so every cold start — and every platform-view recreation (hot reload, theme flip, structural item change) — delivered a spurious `onTabSelected` (usually `0`) before anyone touched the bar. Apps that play a haptic or run "re-tap current tab" logic in the callback fired it on launch; apps that pop their navigation stack on tab selection lost their stack on hot reload ([#15](https://github.com/tienanh306201z/native_liquid_glass/issues/15)). The delegate is now attached only after the initial selection is applied. Thanks to [@abdallah-odeh](https://github.com/abdallah-odeh) for the fix and the XCTest coverage ([#18](https://github.com/tienanh306201z/native_liquid_glass/pull/18)).
  - **`currentIndex` changed from Dart.** `setSelectedIndex` (sent when the app changes `currentIndex` itself — deep link, programmatic navigation, selection rollback) selected the tab natively and the delegate echoed it straight back, so the app's own state change came back as a "tap". Programmatic selections are now flagged for the duration of the call and ignored by the delegate; user taps afterwards still reach Flutter.
- Verified with XCTest on the iOS 27 simulator: the setup-leak tests fail on 0.2.15 and pass now, and two new tests pin the `setSelectedIndex` echo.

### `LiquidGlassNavigationBar` — new `brightness` option to pin the bar to the app theme

- The bar resolves its dynamic colors (title, bar-button glyphs, glass background) against the **device** appearance, like any UIKit bar. Apps that drive their own `ThemeMode` could end up with a white title on a light page — the "title is always white in light mode" report in [#17](https://github.com/tienanh306201z/native_liquid_glass/pull/17) ([#20](https://github.com/tienanh306201z/native_liquid_glass/issues/20)). `LiquidGlassNavigationBar.brightness` now lets you pass `Theme.of(context).brightness`; the value is sent in `creationParams` and pushed live over `setBrightness` when it changes, without recreating the platform view. **Default is unchanged**: leave it null and the bar keeps following the device. Verified on the iOS 27 simulator with the device appearance forced to dark, plus four XCTests.

### `LiquidGlassNavigationBar` — bar button items now pick up `tintColor`

- Liquid Glass bar button items don't inherit `UINavigationBar.tintColor` for their glyph/label color — each `UIBarButtonItem` needs its own `tintColor` set. Leading/trailing items were rendering in the system default tint regardless of the `tintColor` passed to the widget. Items now get `tintColor` applied at creation, and existing items are re-tinted when `tintColor` is updated (including cleared back to `nil` on removal).

### `titleTextStyle` — `color` support

- `LiquidGlassNavigationBar.titleTextStyle` now accepts `TextStyle.color`, applied as `.foregroundColor` in the title's `NSAttributedString` attributes (both regular and large title). Previously only `fontSize`, `fontWeight`, `fontFamily`, and `letterSpacing` were forwarded.
- Both navigation bar changes by [@abdallah-odeh](https://github.com/abdallah-odeh) ([#17](https://github.com/tienanh306201z/native_liquid_glass/pull/17)).

### Docs

- Documented the performance trade-off of hosting a native `UiKitView` on a Flutter screen (see README → *Performance*), prompted by [#16](https://github.com/tienanh306201z/native_liquid_glass/issues/16).

## 0.2.15

### Container & toolbar — no more mis-shaped first frame

- `LiquidGlassContainer` and `LiquidGlassToolbar` no longer draw the glass material while their platform view still has a zero / degenerate size. A platform view is created before Flutter has committed its final layout, so the first geometry pass could bake a wrong corner radius into the shape — `capsule` and `circle` derive it from `min(w, h) / 2`, so the pill rendered square-cornered or clipped until layout settled. This was visible as an incompletely rendered button during bottom-sheet presentation and page transitions ([#9](https://github.com/tienanh306201z/native_liquid_glass/issues/9)). The draw is now skipped until the size is usable: a transparent frame instead of a mis-shaped one.

### `LiquidGlassMenu` — single trigger per screen (gesture fix + documented limitation)

- Removed the `LongPressGestureRecognizer` from the trigger's `UiKitView` gesture claim. The native side sets `showsMenuAsPrimaryAction = true`, so UIKit already runs its own interaction to open the menu on press-and-hold; claiming long-press on the Flutter side as well put two owners on one gesture. When UIKit presents the menu it takes over touch delivery in its own window, so the Flutter recognizer could stop receiving touch-up or cancel and leave an unresolved entry in the gesture arena — the suspected cause of multiple triggers interfering with each other ([#11](https://github.com/tienanh306201z/native_liquid_glass/issues/11)). Every other platform view in the package declares tap only; the menu was the sole exception. **Not verified against a reproduction** — please report back if multiple triggers are still unreliable.
- Documented that the widget is meant for **one trigger per screen**. Multiple instances (e.g. one per `ListView` row) are not supported — the conflict sits below the widget tree, so Dart-side state cannot work around it. For per-row menus, use `PopupMenuButton` or `CupertinoContextMenu`.

### Tests

- Fixed six stale widget tests that had been failing since before 0.2.14. They asserted a Flutter fallback for `LiquidGlassButton` (`FilledButton` / `IconButton`, tappable, invoking the callback) that the package no longer renders — off iOS 26+ the widgets return an empty `SizedBox`. The tests now pin that contract down instead, and a new test covers `LiquidGlassMenu`'s empty render, since its docstring had promised a `PopupMenuButton` fallback that never existed. `flutter test` is green again (12/12).

### Docs

- `LiquidGlassMenu`'s docstring no longer claims it applies Liquid Glass effects. The trigger is a plain system `UIButton`; the glass appearance belongs to the system menu popup that UIKit presents in its own window.
- Corrected the same docstring's claim that non-iOS platforms fall back to `PopupMenuButton` — they render an empty `SizedBox`.
- Documented that overlay suppression only covers transitions that push a route. Switching tabs with an `IndexedStack` / `TabBarView` stays on the same route, so the automatic path doesn't fire and the glass can flash a flat dark tone for a frame; the README now shows how to wrap those transitions with `NativeLiquidGlassLifecycle` ([#9](https://github.com/tienanh306201z/native_liquid_glass/issues/9)).

## 0.2.14

### Tab bar — fix compilation against pre-iOS 26.1 SDKs

- `UITab.selectedImage` and `UISearchTab.selectedImage` only exist in the iOS 26.1 SDK. They were guarded with a runtime `#available(iOS 26.1, *)` check, which gates execution but **not** compilation, so the plugin failed to build on any Xcode shipping an older SDK (missing-symbol error).
- The selected image is now applied via KVC (`setValue(_:forKey: "selectedImage")`) under the same availability guard — it compiles against any SDK and still applies the selected image at runtime on iOS 26.1+, matching the dynamic-fallback pattern already used for `prominentTabIdentifier`.
- Thanks to [@WudgeJalk](https://github.com/WudgeJalk) for the report and fix ([#7](https://github.com/tienanh306201z/native_liquid_glass/issues/7), [#8](https://github.com/tienanh306201z/native_liquid_glass/pull/8)).

## 0.2.13

### Tab bar — restore the split `iosActionButton` on iOS 27

- On iOS 27 the action button was merged into the main tab bar as a regular item. iOS 27 removed UIKit's automatic separation of the legacy `.search` system item; the detached look is now opt-in via `UITabBarController.prominentTabIdentifier`.
- The tab bar is now built with the `UITab` API on iOS 26+: regular tabs become `UITab`s and the action button becomes a `UISearchTab` (which iOS 26 renders detached); on iOS 27 the action tab is additionally marked as the prominent tab.
- Apps built with Xcode 26 still get the split when running on iOS 27: the prominent-tab setter is reached dynamically when the SDK is older than iOS 27 (`#if compiler(>=6.4)` guards the direct call).
- iOS 18 and below keep the previous `UITabBarItem`-based construction unchanged.

## 0.2.12

### Tab bar — update badge values live instead of recreating the view

- Changing a badge value (e.g. a cart/wishlist count going 1 → 2 → 3) no longer tears down and recreates the native tab bar, removing the flicker. Badge value/visibility changes are now pushed to the live view over the method channel; only structural changes (icon/label/size/badge colors) still recreate the view.

## 0.2.11

### Tab bar — fix badge colors being ignored on iOS

- `iosBadgeColor` and `iosBadgeTextColor` now apply on iOS 18+. They were previously dropped on the modern tab bar; when unset, the system red/white defaults are kept.
- Note: the badge color is shared across the bar, so if multiple items set one, the first item's color is used for all badges.

## 0.2.10

### Cross-widget performance & correctness pass

Fixes from a full audit of every widget (Dart + native Swift).

- **Eliminated native→Dart→native echo loops.** `LiquidGlassSlider`, `LiquidGlassToggle`, and `LiquidGlassSegmentedControl` now record the incoming value in their native-callback handler before invoking the user callback (matching the stepper), so a parent rebuild no longer pushes the same value straight back to native — removing a redundant channel round-trip on every drag/tap.
- **Hardened native-call handlers.** Added `mounted` guards and replaced unchecked `as` casts with safe nullable casts across tab bar, toolbar, toggle, segmented control, menu, navigation bar, search scaffold, and date picker, so callbacks can't fire after dispose and a malformed payload can't crash.
- **Native image-decode caching.** `LiquidGlassButton` and `LiquidGlassToolbar` now memoize decoded/resized icon images instead of re-decoding (incl. per-pixel alpha scans) on every render/update; button group uses stable SwiftUI identity.
- **Stale state now reaches native.** Menu updates on full item changes (not just `id`); search scaffold pushes `selectedIndex`; search bar's programmatic controls (expand/collapse/clear/setText/focus/unfocus) now work on the iOS 26 SwiftUI path; navigation bar `setStyle` can reset colors to default.
- **Presenter channel & leak fixes.** Alert and sheet now use a persistent, id-keyed handler registry on the shared presenter channel (no more clobbered handlers / hung futures); user-dismissed sheets are released via a presentation-controller delegate; popover observes its dismiss event.
- **Other fixes.** Search text changes debounced (~200 ms); SwiftUI slider range guarded against inverted/equal bounds; segmented selection clamped when labels shrink; stepper re-syncs value after a range change; container uses content equality for custom paths and memoizes creation params; date-picker timestamp uses `Int64`; color-picker swatch respects size; progress updates no longer queue overlapping animations.

## 0.2.9

### Tab bar — fix colors inverting with device appearance

- **`LiquidGlassTabBar` now follows the Flutter app theme, not the device appearance.** The native `UITabBar` previously inherited the device's Dark/Light `userInterfaceStyle`, so its background, labels, and template-tinted icons inverted whenever the device appearance differed from the app theme — most visibly after navigating to another Flutter screen and back, on tab selection, or when the system toggled Dark Mode. The widget now mirrors `Theme.of(context).brightness` to the native view's `overrideUserInterfaceStyle` and re-asserts it on reattach (`didMoveToWindow`), keeping the bar's colors stable across navigation, tab taps, and appearance changes.

## 0.2.8

### Swift Package Manager fix

- **Dash-cased SPM product name.** `ios/native_liquid_glass/Package.swift` now exposes the library product as `native-liquid-glass` (dash-cased) to match Flutter's plugin convention. Flutter's generated `FlutterGeneratedPluginSwiftPackage` references plugin products by their dash-cased name (like first-party `url-launcher-ios`), so the previous underscore-cased product failed to resolve in SPM-based Flutter iOS projects with `product 'native-liquid-glass' ... not found in package 'native_liquid_glass'`. The target/module name is unchanged, so `import native_liquid_glass` and the CocoaPods path are unaffected. Fixes #4.

## 0.2.7

### Performance overhaul (all interactive widgets)

- **TextPainter / size-estimate caching.** `LiquidGlassButton._estimateWrapContentSize` and `LiquidGlassToolbar._estimateToolbarWidth` no longer allocate a fresh `TextPainter` and run `.layout()` on every rebuild. Results are cached on a key derived from the inputs that actually affect measurement (label, text-style signature, icon presence, item spacing, resolved padding, text direction) and returned on cache hit. Biggest win on toolbars with many labeled items and buttons inside frequently-rebuilt trees (lists, animated containers).
- **`creationParams` Map caching.** Every interactive native widget (button, toolbar, button_group, tab_bar, search_scaffold, search_bar, menu, navigation_bar) now reuses the same `Map<String, Object?>` across rebuilds when the inputs haven't changed. `UiKitView.creationParams` is consumed once at native-view creation, so the previous per-build Map + nested-list allocations were pure waste — measurable pressure on the Dart GC for toolbars / button groups with many items.
- **Redundant post-creation native sync eliminated.** `_onPlatformViewCreated` previously reset `_lastConfigHash = null` and fired an immediate `updateConfig` / `updateButtons` / `updateToolbar` round-trip that re-sent exactly what `creationParams` had just delivered. Now seeds the hash from the creationParams cache key so the follow-up sync is a no-op in the common case; only fires the delta if props genuinely drifted between build and the native-view callback (e.g. a late icon payload resolved).
- **Button channel traffic halved on every prop change.** `LiquidGlassButton._syncPropsToNativeIfNeeded` now consumes the `{width, height}` already returned by the native `updateConfig` call instead of making a separate `getIntrinsicSize` round-trip after every update. Each prop change (enabled toggle, icon swap, tint change, etc.) goes from **2 channel round-trips → 1**.
- **Tab bar label-style hashing no longer allocates a Map.** `_labelStyleSignature` used to call `_buildLabelStylePayload(style)` — building an intermediate `Map` on each call — just to iterate its entries for `Object.hashAllUnordered`. Now hashes the four `TextStyle` fields directly via `Object.hash`, no Map allocation.
- **Payload-generation counter replaces manual hash-null in `LiquidGlassToolbar` and `LiquidGlassButtonGroup`.** Async icon-payload resolution no longer needs `_lastConfigHash = null` bookkeeping; bumping a generation counter that's folded into the config hash invalidates both the native-sync check and the cached creationParams map in one step.
- **Cache invalidation on `reassemble`** (hot-reload). Every widget that holds cached estimates / params now clears them in `reassemble` so code changes to measurement constants take effect without a full restart.

### Native touch forwarding — "stuck press" fix

- **Root cause.** Several widgets' `UiKitView` declared no `gestureRecognizers` factory. Flutter's default lazy-forwarding pipeline for platform views then buffered touches, and on taps where the arena resolved late the release event could arrive as a cancel (or not at all) — the most visible symptom being `LiquidGlassButton` scaling up on the interactive glass press and never returning because the press/release pair wasn't clean.
- **Fix.** Every interactive native view now declares the gesture recognizers its native side actually needs:
  - `LiquidGlassButton` / `LiquidGlassButtonGroup` / `LiquidGlassToolbar` / `LiquidGlassTabBar` / `LiquidGlassSearchScaffold` / `LiquidGlassNavigationBar` / `LiquidGlassColorPicker` — `TapGestureRecognizer`.
  - `LiquidGlassMenu` — `TapGestureRecognizer` + `LongPressGestureRecognizer` (native `UIMenu` opens on either).
  - `LiquidGlassSearchBar` — `TapGestureRecognizer` + `HorizontalDragGestureRecognizer` (text-field focus taps + selection-handle drag).
  - `LiquidGlassDatePicker` — `TapGestureRecognizer` + vertical & horizontal drag (wheel-style spinners specifically needed this; without it the wheel could jam mid-spin).
- With the native view claiming the gesture arena up-front, the full down → up sequence reaches the SwiftUI button every press, so the interactive glass scale always has a clean release to animate against.

### LiquidGlassContainer — native press animation

- **Press feedback moved from Flutter to native.** The interactive spring scale previously ran Flutter-side via `SpringBuilder` + `Transform.scale`, which rebuilt the widget tree on every frame of the animation. That path has been removed.
- **New native path**: `GestureDetector` forwards two edge events per tap (`setPressed(true)` on down, `setPressed(false)` on up/cancel) via the method channel. The SwiftUI view model flips `@Published var isPressed` inside `withAnimation(.bouncy(duration: 0.35, extraBounce: 0.0))`, and the body applies `.scaleEffect(isPressed ? 1.04 : 1.0)`. CoreAnimation drives the spring; Flutter does zero per-frame work, and the platform view never gets a per-frame transform applied to it.
- Visual result matches Apple's `Glass.interactive()` press feel on `LiquidGlassButton` / `LiquidGlassToolbar` — visible overshoot on release, snappy press-down — so a container sitting next to a native button reads as a single system.
- `.interactive()` on non-interactive containers is a no-op (identity transform at rest), so the change costs nothing for non-pressable containers.

## 0.2.6

### Glass overlay suppression (automatic)

- **New**: all glass platform views automatically hide when a Flutter overlay (bottom sheet, dialog, page push) covers them, preventing the native glass from bleeding through Flutter-drawn content. Glass items *inside* the overlay stay visible.
- Uses `ModalRoute.of(context).isCurrent` — fully automatic, zero setup required. Each widget manages its own visibility via the new `LiquidGlassRouteSuppression` mixin.
- Two suppression layers that can coexist:
  - **Route-based (automatic)**: per-widget, driven by Flutter's `InheritedWidget` mechanism. Works with any navigator, handles nested popups via the route's own `isCurrent` state.
  - **Global (manual)**: `NativeLiquidGlassLifecycle.suppressGlassEffects()` / `.unsuppressGlassEffects()` for custom overlays that don't use the Navigator. Reference-counted for safe nesting.
- Optional `LiquidGlassNavigatorObserver` still available for apps that prefer the observer pattern.
- Example app: container preview page now includes "Bottom Sheet" and "Push Screen" test buttons.

## 0.2.5

### LiquidGlassContainer
- Add `LiquidGlassConfig.backgroundColor` — a solid color drawn **inside the same shape** but **behind** the glass material. Two complementary effects:
  - **Density**: the alpha channel controls how dense the glass reads. `Color(...).withValues(alpha: 0.4)` gives a denser pill than the bare-glass default; `alpha: 1.0` produces an effectively solid colored surface with the glass material's highlight + shadow on top. Apple's iOS 26 `Glass` API doesn't expose a density/intensity knob, so this controlled backdrop is the supported way to thicken the visible material.
  - **Stable color**: fixes the "colors below the glass appear inverted as I scroll" issue on iOS 26. The Liquid Glass material runs an adaptive-contrast pass that samples the brightness of whatever's behind it and inverts the material's tone for legibility — over varying Flutter content this can read as flickering. With `backgroundColor` set, the glass refracts your fixed backdrop instead and stays stable.
- iOS implementation: rendered as `shape.fill(color)` inside a `.background { ... }` modifier applied **after** `.glassEffect(...)`, so the z-order is `backdrop → glass material → border overlay → Flutter child`. The backdrop uses the same `BuiltInGlassShape` / `AnimatableCustomPathShape` reference as the glass fill, so it animates with shape changes (corner radius, custom-path morph) under `animateChanges: true`.

## 0.2.4

### Custom border
- Add new `LiquidGlassBorder` class (shared) — a stroked outline that follows the widget's underlying shape (capsule, rounded rect, circle, or custom path). Exposes `color` and `width`. Exported from `package:native_liquid_glass/native_liquid_glass.dart`.
- `LiquidGlassContainer`: new `LiquidGlassConfig.border` field. Border traces every supported shape including animatable custom paths (the stroke animates with the shape via the same `animatableData` used by the glass fill).
- `LiquidGlassButton`: new `border` widget property on both constructors (text + icon-only). Stroke follows `borderRadius` (capsule when null, rounded rect otherwise).
- `LiquidGlassToolbar`: new `border` widget property. Applied **per capsule** so every pill in a split toolbar gets the same outline.
- iOS side: border renders as `shape.stroke(color, lineWidth:)` inside an `.overlay { ... }` after `.glassEffect(...)`, so the stroke sits on top of the glass material and matches the fill geometry exactly.

### LiquidGlassContainer
- Fix: re-added the `GlassEffectContainer(spacing: 0)` wrapper around the container's SwiftUI body. This was claimed in the 0.2.0 CHANGELOG but the actual wrapping was missing from the shipped code, with three visible consequences: (a) `Glass.clear` rendered as a frosted white panel in light mode instead of the proper translucent material, (b) `glassEffectUnion(id:)` / `glassEffectID(_:)` — applied via `applyLiquidGlassContainerModifiers` — silently did nothing because they require a `GlassEffectContainer` ancestor, and (c) interactive glass under-rendered. All three now work as documented.
- Defensive: `hostingController.view.clipsToBounds = false` (and `layer.masksToBounds = false`) so the glass material's subtle drop-shadow doesn't clip at the host-view boundary (matches the toolbar's existing treatment).
- Doc: clarified that `glass.interactive()` on the native side is effectively dead because the `UiKitView` is wrapped in `IgnorePointer` to let Flutter child widgets inside the container still receive taps. Touches never reach the native glass view, so the visual press feedback is produced Flutter-side via `SpringBuilder` + `Transform.scale`. The `.interactive()` call is kept anyway because it subtly adjusts the baseline material, keeping the rendered look consistent with `LiquidGlassButton` / `LiquidGlassToolbar`.

## 0.2.3

### LiquidGlassButton
- Fix: the Dart-side wrap-content estimator (`_estimateWrapContentSize`) was measuring text with a hardcoded `TextStyle(fontSize: 17, fontWeight: .w600)` and ignoring `widget.labelTextStyle`. That mismatched what the native `UIButton` actually renders when the caller passes a scaled `labelTextStyle` (e.g. a ScreenUtil-scaled style on iPad) — the button would sit at a stale estimated width until the async `getIntrinsicSize` round-trip caught up, which in timing-sensitive layouts looked like the button was "frozen" at the wrong width. Estimator now resolves `labelTextStyle.fontSize` / `.fontWeight` / `.fontFamily` / `.letterSpacing` before measuring, falling back to the 17pt / semibold iOS default only when the caller omits them.
- Deprecated: `LiquidGlassButton.shrinkWrap`. The field was never wired into layout — it's a no-op — but was documented as functional, which was misleading. Actual wrap-content behavior comes from leaving `width: null` (triggers an `UnconstrainedBox` internally). Now `@Deprecated` with the correct guidance; retained for source compatibility.

### SVG asset icons
- Fix: `NativeLiquidGlassIcon.asset(...)` no longer crashes the app when the SVG has a wide viewBox (e.g. `0 0 1000 1000`) being rendered into a small icon target (e.g. 20pt). The button and toolbar decoders previously called `svgImage.size = CGSize(width: iconSize, height: iconSize)` before reading `.uiImage`, which triggers an SVGKit rendering crash at very small scale factors with certain SVG content (transforms, gradients, path numerics). Both decoders now let SVGKit render at the SVG's natural viewBox size and scale down with UIKit (matching what the tab bar decoder already does), plus gate on the rendered image having a non-zero size.

### LiquidGlassToolbar
- `height` now maps 1:1 to the visible glass bar height. Reverted the 12pt vertical overflow padding added in 0.2.0 — the outer widget footprint now equals `widget.height` with no implicit margin. Setting a small `height` (e.g. 32) actually shrinks the bar instead of just shrinking the surrounding padding.
- Dropped the implicit 44pt minimum height on toolbar items (only the horizontal 44pt floor is kept for a comfortable tap target), so heights below 44 truly shrink the bar.
- Each capsule now snaps to an explicit `height` (from the Flutter-supplied `widget.height`) instead of relying on `.frame(maxHeight: .infinity)`, which didn't always force the full height through every SwiftUI layout path.
- Add `itemSpacing` parameter (default `8`, in points) — the horizontal gap between adjacent items. Implemented as `itemSpacing / 2` of horizontal padding per item, so `itemSpacing` is both the gap between adjacent items and the inset from each end of the capsule.
- Add `padding` parameter (`EdgeInsetsGeometry`, default `EdgeInsets.zero`) applied **inside each glass capsule** (CSS-style padding of the capsule container), so the pill grows around its items rather than inserting an outer margin around the widget. In wrap-content mode the widget still wraps the capsule(s) tightly. Horizontal padding is the typical use; vertical padding shrinks the item content area while the capsule keeps `height`. Supports `EdgeInsetsDirectional` for RTL.
- Fix: wrap-content (`width: null`) no longer silently swells to the parent's width when the toolbar sits inside a tight-horizontal parent (e.g. `Column(crossAxisAlignment: .stretch)` or a `Padding` inside one). Flutter clamps a child's preferred size up to the parent's tight constraint; that left the `UiKitView` wider than the capsule(s) and rendered the leftover space as if `padding`/`itemSpacing` had leaked *outside* the glass pill. The widget now wraps itself in `UnconstrainedBox(constrainedAxis: Axis.vertical, alignment: Alignment.center)` in wrap-content mode, so the bar shrinks to the estimated content width and centers within its parent slot (matching Apple's iOS 26 floating-toolbar visual). Pass `width: double.infinity` for explicit fill-parent.
- `width: null` now **auto-promotes to fill-parent** when [items] contains a flexible `LiquidGlassToolbarSpacer`. Without this, a flex spacer in wrap-content mode silently collapsed to `0` and left the split capsules stuck together at one edge — almost never what a caller using a flex spacer wants. With a flex spacer in items, the toolbar now fills the parent's width so the spacer can distribute the capsule groups (the iOS 26 split-toolbar pattern). Without a flex spacer, wrap-content behavior is unchanged.
- **Behavior change:** `LiquidGlassToolbarSpacer(flexible: false, width: X)` now also splits the toolbar into separate capsules (with an `X`-point fixed gap between them), matching the behavior of flexible spacers. Previously fixed spacers stayed inside one capsule as an in-pill gap; now both spacer kinds produce the iOS 26 split-toolbar pattern. The `flexible` flag controls only whether the *gap* between capsules is variable (`Spacer()`) or a fixed width.
- Fix: the leading capsule in a split toolbar (items separated by a flexible `LiquidGlassToolbarSpacer`) is no longer clipped/invisible. Each `ToolbarGroupCapsule` now wraps its own `.glassEffect(.regular.interactive(), in: Capsule())` in a dedicated `GlassEffectContainer(spacing: 0)`. A single shared outer container was merging sibling pills into one fused surface and clipping the leading one; omitting the container entirely left `Glass.interactive()` without the compositing context it needs to render fully (which is why other interactive-glass widgets like `LiquidGlassButton` always pair `.interactive()` with a `GlassEffectContainer`). Per-capsule containment gives each pill an independent, fully-rendered glass surface.

### LiquidGlassButton
- Fix: icon-only buttons with `size: null` and text buttons with `width: null` no longer swell to the parent's width when placed inside a tight-horizontal parent. Same `UnconstrainedBox(constrainedAxis: Axis.vertical)` treatment as the toolbar — this was observable on iPad where layout contexts more often pass tight horizontal constraints. Pass an explicit `size` / `width` (or `double.infinity`) to opt out.

## 0.2.0

### SVG Path Utility
- Add `SvgPathExtension` on `String` for converting SVG path data into Flutter `Path` or `LiquidGlassConfig.customPath` ops.
- `toPath()` / `toPathScaled({viewBox, target})` — parse SVG path data into a Flutter `Path`, with optional scaling.
- `toLiquidGlassPath()` — parse directly into `List<LiquidGlassPathOp>` for `LiquidGlassConfig.customPath`.
- `toLiquidGlassPathScaled({viewBox, target})` — handles non-zero-origin viewBoxes (e.g. `"1 0 24 226"`) by translating then scaling every coordinate.
- Accepts paths with leading whitespace, newlines, comments, or stray characters (everything before the first `M`/`m` is stripped).
- Quadratic Béziers are normalized to cubic Béziers to match the native iOS path rendering.
- Add `path_parsing: ^1.1.0` as a direct dependency.

### LiquidGlassContainer
- Wrap SwiftUI glass content in `GlassEffectContainer` so `Glass.clear` renders with its proper translucent appearance in light mode instead of falling back to a frosted white panel, and so `glassEffectUnionId` / `glassEffectId` modifiers work as documented.
- Press feedback on `interactive: true` now scales **up** to 1.04 (was: down to 0.96) so it visually mirrors the "spring out" aesthetic of Apple's native `Glass.interactive()` used by `LiquidGlassButton` and `LiquidGlassToolbar`. The container can't use native `.interactive()` directly (its `UiKitView` is `IgnorePointer`-wrapped so Flutter child widgets inside can still receive taps), so this keeps the press-response visually consistent across the plugin. Same `LiquidGlassSpring.interactive()` preset as before.

### LiquidGlassButton
- `LiquidGlassButton.icon` now wraps its content when `size` is not provided, matching Flutter button semantics. The default for `size` changed from `50` to `null`; when null, the button is sized from `iconSize` plus a minimum 44pt touch target, then refined to the native intrinsic size reported by the platform view. **Breaking** for callers that relied on the implicit `size: 50` default — pass `size: 50` explicitly to preserve the old behavior.
- The native `getIntrinsicSize` round-trip now runs for icon-only buttons too (previously only text buttons requested it), so icon buttons with null `size` settle to the exact size Apple's Liquid Glass rendering prefers.

### LiquidGlassTabBar
- Fix: per-tab `selectedItemColor` (from `LiquidGlassTabItem.selectedItemColor`) no longer reverts to the global `selectedItemColor` after a Flutter navigation push/pop. The tab bar's `UITabBarAppearance.selected` colors are now kept in sync with the currently-applied per-tab tint, and the tint is re-applied when the view re-attaches to a window.

### LiquidGlassToolbar
- On iOS 26+ the toolbar is now rendered as a SwiftUI `HStack` with `.glassEffect(.regular, in: Capsule())` (hosted via `UIHostingController`). `height` now actually resizes the visible Liquid Glass bar — previously the underlying `UIToolbar` locked its glass rendering to the system-intrinsic 44pt and any extra height became transparent padding.
- Each run of items between flexible `LiquidGlassToolbarSpacer`s is now rendered as its own independent glass capsule, matching the iOS 26 split-toolbar pattern (multiple floating pill bars side-by-side). Fixed spacers stay inside their group as internal gaps.
- Press feedback now uses Apple's native `Glass.regular.interactive()` on each capsule — the same mechanism `LiquidGlassButton` uses. iOS 26's system handles the spring-out + tint response internally, so behavior (timing, scale, damping) is identical across `LiquidGlassButton`, `LiquidGlassButtonGroup`, and `LiquidGlassToolbar`. Sibling capsules in a split toolbar are unaffected when one is pressed.
- Fix: `LiquidGlassToolbarItem.tintColor` now actually colors the item's icon/text. Previously `.tint(...)` was applied to the item's `Button`, but our custom `ButtonStyle` only re-emits `configuration.label`, so the tint never reached the `Image`/`Text`. Tint is now applied directly via `.foregroundStyle(color)` on the visible element.
- **Breaking:** removed `LiquidGlassToolbarItem.style` and the `LiquidGlassToolbarItemStyle` enum. Text items now render with `LiquidGlassToolbar.labelTextStyle`'s weight (or `.regular` if none supplied) — there's no longer a `.done` bold variant. If you need bold text for a specific item, pass a `labelTextStyle` on the whole toolbar.
- The widget now reserves vertical overflow padding so the capsule's drop shadow and spring scale-down are not clipped. The visible bar still honors the supplied `height`; only the outer widget footprint grows to accommodate the overflow.
- Item spacing tightened to match UIToolbar's visual rhythm (minimum 44pt hit targets with 4pt inter-item padding instead of the previous 12pt HStack gap).
- Add optional `width` parameter. When null (default), the toolbar **wraps its content** — width is estimated from item sizes (`TextPainter` for labels, `iconSize` for icons, fixed spacer widths, plus glass overflow padding). Pass `double.infinity` or wrap in `Expanded` for full-parent-width behavior. Flexible spacers only expand when an explicit or `double.infinity` width is provided; in wrap-content mode they collapse to 0.
- On iOS 15–25 the existing `UIToolbar` path is kept as a fallback (still constrained to 44pt, which matches the non-Liquid-Glass system behavior).

## 0.1.0

### Spring Animation System
- Add `LiquidGlassSpring` with four presets: `bouncy`, `snappy`, `smooth`, `interactive`.
- Add `SingleSpringController` and `OffsetSpringController` for imperative spring-driven values.
- Add `SpringBuilder`, `VelocitySpringBuilder`, and `OffsetSpringBuilder` declarative widgets.
- All builders respect `MediaQuery.disableAnimationsOf` for accessibility (reduce motion).

### Custom Shape Support for LiquidGlassContainer
- Add `LiquidGlassEffectShape.custom` for arbitrary glass container shapes.
- Add `LiquidGlassPathOp` sealed class (`moveTo`, `lineTo`, `cubicTo`, `quadTo`, `close`) for defining custom paths.
- Add `customPath` and `customPathSize` to `LiquidGlassConfig` — coordinates are in your SVG/design space, the native side scales automatically.
- Native `CustomPathShape` (SwiftUI `Shape`) renders the custom path on iOS 26+.

### Animated Config Transitions
- Add `animateChanges` property to `LiquidGlassContainer`.
- When enabled, shape/effect/tint/cornerRadius changes animate with a native SwiftUI spring transition.
- Refactored native side from view recreation to `ObservableObject` ViewModel — the SwiftUI view stays alive across config updates.
- Built-in shape transitions (rect/capsule/circle) use `Animatable` corner radius interpolation.
- Custom shape transitions use `AnimatableCustomPathShape` with control point morphing via `VectorArithmetic`.
- Built-in to/from custom transitions use opacity crossfade.

### Interactive Container
- `LiquidGlassContainer` now shows a spring press animation (scale down/bounce back) when `config.interactive` is true, matching `LiquidGlassButton` behavior.
- Add `onTap` callback to `LiquidGlassContainer` — uses Flutter's gesture system so child widgets receive touches normally.
- Native `UiKitView` is wrapped in `IgnorePointer`; all gesture handling is Flutter-side.

### Container Sizing
- `LiquidGlassContainer` now wraps its child size when `width`/`height` are omitted, matching Flutter `Container` behavior.
- Native glass view uses `Positioned.fill` to match the child-determined size.

## 0.0.3

- Add Swift Package Manager (SPM) support for iOS.

## 0.0.2

- Switch iOS tab bar implementation from custom SwiftUI rendering to system `UITabBarController`.
- Rely on iOS system Liquid Glass appearance on iOS 26+ instead of custom `.glassEffect()` drawing.
- Remove unsupported action-button and custom-shape parameters from `LiquidGlassTabBar` API.
- Add supported native customization: selected color and item positioning/spacing/width.
- Remove `backgroundColor` and `shadowColor`; tab bar background and shadow visuals are now system-driven.
- Remove `unselectedItemColor` parameter so unselected item appearance is system-driven by iOS Liquid Glass behavior.
- Add iOS tab badge support per item (`iosBadgeValue`).
- Remove `iosBadgeColor` and `iosBadgeTextColor`; badge styling is now system-driven.
- Add three icon source options for `LiquidGlassTabItem`: `sfSymbolName`, `iconData`, and `assetIconPath` (plus selected variants).
- Rename icon parameters to meaningful source-based names while keeping deprecated aliases (`icon`, `activeIcon`, `iosSystemImage`, `iosActiveSystemImage`).
- Add reusable static synchronous utility `NativeLiquidGlassUtils.isDeviceQualifiedForLiquidGlassWidget()` for iOS 26+ qualification checks before rendering native widgets (no `await` required).
- Add native customization for tab icon size via `LiquidGlassTabBar.iconSize`.
- Add per-item icon size override via `LiquidGlassTabItem.iconSize`.
- Add native label typography customization via `LiquidGlassTabBar.labelTextStyle` (font size/weight/family/letter spacing).
- Add per-item selected color override via `LiquidGlassTabItem.selectedItemColor`.
- Add SVG decoding support for `assetIconPath` and `selectedAssetIconPath` on iOS.
- Add optional iOS action button support via `iosActionButton` and `onActionButtonPressed`.
- Remove iOS search feature and related callbacks (`iosShowSearchButton`, `onSearchButtonPressed`, `onSearchQueryChanged`, `onSearchSubmitted`, `onSearchDismissed`).
- Add `LiquidGlassButton` with iOS native platform-view rendering and Flutter fallback.
- Add `LiquidGlassIconButton` with iOS native platform-view rendering and Flutter fallback.
- Add three icon source options for buttons (`sfSymbolName`, `iconData`, `assetIconPath`) with iOS native source-priority resolution.
- Add native button visual parameters: `iconColor`, `foregroundColor`, `glassTintColor`, `imagePadding`, and `glassInteractive`.
- Use default UIKit button configuration APIs for button rendering; on iOS/iPadOS 26+ use `UIButton.Configuration.prominentGlass()` with interactive `UIGlassEffect`.
- Performance: `LiquidGlassButtonGroup` icon payload resolution is now gated by an icon signature — payloads are not re-resolved unless icons actually change between widget rebuilds.
- Performance: `LiquidGlassButtonGroup` resolves icon payloads for all buttons concurrently with `Future.wait` instead of sequentially.
- Performance: `LiquidGlassButton` skips `TextPainter` layout cost during `build` when both explicit `width` and `height` are provided.
- Fix: `LiquidGlassNavigationBar` now correctly syncs changes to `leadingItems`, `trailingItems`, and `titleTextStyle` to the native bar after initial creation; a matching `setItems` channel method was added on the Swift side.

## 0.0.1

- Convert package template to Flutter iOS plugin scaffolding.
- Add native Liquid Glass-style tab bar behavior for iOS.
- Add runtime fallback rendering for non-iOS platforms.
- Expose `LiquidGlassTabBar` Flutter widget API.
- Add interactive example app showcasing the tab bar.
- Remove standalone `LiquidGlassView` item from the package API.
