// ExampleApp.swift — the LiquidGlassKit example app: every component on a colourful, scrolling page.

import LiquidGlassKit
import SwiftUI

@main
struct ExampleApp: App {
    init() {
        // The navigation bar look (wash, glass back button) for every bar below iOS 26.
        LiquidGlassNavigationBar.applyAppearance()
    }

    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

/// The settings every screen reads: which glass draws, and the colour scheme.
final class ExampleSettings: ObservableObject {
    /// `custom`: the kit's own glass, as iOS 16–25 users see it, on every version.
    /// `automatic`: the system glass on iOS 26, the kit's below it.
    @Published var usesCustomGlass = UserDefaults.standard.bool(forKey: "usesCustomGlass") {
        didSet { UserDefaults.standard.set(usesCustomGlass, forKey: "usesCustomGlass") }
    }
    @Published var appearance = ExampleAppearance(
        rawValue: UserDefaults.standard.string(forKey: "appearance") ?? ""
    ) ?? .system {
        didSet { UserDefaults.standard.set(appearance.rawValue, forKey: "appearance") }
    }

    var rendering: LiquidGlassRendering { usesCustomGlass ? .custom : .automatic }

    /// What this device draws when `automatic`.
    static var systemGlassAvailable: Bool {
        if #available(iOS 26.0, *) { return true }
        return false
    }
}

enum ExampleAppearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: Self { self }
    var title: String { rawValue.capitalized }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}
