// RootView.swift — the app's tabs: `LiquidGlassTabView` (the system tab view on iOS 26, the kit's
// floating glass tab bar below it).

import LiquidGlassKit
import SwiftUI

enum ExampleTab: Hashable {
    case glass, controls, overlays, settings, search
}

struct RootView: View {
    @StateObject private var settings = ExampleSettings()
    @State private var tab = ExampleTab.glass
    @State private var query = ""

    var body: some View {
        LiquidGlassTabView(
            selection: $tab,
            tabs: [
                LiquidGlassTabViewTab(value: ExampleTab.glass, title: "Glass", systemImage: "drop.fill"),
                LiquidGlassTabViewTab(value: ExampleTab.controls, title: "Controls", systemImage: "slider.horizontal.3"),
                LiquidGlassTabViewTab(value: ExampleTab.overlays, title: "Overlays", systemImage: "square.stack.3d.up.fill"),
                LiquidGlassTabViewTab(value: ExampleTab.settings, title: "Settings", systemImage: "gearshape.fill")
            ],
            accentColor: .blue,
            search: LiquidGlassTabViewSearch(
                value: ExampleTab.search, title: "Search", text: $query, prompt: "Search components"
            )
        ) { tab in
            NavigationStack {
                screen(for: tab)
            }
        }
        .environmentObject(settings)
        .liquidGlassRendering(settings.rendering)
        .preferredColorScheme(settings.appearance.colorScheme)
    }

    @ViewBuilder
    private func screen(for tab: ExampleTab) -> some View {
        switch tab {
        case .glass: GlassScreen()
        case .controls: ControlsScreen()
        case .overlays: OverlaysScreen()
        case .settings: SettingsScreen()
        case .search: SearchScreen(query: query)
        }
    }
}
