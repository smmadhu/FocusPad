import SwiftUI

/// The window's root: [left drawer slot] [focus panel] [right drawer slot].
/// The three slots are always in the layout, so the Panel keeps its identity when a drawer opens.
struct PanelRootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 0) {
            drawerSlot(.left)
            PanelView()
            drawerSlot(.right)
        }
        .background(Palette.panel.gesture(WindowDragGesture()))
        .clipShape(RoundedRectangle(cornerRadius: Radius.panel, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Radius.panel, style: .continuous)
                .strokeBorder(Palette.hairlineStrong, lineWidth: 1)
                .allowsHitTesting(false))
        .ignoresSafeArea()
    }

    @ViewBuilder
    private func drawerSlot(_ side: AppModel.DrawerSide) -> some View {
        if let drawer = model.drawer, model.drawerSide == side {
            DrawerContainer(kind: drawer, side: side)
                .frame(width: Layout.drawerWidth)
                .transition(
                    reduceMotion
                        ? .opacity
                        : .move(edge: side == .left ? .leading : .trailing).combined(with: .opacity))
        }
    }
}

/// One drawer beside the Panel, with its own background and a hairline on the side that touches the Panel.
struct DrawerContainer: View {
    let kind: AppModel.Drawer
    let side: AppModel.DrawerSide

    var body: some View {
        ZStack {
            Palette.drawer.gesture(WindowDragGesture())
            switch kind {
            case .sessions:
                SessionsDrawer()
            case .insights:
                InsightsDrawer()
            }
        }
        .overlay(alignment: side == .left ? .trailing : .leading) {
            Rectangle()
                .fill(Palette.hairline)
                .frame(width: 1)
                .frame(maxHeight: .infinity)
                .allowsHitTesting(false)
        }
    }
}
