import Flutter
import UIKit

public class NativeLiquidGlassPlugin: NSObject, FlutterPlugin {
  private static var presenter: AnyObject?

  public static func register(with registrar: FlutterPluginRegistrar) {
    // Liquid Glass needs iOS 26. On older systems the Dart widgets never create
    // a platform view or call a channel, so there is nothing to register.
    guard #available(iOS 26.0, *) else { return }

    let viewTypes: [LiquidGlassPlatformView.Type] = [
      LiquidGlassActivityIndicatorPlatformView.self,
      LiquidGlassButtonPlatformView.self,
      LiquidGlassButtonGroupPlatformView.self,
      LiquidGlassColorPickerPlatformView.self,
      LiquidGlassContainerPlatformView.self,
      LiquidGlassDatePickerPlatformView.self,
      LiquidGlassLayerPlatformView.self,
      LiquidGlassMenuPlatformView.self,
      LiquidGlassNavigationBarPlatformView.self,
      LiquidGlassPageControlPlatformView.self,
      LiquidGlassProgressViewPlatformView.self,
      LiquidGlassSearchBarPlatformView.self,
      LiquidGlassSegmentedControlPlatformView.self,
      LiquidGlassSliderPlatformView.self,
      LiquidGlassStepperPlatformView.self,
      LiquidGlassTabBarPlatformView.self,
      LiquidGlassTogglePlatformView.self,
      LiquidGlassToolbarPlatformView.self,
    ]
    for type in viewTypes {
      registrar.register(LiquidGlassViewFactory(type: type, registrar: registrar), withId: type.viewType)
    }

    // Shared presenter for sheets, alerts and popovers.
    presenter = LiquidGlassPresenter(registrar: registrar)
    GlassEffectSuppressor.shared.setup(messenger: registrar.messenger())
  }
}
