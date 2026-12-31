import SwiftUI

@available(iOS 26.0, *)
final class LiquidGlassButtonGroupViewModel: ObservableObject {
  struct State {
    var buttons: [LiquidGlassButtonConfig]
    var isHorizontal: Bool
    var spacing: CGFloat
    var spacingForGlass: CGFloat

    init(_ args: LiquidGlassArguments) {
      buttons = args.list("buttons").map { LiquidGlassButtonConfig($0) }
      isHorizontal = args.string("axis") != "vertical"
      spacing = args.cgFloat("spacing") ?? 8
      spacingForGlass = args.cgFloat("spacingForGlass") ?? 40
    }

    /// Horizontal groups start blending sooner, which closes the gaps between
    /// icons.
    var glassSpacing: CGFloat {
      isHorizontal && buttons.count >= 2 ? max(spacingForGlass, 80) : spacingForGlass
    }
  }

  // One published value, so an update is one SwiftUI invalidation.
  @Published var state: State
  var onPressed: ((Int) -> Void)?

  init(state: State) {
    self.state = state
  }
}

@available(iOS 26.0, *)
struct LiquidGlassButtonGroupSwiftUI: View {
  @ObservedObject var viewModel: LiquidGlassButtonGroupViewModel
  @Namespace private var namespace

  var body: some View {
    let state = viewModel.state
    let layout =
      state.isHorizontal
      ? AnyLayout(HStackLayout(spacing: state.spacing)) : AnyLayout(VStackLayout(spacing: state.spacing))
    GlassEffectContainer(spacing: state.glassSpacing) {
      layout {
        // Identified by position, so updating a button updates it in place
        // instead of tearing down and rebuilding the whole group.
        ForEach(Array(state.buttons.enumerated()), id: \.offset) { index, config in
          LiquidGlassButtonContent(
            config: config,
            defaultPadding: EdgeInsets(top: 8, leading: 12, bottom: 8, trailing: 12),
            isGrouped: true,
            namespace: namespace,
            action: { viewModel.onPressed?(index) }
          )
          .fixedSize(horizontal: true, vertical: false)
        }
      }
      .frame(maxHeight: .infinity)
    }
    .frame(maxHeight: .infinity)
  }
}
